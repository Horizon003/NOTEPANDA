import { test } from 'node:test'
import assert from 'node:assert/strict'
import {
  History,
  rich,
  duplicateSlide,
  copyObjects,
  textBox,
  newSlide,
  image,
  coverCrop,
  snapshot,
  validateModel,
  slideSize,
  wordSize,
  contentWidth,
  wordMargins,
  usedAssets,
} from '../src/model.js'
import {
  wordTemplate,
  wordTitles,
  slideTitles,
  deckTemplate,
  themes,
  layoutFor,
  layouts,
  resizeSlide,
} from '../src/templates.js'
import { transmit, connectBridge, native } from '../src/bridge.js'

test('document geometry is independent of view zoom', () => {
  assert.deepEqual(wordSize({ size: 'A4', landscape: true }), [1123, 794])
  assert.deepEqual(wordSize({ size: 'Letter' }), [816, 1056])
  assert.deepEqual(slideSize('4:3'), [1280, 960])
  assert.deepEqual(slideSize('1:1'), [1280, 1280])
  const [x, y, w, h] = coverCrop(900, 760, 448, 720)
  assert.equal(y, 0)
  assert.equal(h, 1)
  assert.ok(Math.abs((900 * w) / 760 - 448 / 720) < 1e-8)
  assert.equal(2 * x + w, 1)
})

test('side-specific page margins preserve legacy pages and usable text width', () => {
  const page = wordTemplate(0).page
  assert.deepEqual(wordMargins(page), { top: 76, right: 76, bottom: 76, left: 76 })
  assert.equal(contentWidth(page), 794 - 152)
  page.margins = { top: 48, right: 98, bottom: 72, left: 35 }
  assert.equal(contentWidth(page), 794 - 133)
  page.landscape = true
  assert.equal(contentWidth(page), 1123 - 133)
  page.margins = { top: 0, left: 5.5 }
  assert.deepEqual(wordMargins(page), { top: 0, right: 76, bottom: 76, left: 5.5 })
})

