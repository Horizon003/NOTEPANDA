import {palette} from './palette.js'
import { iconsax } from './iconsax.js'
export const $ = (selector, root = document) => root.querySelector(selector)
export const $$ = (selector, root = document) => [...root.querySelectorAll(selector)]
export function el(tag, cls = '', parent = null, text = null) {
  const node = document.createElement(tag)
  node.className = cls
  if (text !== null) node.textContent = text
  if (parent) parent.append(node)
  return node
}
export const esc = (value) =>
  String(value ?? '').replace(
    /[&<>"']/g,
    (char) =>
      ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#39;',
      })[char],
  )
// 24-unit pen shared with the Flutter navigation and Workspace controls.
const strokes = {
  typeface: 'M5 20h5M7 20l4-16h9l-1 4M9 12h7M4 4h7',
  typeSize: 'M2 8V5h13v3M8.5 5v14M5 19h7M16 8l3-3 3 3M19 5v14M16 16l3 3 3-3',
  positionBox: 'M3 3v18M21 3v18M6 8h12v8H6ZM12 3v2M12 19v2',
  corner: 'M3 20V12a9 9 0 0 1 9-9h8M3 5V3h2M17 16h4v4h-4ZM3 16h4v4H3ZM17 3h4v4h-4Z',
  elements: 'M3 3h7v7H3ZM14 6.5a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0M6.5 14l4 7h-8ZM14 17.5l3.5-3.5 3.5 3.5-3.5 3.5Z',
  textBox: 'M3 6v12h18V6ZM9 10V9h6v1M12 9v6M10 15h4M3 4v4M21 4v4M3 16v4M21 16v4',
  sliders: 'M3 6h5m4 0h9M3 12h11m4 0h3M3 18h3m4 0h11M8 4h4v4H8ZM14 10h4v4h-4ZM6 16h4v4H6Z',
  tickColor: 'M6 16l6-13 6 13M8 12h8M3 21h18',
  share:
    'M8 11 16 6M8 13 16 18M2 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0M16 5a3 3 0 1 0 6 0a3 3 0 1 0-6 0M16 19a3 3 0 1 0 6 0a3 3 0 1 0-6 0',
  eye:'M2 12Q12 -3 22 12Q12 27 2 12ZM15 12a3 3 0 1 1-6 0a3 3 0 1 1 6 0',
  hidden:'M3 3L21 21M2 12Q5 7 7 7M10 5Q17 4 22 12L19 16M16 18Q8 22 2 12',
  unlock:'M5 10H19V21H5ZM8 10V7a4 4 0 0 1 8 0M12 14v3',
  lock: 'M5 10H19V21H5ZM8 10V7a4 4 0 0 1 8 0V10M12 14v3',
  symbol: 'M8 20H3V15M21 15v5h-5M8 20C8 16 4 16 4 11a8 8 0 0 1 16 0c0 5-4 5-4 9',
  group: 'M3 3h12v4M3 3v12h4M21 21H9V9H21ZM6 6H3V3H6ZM18 18H21V21H18Z',
  palette: 'M20 14C25 7 16 2 11 3a9 9 0 1 0 3 17C17 19 12 15 15 14Z M7 10h.1M11 7h.1M16 8h.1',
  indent: 'M3 4H21M12 9H21M12 15H21M3 20H21M4 8l4 4-4 4',
  list: 'M4 5h.1M4 12h.1M4 19h.1M9 5H21M9 12H21M9 19H21',
  wrap: 'M3 4H21M3 9H12V17H3ZM16 10H21M16 15H21M3 20H21',
  file: 'M5 3H14L19 8V21H5ZM14 3V8H19M9 12H15M9 16H15',
  addPage: 'M5 3H14L19 8V21H5ZM14 3V8H19M9 14H15M12 11V17',
  pageBreak: 'M5 8V3H19V8M5 16V21H19V16M2 12H6M10 12H14M18 12H22',
  opacity: 'M12 2C9 7 5 10 5 14a7 7 0 0 0 14 0C19 10 15 7 12 2ZM12 9V18Q16 18 16 14',
  edit: 'M4 20l1-5L16 4a3 3 0 0 1 4 4L9 19ZM13 7l4 4',
  grid: 'M3 3H21V21H3ZM3 12H21M12 3V21',
  spacing: 'M7 4V20M4 7l3-3 3 3M4 17l3 3 3-3M13 5H21M13 12H21M13 19H21',
  left: 'M3 5H21M3 10H15M3 15H21M3 20H12',
  center: 'M3 5H21M6 10H18M3 15H21M8 20H16',
  right: 'M3 5H21M9 10H21M3 15H21M12 20H21',
  justify: 'M3 5H21M3 10H21M3 15H21M3 20H21',
  forward: 'M4 10V20H14M9 14H20V3H9ZM14 17l3-3 3 3',
  backward: 'M20 14V4H10M15 10H4V21H15ZM4 7l3 3 3-3',

  back: 'M11 5 4 12l7 7M4 12H21',
  close: 'M5.5 5.5 18.5 18.5M5.5 18.5 18.5 5.5',
  delete: 'M3 6H21M6 6 7 21H17L18 6M9 6V3H15V6M10 10l.5 7M14 10l-.5 7',
  move: 'M12 2.5V21.5M2.5 12H21.5M9 5.5 12 2.5l3 3M9 18.5l3 3 3-3M5.5 9 2.5 12l3 3M18.5 9l3 3-3 3',
  layers: 'M2 8l10-5 10 5-10 5Z M3 12.5l9 4.5 9-4.5 M3 17l9 4.5 9-4.5',
  insert: 'M4 12H20M12 4V20',
  text: 'M4 8V5H19V8M11.5 5V19M8 19H15',
  format: 'M3 20 10 4l7 16M6 14H14M16 6H21M18 10H21',
  style: 'M5 4V20M15 4V20M5 12H15M19 15V20',
  align: 'M3 5H21M3 10H15M3 15H21M3 20H12',
  undo: 'M8 3 3 8l5 5M3 8h12a6 6 0 0 1 0 12H8',
  redo: 'M16 3l5 5-5 5M21 8H9a6 6 0 0 0 0 12h7',
  export: 'M6 10H5Q3 10 3 12V19Q3 21 5 21H19Q21 21 21 19V12Q21 10 19 10H18M12 15V2M7.5 6.5 12 2l4.5 4.5',
  layout: 'M5 4H19Q21 4 21 6V18Q21 20 19 20H5Q3 20 3 18V6Q3 4 5 4ZM3 9H21M10 9V20',
  design: 'M3 3H10V21H3ZM10 9 16 3l5 5-11 11M17 14H21V21H8M6.5 17h.1',
  images: 'M3 4H21V20H3ZM4 17l5-4 3 2 4-5 5 5M7 9a1 1 0 1 0 2 0a1 1 0 1 0-2 0',
  shape: 'M3 3H14V14H3ZM10 15.5a5.5 5.5 0 1 0 11 0a5.5 5.5 0 1 0-11 0',
  table: 'M3 4H21V20H3ZM9 4V20M15 4V20M3 9H21M3 14.5H21',
  chart: 'M3 21H21M6 16V12M12 16V5M18 16V9',
  link: 'M10 14l4-4M8 11l-3 3a4 4 0 0 0 6 6l3-3M10 7l3-3a4 4 0 0 1 6 6l-3 3',
  line: 'M4 20 20 4',
  arrow: 'M4 20 20 4H11M20 4V13',
  rotate: 'M4 3V9H10M4 9a9 9 0 1 1 0 7',
  check: 'M4 12 9 17 20 6',
  more: 'M5 12h.2M12 12h.2M19 12h.2',
  copySheet: 'M10 8h9a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2v-9a2 2 0 0 1 2-2ZM15 5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2',
  pasteSheet: 'M9 4H6a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2h-3M9 3h6v4H9zM8 12h8M8 16h5',
  duplicate: 'M8 8H21V21H8ZM4 16H3V3H16V4',
  crop: 'M3 6H18V21M6 3V18H21',
  play: 'M7 4 20 12 7 20Z',
  resize: 'M4 4l6 6M14 14l6 6M4 10V4H10M14 20H20V14',
  fit: 'M3 8V4H7M17 4H21V8M3 16V20H7M17 20H21V16M8 8H16V16H8Z',
  minus: 'M5 12H19',
  up: 'M5 15l7-7 7 7',
  down: 'M5 9l7 7 7-7',
  next: 'M9 5l7 7-7 7',
  prev: 'M15 5l-7 7 7 7',
  notes: 'M5 3H20V21H5ZM3 7H7M3 12H7M3 17H7M10 8H16M10 12H14',
  dropper: 'M14 8l5-5a2 2 0 0 1 3 3l-5 5M11 5l8 8M13 7 3 17l-1 5 5-1 10-10',
  find: 'M3 10.5a7.5 7.5 0 1 0 15 0a7.5 7.5 0 1 0-15 0M16 16l5 5',
  time: 'M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 7V12l4 2',
}
export function icon(name) {
  if (iconsax[name] && !['undo', 'redo', 'export', 'check', 'insert', 'close'].includes(name))
    return `<svg aria-hidden="true" viewBox="0 0 1024 1024" fill="currentColor" stroke="none"><path d="${iconsax[name]}"/></svg>`
  const path = strokes[name]
  if (!path) throw Error('Missing icon ' + name)
  return (
    '<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="' +
    (name === 'more' ? 3.7 : 1.85) +
    '" stroke-linejoin="round" stroke-linecap="round"><path d="' +
    path +
    '"/></svg>'
  )
}
export function button(label, action, iconName = '', cls = '', show = !iconName) {
  const b = el('button', cls)
  b.type = 'button'
  b.setAttribute('aria-label', label)
  b.title = label
  if (iconName) b.innerHTML = icon(iconName)
  if (show) el('span', '', b, label)
  b.addEventListener('click', async (event) => {
    event.stopPropagation()
    if (b.disabled) return
    try {
      await action(event)
    } catch (error) {
      notice(error.message || 'Could not complete that action.', true)
    }
  })
  return b
}
let toastTimer
export function notice(text, error = false) {
  const box = $('#notice')
  box.textContent = text
  box.hidden = false
  box.classList.toggle('error', error)
  clearTimeout(toastTimer)
  toastTimer = setTimeout(() => (box.hidden = true), error ? 5500 : 2600)
}
export function busy(message = '') {
  $('#busy').hidden = !message
  $('#busy span').textContent = message
}
export const nextPaint = () =>
  new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve)))

