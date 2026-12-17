// Text compatibility export. The two reference layouts were generated with
// LibreOffice's Word 97 and PowerPoint 97 filters from one "Panda sample"
// paragraph and one blank 10x7.5 inch slide with a single inset text box.
// We keep the formatting streams only, never metadata or previews.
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
// MS-CFB v3, two streams in name-length order. Only Current User needs
// mini sectors. Bound the size so that a header DIFAT is sufficient.
function compound(a, x, b, y) {
  const mini = x.length < 4096
  const blocks = (z) => Math.ceil(z.length / 512)
  const first = mini ? 2 : 1,
    second = first + blocks(x),
    fat = second + blocks(y)
  const count = Math.ceil(fat / 127)
  if (count > 109) throw Error('This project is too large for Office 97 text export.')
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
    out[offset + 67] = id === 2 ? 0 : 1
    put(out, offset + 68, free)
    put(out, offset + 72, id === 1 ? 2 : free)
    put(out, offset + 76, id === 0 ? 1 : free)
    put(out, offset + 116, start)
    put(out, offset + 120, size)
  }
  entry(0, 'Root Entry', 5, mini ? first : end, mini ? 64 : 0)
  entry(1, a, 2, mini ? 0 : first, x.length)
  entry(2, b, 2, second, y.length)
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
        : i === 0 || i === first - 1 || i === second - 1 || i === fat - 1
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
  put(table, 5310 + 4, pos + 1024)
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
export function slides97(texts) {
  if (!texts.length || texts.length > 500) throw Error('Choose a presentation of 1 to 500 slides.')
  const src = decode('deck'),
    current = decode('user'),
    n = texts.length
  const records = [],
    index = [],
    notes = []
  const delta = 56 * (n - 1)
  const head = src.slice(0, 1702)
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
  for (const [i, text] of texts.entries()) {
    const value = text.replace(/\r?\n/g, '\r') || ' '
    const data = unicode(value),
      diff = data.length - 24
    const slide = join(src.slice(48852, 49196), data, src.slice(49220, 49804))
    // Slide, drawing, group, shape, ClientTextbox and TextChars lengths.
    for (const addr of [48852, 48936, 48944, 48968, 49024, 49168, 49188]) {
      const at = addr - 48852 + 4
      put(slide, at, get(slide, at) + diff)
    }
    put(slide, 24, 256 + i)
    for (const addr of [49228, 49252, 49278]) put(slide, addr - 48852 + diff, value.length + 1)
    const note = src.slice(49804, 50304)
    put(note, 16, 256 + i)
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
  return compound('Current User', current, 'PowerPoint Document', join(...records, directory, edit))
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
export function write(s) {
  const m = s.model
  if (s.word) {
    const text = [plain(m.doc), boxes(m.objects)].filter(Boolean).join('\n')
    if (!text.trim()) throw Error('No text to export. Use PDF to keep the artwork.')
    return new Blob([document97(text)], { type: 'application/msword' })
  }
  const slides = m.slides.map((slide) => boxes(slide.objects))
  if (!slides.some((v) => v.trim())) throw Error('No text to export. Use PDF to keep the artwork.')
  return new Blob([slides97(slides)], { type: 'application/vnd.ms-powerpoint' })
}