test('published gallery has editable layouts with content inside every aspect ratio', () => {
  assert.equal(wordTitles.length, 13)
  assert.equal(slideTitles.length, 13)
  assert.equal(slideTitles[12], 'NotePanda Notebook')
  assert.ok(layoutFor(12, 0).objects.some(o => o.locked && o.type === 'shape'))
  assert.equal(new Set(wordTitles).size, wordTitles.length)
  assert.deepEqual(
    themes.map((t) => t[0]),
    slideTitles,
  )
  assert.equal(deckTemplate(0).slides.length, 1)
  for (let i = 0; i < wordTitles.length; i++) {
    // The illustrated template needs a Canvas and is covered by the renderer suite.
    if (i === 10) continue
    const doc = wordTemplate(i)
    assert.equal(validateModel(doc, 'word').doc.type, 'doc')
    assert.ok(doc.doc.content.some((n) => n.type === 'paragraph'))
    if (i) assert.ok(doc.doc.content.some((n) => n.type === 'heading'))
  }
  for (let theme = 1; theme < themes.length; theme++) {
    for (let i = 0; i < 10; i++) {
      for (const ratio of ['16:9', '4:3', '1:1']) {
        const slide = layoutFor(theme, i, 'cover', ratio)
        const [w, h] = slideSize(ratio)
        assert.equal(slide.layout, layouts[i])
        assert.ok(slide.objects.some((o) => o.type === 'text' && o.doc.content.length))
        assert.equal(new Set(slide.objects.map((o) => o.id)).size, slide.objects.length)
        for (const o of slide.objects) {
          assert.ok(
            o.x >= 0 && o.y >= 0 && o.w > 0 && o.h > 0 && o.x + o.w <= w && o.y + o.h <= h,
            JSON.stringify(o),
          )
        }
        if (i === 5) assert.ok(slide.objects.some((o) => o.type === 'table'))
        if (i === 6) assert.ok(slide.objects.some((o) => o.type === 'chart'))
      }
    }
  }
})
test('returning to widescreen does not shrink or offset a layout', () => {
  for (let i = 0; i < 10; i++) {
    const slide = layoutFor(3, i)
    const original = structuredClone(slide)
    for (let n = 0; n < 5; n++) {
      resizeSlide(slide, 720, 960)
      resizeSlide(slide, 960, 1280)
      resizeSlide(slide, 1280, 720)
    }
    assert.deepEqual(slide, original)
  }
})
test('duplicating a group gives it independent identities and editable content', () => {
  const objects = [
    textBox('Draft', 0, 0, 40, 20, { group: 'a' }),
    image('a', 20, 20, 64, 64, { group: 'a' }),
  ]
  const slide = newSlide('white', objects)
  const copy = duplicateSlide(slide)
  assert.notEqual(copy.id, slide.id)
  assert.notEqual(copy.objects[0].id, objects[0].id)
  assert.equal(copy.objects[0].group, copy.objects[1].group)
  assert.notEqual(copy.objects[0].group, 'a')
  copy.objects[0].doc.content[0].content[0].text = 'Revision'
  assert.equal(objects[0].doc.content[0].content[0].text, 'Draft')
  assert.notEqual(copyObjects(objects)[0].group, copy.objects[0].group)
})
test('history retains deleted assets while new snapshots omit them', () => {
  const deck = deckTemplate(0)
  const history = new History()
  deck.slides[0].objects.push(image('image', 0, 0, 70, 100))
  deck.slides[0].image = 'background'
  deck.assets = { image: 'data:image/png;base64,abc', background: 'background', unused: 'unused' }
  history.record(history.capture(deck, {}))
  deck.slides[0].objects = []
  assert.deepEqual(JSON.parse(snapshot(deck)).assets, { background: 'background' })
  const undo = history.step(false, history.capture(deck, {}))
  assert.equal(undo.model.assets.image, deck.assets.image)
  assert.equal(undo.model.assets.unused, undefined)
  const live = deck.assets
  snapshot(deck, { prune: true })
  assert.equal(live, deck.assets)
  assert.deepEqual(live, { background: 'background' })
  assert.equal(undo.model.assets.image, 'data:image/png;base64,abc')
  const redo = history.step(true, history.capture(undo.model, {}))
  assert.deepEqual(redo.model.assets, { background: 'background' })
  const model = wordTemplate(0)
  model.doc = rich('A picture')
  model.doc.content[0].content.push({ type: 'flowImage', attrs: { asset: 'photo' } })
  assert.throws(() => usedAssets(model), /missing/)
  model.assets.photo = 'jpeg'
  assert.deepEqual(usedAssets(model), { photo: 'jpeg' })
})
test('independent edits after undo invalidate redo and typing coalesces', () => {
  const history = new History(),
    model = wordTemplate(0)
  const capture = () => history.capture(model, { cursor: [1, 1] })
  history.record(capture(), 'typing')
  assert.equal(history.canMerge('typing'), true)
  model.doc = rich('one')
  history.record(null, 'typing')
  model.doc = rich('two')
  assert.equal(history.past.length, 1)
  history.step(false, capture())
  assert.equal(history.future.length, 1)
  history.record(capture())
  assert.equal(history.step(true, capture()), null)
  for (let i = 0; i < 95; i++) history.record(capture())
  assert.equal(history.past.length, 80)
})
test('invalid projects fail before the editor opens', () => {
  assert.throws(() => validateModel(wordTemplate(0), 'slides'))
  assert.throws(() => validateModel({ kind: 'word', version: 1 }, 'word'))
  assert.throws(() => validateModel({ ...deckTemplate(0), slides: [] }, 'slides'))
  assert.throws(() => validateModel({ ...deckTemplate(0), ratio: 'bad' }, 'slides'))
})
test('large transfers preserve multi-byte characters and bound each call', async () => {
  const sent = []
  const channel = { postMessage: (v) => sent.push(v) }
  const payload = { id: 42, type: 'save', data: 'فائل 📄'.repeat(80000) }
  transmit(channel, payload)
  assert.ok(sent.length > 3)
  let result = ''
  for (const message of sent) {
    const header = /^P1:(\d+):(\d+):(\d+):/.exec(message)
    assert.equal(header[1], '42')
    assert.equal(+header[2], result.length)
    const fragment = message.slice(header[0].length)
    assert.equal(fragment, Buffer.from(fragment).toString())
    assert.ok(fragment.length <= 96 * 1024)
    result += fragment
  }
  assert.deepEqual(JSON.parse(result), payload)
  global.window = { PandaBridge: channel }
  connectBridge()
  const ready = native('ready')
  const id = JSON.parse(sent.at(-1)).id
  const data = Buffer.from(JSON.stringify({ id, result: payload.data })).toString('base64')
  for (let i = 0; i < data.length; i += 8192)
    window.pandaChunk(data.slice(i, i + 8192), i + 8192 >= data.length, i === 0)
  assert.equal(await ready, payload.data)
  delete global.window
})
