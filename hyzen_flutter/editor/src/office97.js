import { croppedSource } from './bitmap.js'
// Text compatibility export. The two reference layouts were generated with
// LibreOffice's Word 97 and PowerPoint 97 filters from one "Panda sample"
// paragraph and one blank 10x7.5 inch slide with a single inset text box.
// We keep the formatting streams only, never metadata or previews.
import { slideSize, boxIsBold } from './model.js'
import * as seeds from './office97-seeds.js'
const decode = (key) => Uint8Array.from(atob(seeds[key]), (c) => c.charCodeAt(0))
function join(...parts) {
  const data = new Uint8Array(parts.reduce((n, p) => n + p.length, 0))
  let i = 0
  for (const part of parts) {
    data.set(part, i)
    i += part.length
  }
  return data
}
function unicode(s) {
  const data = new Uint8Array(s.length * 2)
  for (let i = 0; i < s.length; i++) {
    data[2 * i] = s.charCodeAt(i)
    data[2 * i + 1] = s.charCodeAt(i) >> 8
  }
  return data
}
const view = (b) => new DataView(b.buffer, b.byteOffset, b.byteLength)
const put = (b, i, n) => view(b).setUint32(i, n, true)
const get = (b, i) => view(b).getUint32(i, true)
const end = 0xfffffffe,
  free = 0xffffffff
// MS-CFB v3, ordered stream tree with optional picture data. Only Current User needs
// mini sectors. Bound the size so that a header DIFAT is sufficient.
function compound(a, x, b, y, pictures = new Uint8Array()) {
  const mini = x.length < 4096
  const blocks = (z) => Math.ceil(z.length / 512)
  const first = mini ? 2 : 1,
    second = first + blocks(x),
    third = second + blocks(y),
    fat = third + blocks(pictures)
  const count = Math.ceil(fat / 127)
  if (count > 109)
    throw Error(
      'This project is too large for Office 97 export. Use More formats for larger projects.',
    )
  const out = new Uint8Array((1 + fat + count) * 512)
  out.set([208, 207, 17, 224, 161, 177, 26, 225])
  out.set([62, 0, 3, 0, 254, 255, 9, 0, 6, 0], 24)
  put(out, 44, count)
  put(out, 48, 0)
  put(out, 56, 4096)
  put(out, 60, mini ? 1 : end)
  put(out, 64, mini ? 1 : 0)
  put(out, 68, end)
  out.fill(255, 76, 512)
  for (let i = 0; i < count; i++) put(out, 76 + i * 4, fat + i)
  function entry(id, name, type, start, size) {
    const offset = 512 + id * 128
    out.set(unicode(name), offset)
    out[offset + 64] = 2 + name.length * 2
    out[offset + 66] = type
    out[offset + 67] = id >= 2 ? 0 : 1
    put(out, offset + 68, id === 1 && pictures.length ? 3 : free)
    put(out, offset + 72, id === 1 ? 2 : free)
    put(out, offset + 76, id === 0 ? 1 : free)
    put(out, offset + 116, start)
    put(out, offset + 120, size)
  }
  entry(0, 'Root Entry', 5, mini ? first : end, mini ? 64 : 0)
  entry(1, a, 2, mini ? 0 : first, x.length)
  entry(2, b, 2, second, y.length)
  if (pictures.length) {
    entry(3, 'Pictures', 2, third, pictures.length)
    out.set(pictures, (third + 1) * 512)
  }
  if (mini) {
    out.fill(255, 1024, 1536)
    put(out, 1024, end)
  }
  out.set(x, (first + 1) * 512)
  out.set(y, (second + 1) * 512)
  const offset = (fat + 1) * 512
  out.fill(255, offset)
  for (let i = 0; i < fat + count; i++)
    put(
      out,
      offset + 4 * i,
      i >= fat
        ? 0xfffffffd
        : i === 0 || i === first - 1 || i === second - 1 || i === third - 1 || i === fat - 1
          ? end
          : i + 1,
    )
  return out
}
export function document97(text) {
  const str = text.replace(/\r?\n/g, '\r') + '\r'
  const data = unicode(str),
    base = decode('doc'),
    table = decode('table')
  const pos = Math.max(3072, Math.ceil((2048 + data.length) / 512) * 512)
  const word = join(
    base.slice(0, 2048),
    data,
    new Uint8Array(pos - 2048 - data.length),
    base.slice(2560),
  )
  const endText = 2048 + data.length
  // FIB, section table and CLX single Unicode piece.
  put(word, 28, endText)
  put(word, 64, word.length)
  put(word, 76, str.length)
  put(table, 5308, str.length)
  put(table, 5314, pos + 1024)
  put(table, 8935, str.length)
  // Relocate character and paragraph FKPs and their section pointer.
  put(word, pos + 4, endText - 2)
  put(word, pos + 516, endText)
  put(word, pos + 992, pos + 1024)
  put(table, 5328, endText - 2)
  put(table, 5332, pos / 512)
  put(table, 5340, endText)
  put(table, 5344, pos / 512 + 1)
  return compound('1Table', table, 'WordDocument', word)
}
// Clone the seed's editable OfficeArt text shape, not its slide bitmap.
// Coordinates are in 576 units/inch on a 13 1/3 inch (1280 CSS pixel) slide.
function textShape(src, o, id) {
  const value = o.text.replace(/\r?\n/g, '\r') || ' '
  const data = unicode(value)
  const diff = data.length - 24
  const shape = join(src.slice(49024, 49196), data, src.slice(49220, 49342))
  for (const at of [0, 144, 164]) put(shape, at + 4, get(shape, at + 4) + diff)
  put(shape, 16, id)
  // Text IDs must also be distinct. Remove the seed's large margin insets.
  put(shape, 34, id * 256)
  for (const at of [40, 46, 52, 58]) put(shape, at, 0)
  const coords = [o.y, o.x, o.x + o.w, o.y + o.h]
  coords.forEach((v, i) =>
    view(shape).setInt16(136 + 2 * i, Math.min(32767, Math.max(-32768, Math.round(v * 6))), true),
  )
  const style = 204 + diff
  for (const at of [0, 24, 50]) put(shape, style + at, value.length + 1)
  const font = Math.max(5, Math.min(250, Math.round(o.fontSize * 0.75)))
  view(shape).setUint16(style + 34, font, true)
  rgb(shape, style + 36, o.color)
  if (o.bold) {
    // The optional character flags precede the font reference.
    put(shape, style + 28, get(shape, style + 28) | 1)
    for (const at of [0, 144, style - 8]) put(shape, at + 4, get(shape, at + 4) + 2)
    return join(shape.slice(0, style + 32), new Uint8Array([1, 0]), shape.slice(style + 32))
  }
  return shape
}

