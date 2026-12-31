import { decorateTool } from './notebook-icons.js'
import { button, el, dialog, colorChoice, choose } from './ui.js'
import { uid, fontList, textBox, clamp, boxWeight } from './model.js'
import { slideTitles, deckTemplate, layoutFor } from './templates.js'
import { drawObject, scaledPreview } from './render.js'
import { arranged } from './hierarchy.js'

function search(body, label) {
  const input = el('input', 'studio-search', body)
  input.type = 'search'
  input.placeholder = label
  input.setAttribute('aria-label', label)
  input.oninput = () => {
    const query = input.value.trim().toLowerCase()
    for (const b of body.querySelectorAll('[data-search]'))
      b.hidden = !b.dataset.search.toLowerCase().includes(query)
  }
}
function panel(body) {
  body.closest('dialog').classList.add('inspector')
  return el('div', 'studio-grid', body)
}
function action(row, name, run, mark = '') {
  const b = button(name, run, mark, 'studio-action', true)
  row.append(b)
  b.dataset.search = name
  return b
}
function slider(body, name, value, min, max, onChange, step = 1) {
  const label = el('label', 'studio-range', body, name)
  const row = el('div', 'studio-step', label)
  const range = el('input', '', row)
  range.type = 'range'
  const number = el('input')
  number.type = 'number'
  for (const control of [range, number]) {
    Object.assign(control, { min, max, step, value })
    control.setAttribute('aria-label', name + (control === range ? ' slider' : ''))
  }
  function update(n) {
    range.value = number.value = clamp(+n, min, max)
    onChange(+range.value)
  }
  range.oninput = () => update(range.value)
  number.oninput = () => {
    if (number.value && number.checkValidity()) update(number.value)
  }
  number.onchange = () => update(number.value || range.value)
  row.append(
    button('Decrease ' + name, () => update(+range.value - step), 'minus'),
    number,
    button('Increase ' + name, () => update(+range.value + step), 'insert'),
  )
}
function visit(node, fn) {
  fn(node)
  node.content?.forEach((child) => visit(child, fn))
}
// Whole-box edits override only the chosen property, including pasted inline styles.
export function boxPatch(o, patch) {
  const doc = JSON.parse(JSON.stringify(o.doc))
  visit(doc, (n) => {
    if (n.attrs) {
      for (const [k, a] of [
        ['family', 'font'],
        ['fontSize', 'size'],
        ['color', 'ink'],
        ['align', 'textAlign'],
        ['lineHeight', 'spacing'],
      ])
        if (k in patch) delete n.attrs[a]
    }
    for (const m of n.marks || [])
      if (m.type === 'textStyle' && m.attrs) {
        for (const [k, a] of [
          ['family', 'fontFamily'],
          ['fontSize', 'fontSize'],
          ['color', 'color'],
        ])
          if (k in patch) delete m.attrs[a]
      }
  })
  return { ...patch, doc }
}
export class Studio {
  constructor(toolbar) {
    this.t = toolbar
    this.s = toolbar.s
  }
  async elements() {
    const obj = this.t.objects
    const items = []
    obj.insert((label, run, icon) => items.push([label, run, icon]))
    const selected = await dialog('Elements', (body, done) => {
      search(body, 'Search elements')
      body.closest('dialog').classList.add('np-elements')
      const grid = el('div', 'studio-grid catalog', body)
      for (const [name, run, icon] of items) {
        const tile = action(grid, name, () => done(run), icon)
        decorateTool(tile, icon)
      }
      const empty = el('p', 'element-empty', body, 'No matching elements. Try “Shape” or “Table”.')
      empty.hidden = true
      body.querySelector('input').addEventListener('input', () => {
        empty.hidden = !!grid.querySelector('button:not([hidden])')
      })
    })
    if (selected) await selected()
  }
  photos() {
    return this.t.objects.image()
  }
  async templates() {
    const s = this.s,
      cleanups = []
    const index = await dialog('Templates', (body, done) => {
      search(body, 'Search presentation templates')
      const grid = el('div', 'studio-grid', body)
      slideTitles.forEach((name, i) => {
        if (!i) return
        const b = action(grid, name, () => done(i))
        b.classList.add('deck-option')
        const cover = el('div', 'studio-preview')
        b.prepend(cover)
        cleanups.push(scaledPreview(cover, deckTemplate(i, true)))
      })
    })
    cleanups.forEach((f) => f())
    if (!index) return
    const deck = deckTemplate(index)
    const pages = await dialog(slideTitles[index], (body, done) => {
      body.append(
        button(
          'Apply all 10 pages',
          () => done(deck.slides.map((_, i) => i)),
          'layout',
          'primary',
          true,
        ),
      )
      el('p', '', body, 'Replaces a blank slide or inserts after the current slide.')
      const grid = el('div', 'studio-grid', body)
      deck.slides.forEach((_, i) => {
        const b = action(grid, 'Page ' + (i + 1), () => done([i]))
        b.classList.add('deck-option')
        const cover = el('div', 'studio-preview')
        b.prepend(cover)
        cleanups.push(scaledPreview(cover, deck, i))
      })
    })
    cleanups.forEach((f) => f())
    if (!pages) return
    const empty =
      !s.slide.objects.length && !s.slide.image && !s.slide.notes && s.slide.bg === '#ffffff'
    const at = s.slideIndex + (empty ? 0 : 1)
    s.slideChange(() => {
      const key = uid()
      if (deck.assets.cover) s.model.assets[key] = deck.assets.cover
      s.model.slides.splice(
        at,
        empty ? 1 : 0,
        ...pages.map((i) => layoutFor(index, i, key, s.model.ratio)),
      )
      s.model.theme = index
    }, at)
  }
  async lettering() {
    const s = this.s,
      [w, h] = s.size
    const options = [
      ['Add a text box', 'Your paragraph text', 44, false],
      ['Add a heading', 'Heading', 76, true],
      ['Add a subheading', 'Subheading', 52, true],
      ['Add body text', 'Body text', 32, false],
    ]
    const chosen = await dialog('Text', (body, done) => {
      search(body, 'Search text styles')
      for (const item of options) {
        const b = action(body, item[0], () => done(item))
        b.style.fontSize = Math.round(item[2] / 3) + 'px'
        b.style.fontWeight = item[3] ? '700' : '400'
        b.classList.add('style-option')
      }
    })
    if (!chosen) return
    const [, label, fontSize, bold] = chosen
    s.insert(
      textBox(label, w * 0.14, h / 2 - fontSize * 0.8, w * 0.72, fontSize * 1.6, {
        fontSize,
        bold,
        align: 'center',
        family: 'DM Sans',
      }),
      true,
    )
  }
  typography(add) {
    add('Font', () => this.font(), 'typeface')
    add('Text styles', () => this.styles(), 'style')
    add('Font size', () => this.size(), 'typeSize')
    const color = add('Color', () => this.color(), 'tickColor')
    color.style.setProperty('--letter-color', this.s.object.color)
    add('Format', () => this.format(), 'format')
    add('Advanced', () => this.spacing(), 'sliders')
  }
  change(patch) {
    this.t.objects.change(boxPatch(this.s.object, patch))
  }
  preview(o, patch) {
    const node = this.s.nodeFor(o.id)
    if (!node) return
    const next = drawObject(
      { ...o, ...patch },
      this.s.model.assets,
      (o.page || 0) * this.s.objectOffset,
    )
    node.replaceWith(next)
  }
  async font() {
    const s = this.s,
      o = s.object
    const selection = s.textEditor?.state.selection
    s.stopText()
    const fonts = new Set()
    for (const slide of s.model.slides || [{ objects: s.objects }])
      for (const item of slide.objects) if (item.family) fonts.add(item.family)
    let current = o.family
    const result = await dialog('Font', (body, done) => {
      search(body, 'Search fonts')
      const strip = el('div', 'palette-strip quick-fonts', body)
      const grid = panel(body)
      grid.classList.add('font-library')
      for (const name of new Set([...fonts, ...fontList])) {
        const b = action(grid, name, () => {
          current = name
          this.preview(o, boxPatch(o, { family: name }))
          for (const option of grid.children)
            option.setAttribute('aria-pressed', String(option === b))
        })
        b.style.fontFamily = name
        const chip = button('Preview ' + name, () => b.click(), '', 'font-chip', false)
        chip.textContent = name
        chip.style.fontFamily = name
        strip.append(chip)
        b.setAttribute('aria-pressed', String(name === current))
        if (fonts.has(name)) el('small', '', b, 'In design')
      }
      body.append(button('Apply', () => done(current), 'check', 'primary', true))
    })
    this.preview(o, {})
    if (result) this.change({ family: result })
    if (selection && s.object?.id === o.id) s.editText([selection.from, selection.to])
  }
  async color() {
    const s = this.s,
      o = s.object
    const selection = s.textEditor?.state.selection
    s.stopText()
    const value = await colorChoice('Text color', o.color, false, s, (c) =>
      this.preview(o, boxPatch(o, { color: c })),
    )
    this.preview(o, {})
    if (value) this.change({ color: value })
    if (selection && s.object?.id === o.id) s.editText([selection.from, selection.to])
  }
  async controls(title, options, build) {
    const s = this.s,
      o = s.object
    const selection = s.textEditor?.state.selection
    s.stopText()
    const patch = {}
    const result = await dialog(title, (body, done) => {
      panel(body)
      for (const [key, label, value, min, max, step] of options)
        slider(
          body,
          label,
          value,
          min,
          max,
          (n) => {
            patch[key] = n
            this.preview(o, build(patch))
          },
          step,
        )
      body.append(button('Apply', () => done(build(patch)), 'check', 'primary', true))
    })
    this.preview(o, {})
    if (result) this.t.objects.change(result)
    if (selection && s.object?.id === o.id) s.editText([selection.from, selection.to])
  }
  size() {
    const o = this.s.object
    return this.controls(
      'Font size',
      [['points', 'Points', Math.round(o.fontSize * 7.5) / 10, 4.5, 300, 0.1]],
      (p) => boxPatch(o, p.points ? { fontSize: Math.round((p.points * 400) / 3) / 100 } : {}),
    )
  }
  spacing() {
    const o = this.s.object
    return this.controls(
      'Advanced typography',
      [
        ['tracking', 'Letter spacing (px)', o.tracking || 0, -2, 24, 0.1],
        ['lineHeight', 'Line height', o.lineHeight, 0.75, 4, 0.05],
        ['fontSize', 'Font size (px)', o.fontSize, 6, 400, 0.1],
      ],
      (p) => boxPatch(o, p),
    )
  }
  async styles() {
    const choice = await choose('Text styles', [
      [76, 'Heading'],
      [52, 'Subheading'],
      [32, 'Body'],
    ])
    if (choice) {
      const o = this.s.object,
        patch = boxPatch(o, { fontSize: choice, bold: false })
      patch.doc = boxWeight(patch.doc, choice !== 32)
      this.t.objects.change(patch)
    }
  }
  async format() {
    const s = this.s,
      o = s.object
    s.stopText()
    const patch = boxPatch(o, { bold: false })
    const result = await dialog('Format', (body, done) => {
      const grid = panel(body)
      grid.classList.add('format-grid')
      const runs = []
      visit(patch.doc, (n) => {
        if (n.type === 'text') runs.push(n)
      })
      const repaint = () => this.preview(o, patch)
      for (const type of ['bold', 'italic', 'underline', 'strike']) {
        const active = () =>
          runs.length > 0 && runs.every((n) => n.marks?.some((m) => m.type === type))
        const b = action(grid, type[0].toUpperCase() + type.slice(1), () => {
          const remove = active()
          for (const n of runs) {
            n.marks = (n.marks || []).filter((m) => m.type !== type)
            if (!remove) n.marks.push({ type })
          }
          b.setAttribute('aria-pressed', String(active()))
          repaint()
        })
        b.setAttribute('aria-pressed', String(active()))
      }
      action(grid, 'Case', () => {
        const upper = runs.some((n) => n.text !== n.text.toUpperCase())
        for (const n of runs) n.text = upper ? n.text.toUpperCase() : n.text.toLowerCase()
        repaint()
      })
      const row = el('div', 'studio-grid format-grid', body)
      for (const align of ['left', 'center', 'right', 'justify']) {
        const b = action(
          row,
          align,
          () => {
            patch.align = align
            visit(patch.doc, (n) => {
              if (n.attrs) delete n.attrs.textAlign
            })
            for (const item of row.children) item.setAttribute('aria-pressed', String(item === b))
            repaint()
          },
          align,
        )
        b.setAttribute('aria-pressed', String(o.align === align))
      }
      const prefixes = new Set()
      visit(patch.doc, (n) => {
        if (
          ['paragraph', 'heading'].includes(n.type) &&
          /^(?:[•◆★➜]|\d+\.) $/.test(n.content?.[0]?.text || '')
        )
          prefixes.add(n)
      })
      const list = el('div', 'studio-grid format-grid', body)
      for (const [name, symbol] of [
        ['None', ''],
        ['Numbers', '1.'],
        ['Bullet', '•'],
        ['Diamond', '◆'],
        ['Star', '★'],
        ['Arrow', '➜'],
      ]) {
        action(list, name, () => {
          const paragraphs = []
          visit(patch.doc, (n) => {
            if (['paragraph', 'heading'].includes(n.type)) paragraphs.push(n)
          })
          paragraphs.forEach((n, i) => {
            if (prefixes.has(n)) n.content.shift()
            n.content = (n.content || []).filter((c) => c.type !== 'text' || c.text)
            if (symbol) {
              n.content.unshift({
                type: 'text',
                text: (symbol === '1.' ? i + 1 + '.' : symbol) + ' ',
              })
              prefixes.add(n)
            } else prefixes.delete(n)
          })
          repaint()
        })
      }
      body.append(button('Apply', () => done(patch), 'check', 'primary', true))
    })
    this.preview(o, {})
    if (result) this.t.objects.change(result)
  }
  async position() {
    const s = this.s,
      o = s.object,
      [w, h] = s.size
    const result = await dialog('Position', (body, done) => {
      const tabs = panel(body)
      tabs.classList.add('position-tabs')
      const area = el('div', 'studio-grid', body)
      const show = (key) => {
        for (const b of tabs.children) b.setAttribute('aria-pressed', String(b.title === key))
        area.replaceChildren()
        if (key === 'Arrange') {
          for (const [name, op, icon] of [
            ['Forward', 'up', 'forward'],
            ['Backward', 'down', 'backward'],
            ['To front', 'front', 'up'],
            ['To back', 'back', 'down'],
          ]) {
            const order = arranged(s.objects, s.activeObjects, op)
            action(
              area,
              name,
              () => done(() => s.edit(() => s.objects.splice(0, s.objects.length, ...order))),
              icon,
            ).disabled = order.every((item, i) => item === s.objects[i])
          }
        } else if (key === 'Align') {
          for (const [name, op, icon] of [
            ['Top', 'top', 'up'],
            ['Left', 'left', 'left'],
            ['Middle', 'v', 'align'],
            ['Center', 'h', 'center'],
            ['Bottom', 'bottom', 'down'],
            ['Right', 'right', 'right'],
          ])
            action(area, name, () => done(() => this.t.objects.align(op)), icon)
        } else {
          const form = el('form', 'studio-grid geometry', area)
          const inputs = {}
          for (const [k, name, min, max] of [
            ['w', 'Width (px)', 4, w * 2],
            ['h', 'Height (px)', 2, h * 2],
            ['x', 'X (px)', -w * 2, w - 1],
            ['y', 'Y (px)', -h * 2, h - 1],
            ['angle', 'Rotation (°)', -360, 360],
          ]) {
            const label = el('label', 'field', form, name)
            const input = (inputs[k] = el('input', '', label))
            Object.assign(input, {
              type: 'number',
              step: 'any',
              min,
              max,
              required: true,
              value: +o[k].toFixed(3),
            })
          }
          let lock = !!o.lock
          const toggle = action(
            form,
            'Lock ratio',
            () => {
              lock = !lock
              toggle.setAttribute('aria-pressed', String(lock))
              if (lock) inputs.w.oninput()
            },
            'lock',
          )
          toggle.setAttribute('aria-pressed', String(lock))
          inputs.w.oninput = () => {
            if (lock) inputs.h.value = +((inputs.w.value * o.h) / o.w).toFixed(3)
          }
          inputs.h.oninput = () => {
            if (lock) inputs.w.value = +((inputs.h.value * o.w) / o.h).toFixed(3)
          }
          el('button', 'primary', form, 'Apply').type = 'submit'
          form.onsubmit = (e) => {
            e.preventDefault()
            const patch = Object.fromEntries(Object.entries(inputs).map(([k, v]) => [k, +v.value]))
            patch.x = Math.max(1 - patch.w, patch.x)
            patch.y = Math.max(1 - patch.h, patch.y)
            done(() => this.t.objects.change({ ...patch, lock }))
          }
        }
      }
      for (const name of ['Arrange', 'Align', 'Advanced']) action(tabs, name, () => show(name))
      show('Arrange')
    })
    if (result) await result()
  }
  async replaceShape() {
    const options = [
      ['rect', 'Rectangle'],
      ['round', 'Rounded rectangle'],
      ['ellipse', 'Circle'],
      ['diamond', 'Diamond'],
      ['heart', 'Heart'],
      ['star', 'Star'],
      ...[3, 5, 6, 7, 8, 10, 12, 16, 18].map((n) => [n, n === 3 ? 'Triangle' : n + ' sides']),
    ]
    const value = await dialog('Shape', (body, done) => {
      const grid = panel(body)
      grid.classList.add('catalog')
      for (const [key, name] of options) {
        const patch = typeof key === 'number' ? { style: 'polygon', sides: key } : { style: key }
        const b = action(grid, name, () => done(patch))
        const shape = drawObject(
          {
            ...this.s.object,
            ...patch,
            x: 0,
            y: 0,
            w: 42,
            h: 42,
            strokeWidth: 0,
            fill: 'currentColor',
            gradient: null,
            angle: 0,
            opacity: 1,
            radius: undefined,
            shadow: 0,
          },
          {},
        )
        shape.style.position = 'relative'
        b.prepend(shape)
      }
    })
    if (value)
      this.t.objects.change({ radius: undefined, sides: undefined, gradient: null, ...value })
  }
  corners() {
    const o = this.s.object
    const radius = o.radius ?? (o.style === 'round' ? 16 : 0)
    return this.controls(
      'Corners',
      [
        ['rounding', 'Corner rounding', radius * 2, 0, 100],
        ['sides', 'Sides', o.sides || 4, 3, 32],
      ],
      (p) => {
        const sides = p.sides || o.sides || 4
        return {
          style: sides === 4 ? 'round' : 'polygon',
          radius: (p.rounding ?? radius * 2) / 2,
          sides,
        }
      },
    )
  }
}
