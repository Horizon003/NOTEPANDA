import {
  PDFHexString,
  PDFName,
  pushGraphicsState,
  popGraphicsState,
  beginText,
  endText,
  setTextRenderingMode,
  TextRenderingMode,
  setFontAndSize,
  setTextMatrix,
  showText,
} from 'pdf-lib'

// The visible page is typeset by the WebView. A small Type 3 text index
// maps codes in the invisible search layer to the original Unicode strings.
// No subset of system fonts needs to be copied from the user's device.
const code = (value) => value.toString(16).toUpperCase().padStart(2, '0')
function characterMap(symbols) {
  const lines = [
    '/CIDInit /ProcSet findresource begin',
    '12 dict begin',
    'begincmap',
    '/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def',
    '/CMapName /NotePandaText-UCS def',
    '/CMapType 2 def',
    '1 begincodespacerange',
    '<00> <FF>',
    'endcodespacerange',
  ]
  // ISO 32000 limits each bfchar block to 100 mappings.
  for (let i = 0; i < symbols.length; i += 100) {
    const block = symbols.slice(i, i + 100)
    lines.push(block.length + ' beginbfchar')
    for (const [offset, symbol] of block.entries()) {
      const utf16 = PDFHexString.fromText(symbol).asString().slice(4)
      lines.push('<' + code(i + offset + 1) + '> <' + utf16 + '>')
    }
    lines.push('endbfchar')
  }
  lines.push('endcmap', 'CMapName currentdict /CMap defineresource pop', 'end', 'end', '')
  return lines.join('\n')
}
function indexFont(ctx, symbols) {
  const metric = ctx.register(ctx.flateStream('600 0 0 -200 600 800 d1\n'))
  const procedures = ctx.obj({})
  const names = symbols.map((_, i) => PDFName.of('char' + code(i + 1)))
  for (const name of names) procedures.set(name, metric)
  return ctx.obj({
    Type: 'Font',
    Subtype: 'Type3',
    FontBBox: [0, -200, 600, 800],
    FontMatrix: [0.001, 0, 0, 0.001, 0, 0],
    CharProcs: procedures,
    Resources: {},
    Encoding: { Type: 'Encoding', Differences: [1, ...names] },
    FirstChar: 1,
    LastChar: names.length,
    Widths: symbols.map(() => 600),
    ToUnicode: ctx.register(ctx.flateStream(characterMap(symbols))),
  })
}

// PDF readers reconstruct right-to-left runs from the glyph positions.
// Reverse only the RTL script runs. Keep Latin text, punctuation at both
// ends and adjacent numbers in logical order, including mixed lines.
export function visualRuns(value) {
  const runs = []
  let start = 0
  const symbols = Array.from(value)
  const rtl = (ch) => /[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufefc]/u.test(ch) && !/[\p{N}\p{P}]/u.test(ch)
  for (let i = 0; i < symbols.length; i++) {
    if (!rtl(symbols[i])) continue
    let end = i
    for (let j = i + 1; j < symbols.length; j++) {
      if (rtl(symbols[j])) end = j
      else if (!/[\p{M}\s\u200c\u200d]/u.test(symbols[j])) break
    }
    if (start < i) runs.push(symbols.slice(start, i))
    runs.push(symbols.slice(i, end + 1).reverse())
    start = end + 1
    i = end
  }
  if (start < symbols.length) runs.push(symbols.slice(start))
  return runs
}

export class TextIndex {
  constructor(pdf) {
    this.context = pdf.context
    this.symbols = new Map()
    this.faces = []
  }
  add(page, text, x, y, width, size) {
    if (width <= 0 || size <= 0 || !text.trim()) return
    const runs = visualRuns(text)
    const unit = width / runs.reduce((sum, run) => sum + run.length, 0)
    // A separate text object ends the directional run. Otherwise readers
    // may attach the space before a number to the wrong end of an RTL run.
    for (const sequence of runs) {
      this.drawRun(page, sequence, x, y, unit, size)
      x += unit * sequence.length
    }
  }
  drawRun(page, sequence, x, y, unit, size) {
    const sx = unit / (size * 0.6)
    const operators = [
      pushGraphicsState(),
      beginText(),
      setTextRenderingMode(TextRenderingMode.Invisible),
      setTextMatrix(sx, 0, 0, 1, x, y),
    ]
    let face = null,
      run = ''
    for (const symbol of sequence) {
      let entry = this.symbols.get(symbol)
      if (!entry) {
        let current = this.faces.at(-1)
        if (!current || current.symbols.length === 255) {
          current = { ref: this.context.nextRef(), symbols: [], id: this.faces.length + 1 }
          this.faces.push(current)
        }
        entry = { face: current, code: code(current.symbols.push(symbol)) }
        this.symbols.set(symbol, entry)
      }
      if (face !== entry.face) {
        if (run) operators.push(showText(PDFHexString.of(run)))
        run = ''
        face = entry.face
        const key = PDFName.of('PandaIndex' + face.id)
        page.node.setFontDictionary(key, face.ref)
        operators.push(setFontAndSize(key, size))
      }
      run += entry.code
    }
    if (run) operators.push(showText(PDFHexString.of(run)))
    page.pushOperators(...operators, endText(), popGraphicsState())
  }
  finish() {
    for (const { ref, symbols } of this.faces) {
      this.context.assign(ref, indexFont(this.context, symbols))
    }
  }
}
