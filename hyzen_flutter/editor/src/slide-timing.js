// Native PresentationML timing tree for the three effects the player offers.
// One automatic parallel entrance group and one click-triggered exit group.
// Shape IDs come from the serialized drawing tree, never from array positions.
export function writeTiming(doc, slide, drawings, height, xmlNode) {
  const entrances = [],
    exits = []
  for (const [i, object] of slide.objects.entries()) {
    const id = drawings[i]
      .getElementsByTagNameNS(doc.documentElement.namespaceURI, 'cNvPr')[0]
      ?.getAttribute('id')
    if (!id) throw Error('Could not resolve an animation target.')
    if (['fade', 'rise'].includes(object.entrance)) entrances.push({ id, effect: object.entrance })
    if (object.exit === 'fade') exits.push({ id, effect: 'fade' })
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
  function rise(group, id) {
    // The same 56 document pixels as the local player, relative to slide
    // height. End at the original editable position at every aspect ratio.
    const position = append(group, 'anim', { calcmode: 'lin', valueType: 'num' })
    behavior(position, id, 380, 0, 'ppt_y')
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
  for (const [incoming, items] of [
    [true, entrances],
    [false, exits],
  ]) {
    if (!items.length) continue
    const batch = parallel(parallel(effects, incoming ? 0 : 'indefinite'), incoming ? 200 : 0)
    for (const [i, { id, effect }] of items.entries()) {
      const group = parallel(batch, 0, {
        presetID: effect === 'rise' ? 42 : 10,
        presetClass: incoming ? 'entr' : 'exit',
        presetSubtype: 0,
        nodeType: incoming || i ? 'withEffect' : 'clickEffect',
      })
      if (incoming) visibility(group, id, true, 0)
      if (effect === 'rise') rise(group, id)
      const fade = append(group, 'animEffect', { transition: incoming ? 'in' : 'out', filter: 'fade' })
      behavior(fade, id, incoming ? 380 : 260)
      if (!incoming) visibility(group, id, false, 260)
    }
  }
  for (const [tag, evt] of [
    ['prevCondLst', 'onPrev'],
    ['nextCondLst', 'onNext'],
  ]) {
    const event = append(append(sequence, tag), 'cond', { evt, delay: 0 })
    append(append(event, 'tgtEl'), 'sldTgt')
  }
}
