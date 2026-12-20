// Coordinates are CSS pixels at 96 dpi. Zoom is a property of the viewport.
export const PAGE_SIZES = { A4: [794, 1123], Letter: [816, 1056], A5: [559, 794], Legal: [816, 1344] }
export const GAP = 26
export const clone = (value) =>
  typeof structuredClone === 'function' ? structuredClone(value) : JSON.parse(JSON.stringify(value))
export const clamp = (x, min, max) => Math.min(Math.max(x, min), max)
export const uid = () => crypto.getRandomValues(new Uint32Array(2)).join('-')
export const ink = '#242431'
export const paper = '#ffffff'
export const fontList = ['Arial', 'Georgia', 'Times New Roman', 'Courier New', 'Outfit', 'Poppins', 'DM Sans', 'Montserrat', 'Open Sans', 'League Spartan', 'Anton', 'Dancing Script', 'Archivo Black', 'Roboto']
export function wordSize(page) {
  const [w, h] = PAGE_SIZES[page.size]
  return page.landscape ? [h, w] : [w, h]
}
// Version 1 projects used a single uniform margin. Read both forms so
// existing projects, untouched templates and new imports paginate alike.
export function wordMargins(page) {
  const fallback = Number.isFinite(page.margin) ? page.margin : 76
  const read = (side) => {
    const value = page.margins?.[side]
    return clamp(Number.isFinite(value) ? value : fallback, 0, 192)
  }
  return { top: read('top'), right: read('right'), bottom: read('bottom'), left: read('left') }
}
export function contentWidth(page) {
  const { left, right } = wordMargins(page)
  return wordSize(page)[0] - left - right
}
export function slideSize(ratio) {
  return [1280, ratio === '4:3' ? 960 : ratio === '1:1' ? 1280 : 720]
}
export function run(text, marks = []) {
  return { type: 'text', text, marks }
}
export function rich(text, attrs = {}, marks = []) {
  return {
    type: 'doc',
    content: text.split('\n').map((line) => ({
      type: 'paragraph',
      attrs,
      content: line ? [run(line, marks)] : [],
    })),
  }
}
export function object(type, x, y, w, h, options = {}) {
  return { id: uid(), type, x, y, w, h, angle: 0, opacity: 1, lock: type === 'image', ...options }
}
export function textBox(text, x, y, w, h, options = {}) {
  const { bold, ...rest } = options
  return object('text', x, y, w, h, {
    doc: rich(text, {}, bold ? [{ type: 'bold' }] : []),
    family: 'Arial',
    fontSize: 32,
    color: ink,
    bold: false,
    lineHeight: 1.2,
    align: 'left',
    ...rest,
  })
}

// Box templates use genuine inline marks. Selecting part of a bold heading
// must let the user turn bold off for just that range.
export function boxWeight(doc, weight) {
  const copy = clone(doc)
  const visit = (node) => {
    if (node.type === 'text') {
      node.marks = (node.marks || []).filter((m) => m.type !== 'bold')
      if (weight) node.marks.push({ type: 'bold' })
    }
    for (const child of node.content || []) visit(child)
  }
  visit(copy)
  return copy
}
export function boxIsBold(o) {
  if (o.bold) return true
  const runs = []
  const visit = (n) => {
    if (n.type === 'text') runs.push(n)
    for (const child of n.content || []) visit(child)
  }
  visit(o.doc)
  return !!runs.length && runs.every((n) => n.marks?.some((m) => m.type === 'bold'))
}
export function shape(style, x, y, w, h, fill, options = {}) {
  return object('shape', x, y, w, h, { style, fill, stroke: fill, strokeWidth: 0, ...options })
}
export function coverCrop(sourceWidth, sourceHeight, width, height) {
  const ratio = width / height / (sourceWidth / sourceHeight)
  const w = Math.min(1, ratio),
    h = Math.min(1, 1 / ratio)
  return [(1 - w) / 2, (1 - h) / 2, w, h]
}
export function image(asset, x, y, w, h, options = {}) {
  return object('image', x, y, w, h, { asset, crop: [0, 0, 1, 1], ...options })
}
export function table(rows, x, y, w, h, options = {}) {
  return object('table', x, y, w, h, {
    rows,
    header: '#302A56',
    fill: paper,
    border: '#D6D3E2',
    fontSize: 24,
    ...options,
  })
}
export function chart(x, y, w, h, options = {}) {
  return object('chart', x, y, w, h, {
    labels: ['Jan', 'Feb', 'Mar', 'Apr'],
    values: [22, 34, 31, 48],
    fill: '#594090',
    style: 'bar',
    ...options,
  })
}
export function newSlide(bg = '#ffffff', objects = [], layout = 'Blank') {
  return { id: uid(), bg, objects, layout, notes: '', transition: 'none' }
}
export function copyObjects(list) {
  const groups = new Map()
  return list.map((o) => {
    const copy = clone(o)
    copy.id = uid()
    if (copy.group) {
      if (!groups.has(copy.group)) groups.set(copy.group, uid())
      copy.group = groups.get(copy.group)
      if(copy.childrenOf)copy.childrenOf=copy.childrenOf.map(k=>{
        if(!groups.has(k))groups.set(k,uid())
        return groups.get(k)
      })
    }
    return copy
  })
}
export function duplicateSlide(slide) {
  return { ...clone(slide), id: uid(), objects: copyObjects(slide.objects) }
}
// Replacement and deletion can orphan large inline images. Keep only
// references reachable from the current state. Undo frames retain their own
// immutable image references, so Undo can still restore a deleted picture.
export function usedAssets(model) {
  const assets = {}
  const keep = (id) => {
    if (!id || Object.prototype.hasOwnProperty.call(assets, id)) return
    if (typeof model.assets?.[id] !== 'string') throw Error('A project image is missing.')
    assets[id] = model.assets[id]
  }
  function walk(node) {
    if (node.type === 'flowImage') keep(node.attrs.asset)
    if (node.content) for (const child of node.content) walk(child)
  }
  const scan = (objects) => {
    for (const o of objects) {
      if (o.type === 'image') keep(o.asset)
      if (o.type === 'image' && o.originalAsset) keep(o.originalAsset)
      if (o.doc) walk(o.doc)
    }
  }
  if (model.kind === 'word') {
    scan(model.objects)
    walk(model.doc)
  } else {
    for (const slide of model.slides) {
      if (slide.image) keep(slide.image)
      scan(slide.objects)
    }
  }
  return assets
}