// OfficeArtFOPT, ClientAnchor and shape records from a single rectangle,
// ellipse and picture saved by the same LibreOffice filter as the text shape.
const bytes = (hex) => Uint8Array.from(hex.match(/../g), (v) => parseInt(v, 16))
const graphic = bytes(
  '0f0004f09400000012000af00800000001340000000a000023010bf06c0000008500020000008700010000008001000000008101345678008301cba98700bf0110001000c001127a0200c10100000100c201ed85fd00cb0190240000d60102000000d70102000000ff01000009000102000000000402b15900000502000000000602005a00003f0202000200000010f0080000004002000080048004',
)
const picture = bytes(
  '0f0004f076000000b2040af00800000003340000000a0000d3000bf04e0000007f0080008000850002000000870001000000044101000000800103000000bf0100001000c001127a0200c10100000100c201ed85fd00d60102000000d70102000000ff01000009003f0200000200000010f0080000008004c006800a200a',
)
function rgb(data, at, color) {
  if (/^#[0-9a-f]{6}$/i.test(color)) data.set(bytes(color.slice(1)), at)
}
function graphicShape(o, id) {
  const shape = (o.pic ? picture : graphic).slice()
  put(shape, 16, id)
  if (o.pic) put(shape, 52, o.pic)
  else {
    const type = { rect: 1, round: 2, ellipse: 3, circle: 3, diamond: 4, triangle: 5 }[o.style] || 1
    view(shape).setUint16(8, (type << 4) | 2, true)
    rgb(shape, 52, o.fill)
  }
  const coords = [o.y, o.x, o.x + o.w, o.y + o.h]
  coords.forEach((v, i) =>
    view(shape).setInt16(
      shape.length - 8 + 2 * i,
      Math.min(32767, Math.max(-32768, Math.round(v * 6))),
      true,
    ),
  )
  return shape
}

// MS-ODRAW BStore entries point to JPEG/PNG records in the Pictures stream.
class PictureStore {
  entries = []
  blocks = []
  cache = new Map()
  size = 0
  async add(model, o) {
    const key = JSON.stringify([o.asset, o.crop, o.opacity])
    if (this.cache.has(key)) {
      const index = this.cache.get(key),
        entry = this.entries[index - 1]
      put(entry, 32, get(entry, 32) + 1)
      return index
    }
    const source = await croppedSource(model.assets[o.asset], o.crop, o.opacity)
    const png = source.startsWith('data:image/png')
    if (!png && !source.startsWith('data:image/jpeg'))
      throw Error('Use PNG or JPEG images for PowerPoint 97.')
    const data = Uint8Array.from(atob(source.split(',')[1]), (c) => c.charCodeAt(0))
    const kind = png ? 6 : 5
    const uid = crypto.getRandomValues(new Uint8Array(16))
    const entry = new Uint8Array(44)
    entry.set([kind * 16 + 2, 0, 7, 240, 36, 0, 0, 0, kind, kind])
    entry.set(uid, 10)
    entry[27] = 16
    put(entry, 28, 25 + data.length)
    put(entry, 32, 1)
    put(entry, 36, this.size)
    const blip = new Uint8Array(25)
    blip.set([png ? 0 : 160, png ? 0x6e : 0x46, png ? 30 : 29, 240])
    put(blip, 4, 17 + data.length)
    blip.set(uid, 8)
    blip[24] = 255
    this.blocks.push(blip, data)
    this.size += data.length + 25
    if (this.size > 6750000 || this.entries.length >= 4095)
      throw Error('Pictures exceed the PowerPoint 97 export limit. Use More formats.')
    this.entries.push(entry)
    this.cache.set(key, this.entries.length)
    return this.entries.length
  }
  stream() {
    if (!this.size) return new Uint8Array()
    return join(...this.blocks, new Uint8Array(Math.max(0, 4096 - this.size)))
  }
}

export function slides97(texts, ratio, pics = new PictureStore()) {
  if (!texts.length || texts.length > 500) throw Error('Choose a presentation of 1 to 500 slides.')
  const src = decode('deck'),
    current = decode('user'),
    n = texts.length
  const records = [],
    index = [],
    notes = []
  // Reserve distinct drawing clusters for every slide and its notes.
  const clusters = new Uint8Array(16 * n)
  let shapes = 70
  for (const [i, items] of texts.entries()) {
    if (items.length > 1022) throw Error('Too many elements on one slide for Office 97.')
    const id = 13 + 2 * i
    put(clusters, i * 16, id)
    put(clusters, i * 16 + 4, items.length + 2)
    put(clusters, i * 16 + 8, id + 1)
    put(clusters, i * 16 + 12, 4)
    shapes += items.length + 4
  }
  const extra = pics.entries.length * 44
  const delta = 72 * (n - 1) + extra
  const head = join(
    src.slice(0, 928),
    clusters,
    src.slice(944, 952),
    ...pics.entries,
    src.slice(952, 1702),
  )
  const storeAt = 928 + clusters.length
  view(head).setUint16(storeAt, (pics.entries.length << 4) | 15, true)
  put(head, storeAt + 4, extra)
  const [width, height] = slideSize(ratio)
  put(head, 16, width * 6)
  put(head, 20, height * 6)
  for (const at of [792, 800, 808])
    put(head, at + 4, get(head, at + 4) + 16 * (n - 1) + (at === 808 ? 0 : extra))
  put(head, 816, (12 + n * 2) * 1024 + 4)
  put(head, 820, 13 + n * 2)
  put(head, 824, shapes)
  put(head, 828, 12 + n * 2)
  put(head, 4, get(head, 4) + delta)
  const list = (start, output, ref) => {
    const header = src.slice(start, start + 8)
    put(header, 4, 28 * n)
    output.push(header)
    for (let i = 0; i < n; i++) {
      const item = src.slice(start + 8, start + 36)
      put(item, 8, ref + 2 * i)
      put(item, 20, 256 + i)
      output.push(item)
    }
  }
  list(1702, index, 14)
  list(1738, notes, 15)
  records.push(head, ...index, ...notes, src.slice(1774, 48852))
  const offsets = [0]
  for (let i = 1; i < 13; i++) offsets.push(get(src, 50316 + 4 * i) + delta)
  let cursor = 48852 + delta
  for (const [i, items] of texts.entries()) {
    const drawing = 13 + 2 * i
    const id = drawing * 1024
    const boxes = items.map((item, j) =>
      item.text != null ? textShape(src, item, id + j + 1) : graphicShape(item, id + j + 1),
    )
    const slide = join(src.slice(48852, 49024), ...boxes, src.slice(49342, 49804))
    const diff = slide.length - 952
    for (const at of [0, 84, 92, 116]) put(slide, at + 4, get(slide, at + 4) + diff)
    put(slide, 24, 256 + i)
    view(slide).setUint16(100, drawing << 4, true)
    put(slide, 108, items.length + 1)
    put(slide, 112, id + items.length + 1)
    put(slide, 164, id)
    put(slide, 506 + diff, id + items.length + 1)
    const note = src.slice(49804, 50304)
    put(note, 16, 256 + i)
    view(note).setUint16(60, (drawing + 1) << 4, true)
    put(note, 72, id + 1027)
    ;[124, 148, 244, 396].forEach((at, j) => put(note, at, id + 1024 + j))
    offsets.push(cursor, cursor + slide.length)
    records.push(slide, note)
    cursor += slide.length + note.length
  }
  const directory = new Uint8Array(12 + offsets.length * 4)
  directory.set(src.slice(50304, 50312))
  put(directory, 4, directory.length - 8)
  put(directory, 8, (offsets.length << 20) | 1)
  offsets.forEach((offset, i) => put(directory, 12 + i * 4, offset))
  const edit = src.slice(50376)
  put(edit, 20, cursor)
  put(edit, 28, offsets.length)
  put(current, 16, cursor + directory.length)
  return compound(
    'Current User',
    current,
    'PowerPoint Document',
    join(...records, directory, edit),
    pics.stream(),
  )
}
function plain(node) {
  if (node.text) return node.text
  if (node.type === 'hardBreak') return '\n'
  const parts = (node.content || []).map(plain)
  return parts.join(
    node.type === 'tableRow' ? '\t' : ['paragraph', 'heading'].includes(node.type) ? '' : '\n',
  )
}
function boxes(items) {
  return items
    .map((o) =>
      o.doc
        ? plain(o.doc)
        : o.type === 'table'
          ? o.rows.map((row) => row.join('\t')).join('\n')
          : '',
    )
    .filter(Boolean)
    .join('\n')
}
export async function write(s) {
  const m = s.model
  if (s.word) {
    const text = [plain(m.doc), boxes(m.objects)].filter(Boolean).join('\n')
    if (!text.trim()) throw Error('No text to export. Use PDF to keep the artwork.')
    return new Blob([document97(text)], { type: 'application/msword' })
  }
  const slides = [],
    pics = new PictureStore()
  const [w, h] = slideSize(m.ratio)
  for (const slide of m.slides) {
    const bg = { x: 0, y: 0, w, h, style: 'rect', fill: slide.bg || '#ffffff' }
    if (slide.image) bg.pic = await pics.add(m, { asset: slide.image })
    const items = [bg]
    for (const o of slide.objects) {
      if (o.type === 'image') items.push({ ...o, pic: await pics.add(m, o) })
      else if (o.type === 'shape' && !['line', 'arrow'].includes(o.style)) items.push(o)
      else if (o.doc || o.type === 'table' || o.type === 'chart') {
        const style = o.doc?.content?.[0]?.content?.[0]?.marks?.find(
          (m) => m.type === 'textStyle',
        )?.attrs
        const text =
          o.type === 'chart'
            ? o.labels.map((label, i) => label + '  ' + o.values[i]).join('\r')
            : boxes([o])
        items.push({
          ...o,
          text,
          color: style?.color || o.color || '#171717',
          fontSize: parseFloat(style?.fontSize) || o.fontSize || 20,
          bold: o.doc ? boxIsBold(o) : false,
        })
      }
    }
    slides.push(items)
  }
  return new Blob([slides97(slides, m.ratio, pics)], { type: 'application/vnd.ms-powerpoint' })
}
