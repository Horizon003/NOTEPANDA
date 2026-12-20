// Native PresentationML timing tree for editable slide effects.
// Automatic entrances precede tap groups and a click-triggered exit.
// Shape IDs come from the serialized drawing tree, never from array positions.
export function writeTiming(doc, slide, drawings, height, xmlNode) {
  const entrances = [],
    exits = []
  for (const [i, object] of slide.objects.entries()) {
    const id = drawings[i]
      .getElementsByTagNameNS(doc.documentElement.namespaceURI, 'cNvPr')[0]
      ?.getAttribute('id')
    if (!id) throw Error('Could not resolve an animation target.')
    for (const incoming of [true, false]) {
      const effect = incoming ? object.entrance : object.exit
      if (!effect || effect === 'none') continue
      const duration = Math.min(5000, Math.max(80, Number(object.duration) || (incoming ? 380 : 260)))
      const delay = Math.min(5000, Math.max(0, Number(object.delay) || 0))
      const order = Number(object.order) || 0
      const tap = incoming && object.trigger === 'tap'
      const items = incoming ? entrances : exits
      items.push({id, effect, duration, delay, order, tap})
    }
  }
  if (!entrances.length && !exits.length) return
  const append = (parent, tag, attrs) => xmlNode(doc, parent, 'p:' + tag, attrs)
  let serial = 0
  const time = (node, attrs) => append(node, 'cTn', { id: ++serial, ...attrs })
  const start = (node, delay) => append(append(node, 'stCondLst'), 'cond', { delay })
  const children = (node) => append(node, 'childTnLst')
  function parallel(parent, delay = 0, attrs = {}) {
    const node = time(append(parent, 'par'), { fill: 'hold', ...attrs })
    start(node, delay)
    return children(node)
  }
  function behavior(node, id, duration, delay = 0, attribute) {
    const action = append(node, 'cBhvr')
    const t = time(action, { dur: duration, fill: 'hold' })
    start(t, delay)
    append(append(action, 'tgtEl'), 'spTgt', { spid: id })
    if (attribute) append(append(action, 'attrNameLst'), 'attrName').textContent = attribute
  }
  function visibility(group, id, show, delay) {
    const set = append(group, 'set')
    behavior(set, id, 1, delay, 'style.visibility')
    append(append(set, 'to'), 'strVal', { val: show ? 'visible' : 'hidden' })
  }
  function rise(group, id, duration) {
    // The same 56 document pixels as the local player, relative to slide
    // height. End at the original editable position at every aspect ratio.
    const position = append(group, 'anim', { calcmode: 'lin', valueType: 'num' })
    behavior(position, id, duration, 0, 'ppt_y')
    const frames = append(position, 'tavLst')
    for (const [tm, val] of [
      [0, '#ppt_y+' + (56 / height).toFixed(7)],
      [100000, '#ppt_y'],
    ]) {
      append(append(append(frames, 'tav', { tm }), 'val'), 'strVal', { val })
    }
  }
  const root = doc.documentElement
  const timing = append(root, 'timing')
  const ext = Array.from(root.children).find((n) => n.localName === 'extLst')
  if (ext) root.insertBefore(timing, ext)
  const main = time(append(append(timing, 'tnLst'), 'par'), {
    dur: 'indefinite',
    restart: 'never',
    nodeType: 'tmRoot',
  })
  const sequence = append(children(main), 'seq', { concurrent: '1', nextAc: 'seek' })
  const effects = children(time(sequence, { dur: 'indefinite', nodeType: 'mainSeq' }))
  function writeBatch(items, incoming, click) {
    if (!items.length) return
    const batch = parallel(parallel(effects, click ? 'indefinite' : 0), incoming ? 200 : 0)
    let offset = 0
    let first = true
    for (const order of [...new Set(items.map(item => item.order))].sort((a,b) => a-b)) {
      let span = 0
      for (const {id, effect, duration, delay} of items.filter(item => item.order === order)) {
        const group = parallel(batch, offset + delay, {
          presetID: effect === 'rise' && incoming ? 42 : 10,
          presetClass: incoming ? 'entr' : 'exit',
          presetSubtype: 0,
          nodeType: click && first ? 'clickEffect' : 'withEffect',
        })
        first = false
        if (incoming) visibility(group, id, true, 0)
        if (incoming && effect === 'rise') rise(group, id, duration)
        const fade = append(group, 'animEffect', {transition: incoming ? 'in' : 'out', filter: 'fade'})
        behavior(fade, id, duration)
        if (!incoming) visibility(group, id, false, duration)
        span = Math.max(span, duration + delay)
      }
      offset += span
    }
  }
  writeBatch(entrances.filter(item => !item.tap), true, false)
  const taps = entrances.filter(item => item.tap)
  for (const order of [...new Set(taps.map(item => item.order))].sort((a,b) => a-b))
    writeBatch(taps.filter(item => item.order === order), true, true)
  writeBatch(exits, false, true)
  for (const [tag, evt] of [
    ['prevCondLst', 'onPrev'],
    ['nextCondLst', 'onNext'],
  ]) {
    const event = append(append(sequence, tag), 'cond', { evt, delay: 0 })
    append(append(event, 'tgtEl'), 'sldTgt')
  }
}