export function snapshot(model, { prune = false } = {}) {
  const assets = usedAssets(model)
  if (prune) {
    // ProseMirror still references the live map for inline images. Keep its
    // identity while freeing pictures that are no longer in this revision.
    for (const id of Object.keys(model.assets)) {
      if (!Object.prototype.hasOwnProperty.call(assets, id)) delete model.assets[id]
    }
  }
  return JSON.stringify({ ...model, assets })
}

export function validateModel(model, kind) {
  if (!model || model.version !== 1 || model.kind !== kind)
    throw Error('This project version is unsupported.')
  if (kind === 'word' && (!model.page || !model.doc?.content || !PAGE_SIZES[model.page.size])) {
    throw Error('The document structure is incomplete.')
  }
  if (kind === 'slides' && (!Array.isArray(model.slides) || !model.slides.length)) {
    throw Error('The presentation has no slides.')
  }
  if (!model.assets || typeof model.assets !== 'object')
    throw Error('The project is missing its image library.')
  if (
    kind === 'slides' &&
    (!['16:9', '4:3', '1:1'].includes(model.ratio) ||
      model.slides.some((s) => !Array.isArray(s.objects)))
  ) {
    throw Error('The presentation layout is invalid.')
  }
  if (
    kind === 'word' &&
    (!Array.isArray(model.objects) || !Array.isArray(model.doc.content) || !model.doc.content.length)
  ) {
    throw Error('The document is incomplete.')
  }
  const groups = kind === 'word' ? [model.objects] : model.slides.map((s) => s.objects)
  for (const objects of groups)
    for (const o of objects) {
      if (o.type === 'text' && o.bold && o.doc) {
        o.doc = boxWeight(o.doc, true)
        o.bold = false
      }
    }
  model.assets = usedAssets(model)
  return model
}

// Frames share immutable image data. A drag or a typing run is one undo step.
export class History {
  past = []
  future = []
  lastGroup = null
  lastTime = 0
  capture(model, view) {
    const { assets, ...state } = model
    return { state: clone(state), assets: usedAssets(model), view: clone(view) }
  }
  canMerge(group) {
    return group && this.lastGroup === group && performance.now() - this.lastTime <= 750
  }
  record(frame, group = '') {
    const now = performance.now()
    if (frame && (!group || this.lastGroup !== group || now - this.lastTime > 750)) {
      this.past.push(frame)
      if (this.past.length > 80) this.past.shift()
    }
    this.lastGroup = group
    this.lastTime = now
    this.future = []
  }
  step(redo, current) {
    const stack = redo ? this.future : this.past
    if (!stack.length) return null
    const frame = stack.pop()
    ;(redo ? this.past : this.future).push(current)
    this.lastGroup = null
    return { model: { ...frame.state, assets: frame.assets }, view: frame.view }
  }
}
