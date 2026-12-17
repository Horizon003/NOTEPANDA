import { test } from 'node:test'
import assert from 'node:assert/strict'
import { PDFDocument, PDFName, decodePDFRawStream } from 'pdf-lib'
import { visualRuns, TextIndex } from '../src/search-layer.js'

test('Unicode runs keep decimal numbers and adjacent Latin text outside reversed script ranges', () => {
  const parts = visualRuns('Course 2 • دوائی کی مقدار 250 mg').map((a) => a.join(''))
  assert.deepEqual(parts, ['Course 2 • ', 'رادقم یک یئاود', ' 250 mg'])
  assert.deepEqual(visualRuns('English 🐼').flat(), Array.from('English 🐼'))
})

test('Search mappings continue across 255-symbol boundaries and preserve surrogate pairs', async () => {
  const pdf = await PDFDocument.create()
  const index = new TextIndex(pdf)
  const names = Array.from({ length: 510 }, (_, i) => String.fromCodePoint(0x4e00 + i))
  const last = '🐼'
  index.add(pdf.addPage(), names.join('') + last, 0, 100, 800, 12)
  index.add(pdf.addPage(), last + names[0], 0, 100, 100, 12)
  index.finish()
  const read = await PDFDocument.load(await pdf.save())
  const fonts = read.getPages().map((p) => p.node.Resources().lookup(PDFName.of('Font')))
  assert.equal(fonts[0].keys().length, 3)
  assert.equal(fonts[1].keys().length, 2)
  const cmap = new TextDecoder().decode(
    decodePDFRawStream(
      fonts[1].lookup(PDFName.of('PandaIndex3')).lookup(PDFName.of('ToUnicode')),
    ).decode(),
  )
  assert.ok(cmap.toUpperCase().includes('<01> <D83DDC3C>'), cmap)
})