export function dialog(title, build, { dismiss = true, wide = false } = {}) {
  return new Promise((resolve) => {
    const sheet = $('#sheet')
    if (sheet.open) sheet.close()
    sheet.replaceChildren()
    sheet.classList.toggle('wide', wide)
    sheet.classList.remove('inspector', 'color-sheet', 'compact-colors', 'mixing')
    const header = el('div', 'sheet-head', sheet)
    el('h2', '', header, title).id = 'sheetTitle'
    const content = el('div', 'sheet-body', sheet)
    let answer = null
    function done(value = null) {
      answer = value
      sheet.close()
    }
    if (dismiss) header.append(button('Close', () => done(), 'close'))
    sheet.oncancel = (e) => {
      if (!dismiss) e.preventDefault()
    }
    sheet.onclick = (e) => {
      if (e.target !== sheet || !dismiss) return
      const r = sheet.getBoundingClientRect()
      if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom)
        done()
    }
    const viewport = window.visualViewport
    const canvas = document.querySelector('.viewport')
    const scroll = canvas && [canvas.scrollLeft, canvas.scrollTop]
    const fitSheet = () => {
      if (!viewport || !sheet.open) return
      const inset = Math.max(0, innerHeight - viewport.height - viewport.offsetTop)
      sheet.style.bottom = inset + 'px'
      sheet.style.top = viewport.offsetTop + 'px'
      sheet.style.maxHeight = Math.max(1, viewport.height - 20) + 'px'
      if (sheet.contains(document.activeElement))
        document.activeElement.scrollIntoView({block: 'nearest'})
    }
    viewport?.addEventListener('resize', fitSheet)
    viewport?.addEventListener('scroll', fitSheet)
    // Keep the slide visible above a live inspector without mutating the
    // saved zoom, object coordinates or export surface.
    let observer
    const surface=document.querySelector('.studio .surface-area')
    sheet.onclose = () => {
      observer?.disconnect()
      if(surface){
        surface.style.transform=''
        surface.classList.remove('inspecting')
      }
      viewport?.removeEventListener('resize', fitSheet)
      viewport?.removeEventListener('scroll', fitSheet)
      for (const key of ['bottom', 'top', 'maxHeight']) sheet.style[key] = ''
      if (canvas?.isConnected) canvas.scrollTo(...scroll)
      resolve(answer)
    }
    build(content, done)
    sheet.showModal()
    fitSheet()
    if(surface && sheet.classList.contains('inspector')){
      const reposition=()=>{
        if(!sheet.open)return
        const top=canvas.getBoundingClientRect().top
        const available=Math.min(canvas.clientHeight,sheet.offsetTop-top)
        if(available<50)return
        const scale=Math.min(1,(available-24)/surface.offsetHeight,(canvas.clientWidth-24)/surface.offsetWidth)
        const dx=(canvas.clientWidth-surface.offsetWidth)/2-surface.offsetLeft+canvas.scrollLeft
        const dy=(available-surface.offsetHeight)/2-surface.offsetTop+canvas.scrollTop
        surface.style.transform='translate('+dx+'px,'+dy+'px) scale('+scale+')'
      }
      surface.classList.add('inspecting')
      observer=new ResizeObserver(reposition)
      observer.observe(sheet)
      observer.observe(canvas)
      reposition()
    }
  })
}
export function ask(title, initial = '', label = 'Name', opts = {}) {
  return dialog(title, (body, done) => {
    const form = el('form', 'form', body)
    const holder = el('label', 'field', form, label)
    const input = el(opts.multi ? 'textarea' : 'input', '', holder)
    input.value = initial
    input.maxLength = opts.maxLength || 100
    input.required = !opts.empty
    if (opts.multi) input.rows = 5
    if (opts.type) input.type = opts.type
    if (opts.min !== undefined) input.min = opts.min
    if (opts.max !== undefined) input.max = opts.max
    if (opts.step) input.step = opts.step
    input.autofocus = true
    requestAnimationFrame(() => {
      input.focus()
      input.select()
    })
    const save = el('button', 'primary', form, opts.ok || 'Apply')
    save.type = 'submit'
    form.onsubmit = (e) => {
      e.preventDefault()
      if (!input.value.trim() && !opts.empty) return
      done(input.value.trim())
    }
  })
}
export function choose(title, choices, description = '') {
  return dialog(title, (body, done) => {
    if (description) el('p', '', body, description)
    for (const [key, label, mark] of choices) {
      body.append(button(label, () => done(key), mark || '', 'choice', true))
    }
  })
}
export function swatches(value, change) {
  const wrap = el('div', 'swatches')
  for (const color of [
    '#21212a',
    '#6a537f',
    '#704abc',
    '#26549a',
    '#147276',
    '#397254',
    '#c03d48',
    '#af5c23',
    '#f7d564',
    '#f7ebaa',
    '#eae4ff',
    '#ffffff', '#000000', '#545454', '#737373', '#a6a6a6', '#d9d9d9',
    '#ff3131', '#ff5757', '#ff66c4', '#cb6ce6', '#8c52ff', '#5e17eb',
    '#0097b2', '#0cc0df', '#5ce1e6', '#38b6ff', '#5271ff', '#004aad',
    '#00bf63', '#7ed957', '#c1ff72', '#ffde59', '#ffbd59', '#ff914d',
  ]) {
    const b = button(color, () => change(color), '', 'swatch', false)
    b.style.setProperty('--swatch', color)
    b.setAttribute('aria-pressed', String(value === color))
    wrap.append(b)
  }
  const custom = el('input', 'custom-color', wrap)
  custom.type = 'color'
  custom.value = value || '#202126'
  custom.setAttribute('aria-label', 'Custom color')
  custom.onchange = () => change(custom.value)
  return wrap
}
export function colorChoice(label, value, clear = false,session,preview,paint) {
  return dialog(label, (body, done) => {
    if(session)palette(body,done,value,session,el,button,swatches,preview,paint)
    else body.append(swatches(value, done))
    if (clear) body.append(button('Clear color', () => done('clear'), 'close', 'choice', true))
  })
}
export function field(name, value, type = 'text', opts = {}) {
  const label = el('label', 'field', null, name)
  let control
  if (Array.isArray(type)) {
    control = el('select', '', label)
    for (const item of type) {
      const [key, title] = Array.isArray(item) ? item : [item, item]
      el('option', '', control, title).value = key
    }
  } else {
    control = el(type === 'textarea' ? 'textarea' : 'input', '', label)
    if (type !== 'textarea') control.type = type
  }
  control.value = value ?? ''
  Object.assign(control, opts)
  return [label, control]
}
export function fields(title, items, action = 'Apply') {
  return dialog(title, (body, done) => {
    const form = el('form', 'form', body)
    const controls = {}
    for (const [key, options] of Object.entries(items)) {
      const [label, item] = field(...options)
      form.append(label)
      controls[key] = item
    }
    const save = el('button', 'primary', form, action)
    save.type = 'submit'
    form.onsubmit = (e) => {
      e.preventDefault()
      done(
        Object.fromEntries(
          Object.entries(controls).map(([k, control]) => [
            k,
            control.type === 'number' ? Number(control.value) : control.value,
          ]),
        ),
      )
    }
  })
}
