import { el, button, dialog, busy } from './ui.js'
import { decodeImage } from './bitmap.js'
import { uid } from './model.js'

const controls = [
  'Brightness',
  'Contrast',
  'Saturation',
  'Exposure',
  'Highlights',
  'Shadows',
  'Warmth',
  'Tint',
  'Blur',
  'Sharpness',
]
function render(source, canvas, settings, limit) {
  const scale = Math.min(1, limit / Math.max(source.naturalWidth, source.naturalHeight))
  const w = (canvas.width = Math.max(1, Math.round(source.naturalWidth * scale)))
  const h = (canvas.height = Math.max(1, Math.round(source.naturalHeight * scale)))
  const ctx = canvas.getContext('2d', { willReadFrequently: true })
  ctx.translate(settings.horizontal ? w : 0, settings.vertical ? h : 0)
  ctx.scale(settings.horizontal ? -1 : 1, settings.vertical ? -1 : 1)
  const radius = (settings.Blur || 0) * Math.max(w, h) / 10000
  if (radius > 0) ctx.filter = 'blur(' + radius + 'px)'
  ctx.drawImage(source, 0, 0, w, h)
  ctx.filter = 'none'
  const pixels = ctx.getImageData(0, 0, w, h)
  const data = pixels.data
  const [brightness, contrast, saturation, exposure, highlights, shadows, warmth, tint] =
    controls.map((key) => (settings[key] || 0) / 100)
  const factor = 2 ** exposure
  for (let i = 0; i < data.length; i += 4) {
    const luma = data[i] * 0.2126 + data[i + 1] * 0.7152 + data[i + 2] * 0.0722
    const t = luma / 255
    const lift = 90 * (brightness + highlights * t * t + shadows * (1 - t) * (1 - t))
    for (let c = 0; c < 3; c++) {
      const channel = luma + (data[i + c] - luma) * (1 + saturation)
      const balance = c === 1 ? -tint * 36 : (c === 0 ? warmth : -warmth) * 42 + tint * 12
      data[i + c] = (channel * factor - 128) * (1 + contrast) + 128 + lift + balance
    }
  }
  if (settings.Sharpness > 0) {
    const original = data.slice()
    const strength = settings.Sharpness / 100
    for (let y = 1; y < h - 1; y++) {
      for (let x = 1; x < w - 1; x++) {
        const index = (y * w + x) * 4
        for (let channel = 0; channel < 3; channel++) {
          const i = index + channel
          const average = (original[i-4] + original[i+4] + original[i-w*4] + original[i+w*4]) / 4
          data[i] = original[i] + strength * (original[i] - average) * 2
        }
      }
    }
  }
  ctx.putImageData(pixels, 0, 0)
}

export async function adjustImage(s, o) {
  const original = o.originalAsset || o.asset
  const source = await decodeImage(s.model.assets[original])
  const settings = { ...o.adjustments }
  let frame
  const apply = await dialog('Adjust image', (body, done) => {
    const preview = el('canvas', 'adjust-preview', body)
    function update() {
      cancelAnimationFrame(frame)
      frame = requestAnimationFrame(() => render(source, preview, settings, 480))
    }
    const flips = el('div', 'layer-tabs', body)
    const resetters = []
    for (const key of ['horizontal', 'vertical']) {
      const b = button('Flip ' + key, () => {
        settings[key] = !settings[key]
        sync()
        update()
      })
      const sync = () => b.setAttribute('aria-pressed', String(!!settings[key]))
      resetters.push(sync)
      sync()
      flips.append(b)
    }
    const presets = {
      Original: {},
      Monochrome: {Saturation: -100},
      Warm: {Warmth: 30, Saturation: 8},
      Cool: {Warmth: -30},
      Vivid: {Contrast: 14, Saturation: 24},
    }
    const filterLabel = el('label', 'adjust-value', body, 'Filter')
    const filter = el('select', '', filterLabel)
    filter.setAttribute('aria-label', 'Filter')
    for (const name of [...Object.keys(presets), 'Custom']) filter.add(new Option(name, name))
    filter.lastElementChild.disabled = true
    resetters.push(() => {
      filter.value = Object.keys(presets).find(name =>
        controls.every(key => (settings[key] || 0) === (presets[name][key] || 0))) || 'Custom'
    })
    filter.onchange = () => {
      const preset = presets[filter.value]
      for (const key of controls) settings[key] = preset[key] || 0
      resetters.forEach(sync => sync())
      update()
    }
    for (const key of controls) {
      const label = el('label', 'adjust-value', body, key)
      const output = el('output', '', label)
      const input = el('input', '', label)
      input.type = 'range'
      input.min = ['Sharpness', 'Blur'].includes(key) ? 0 : -100
      input.max = 100
      input.setAttribute('aria-label', key)
      const sync = () => (output.value = input.value = settings[key] || 0)
      input.oninput = () => {
        settings[key] = input.valueAsNumber
        resetters.forEach(refresh => refresh())
        update()
      }
      resetters.push(sync)
      sync()
    }
    resetters.forEach(sync => sync())
    const row = el('div', 'layer-tabs', body)
    row.append(
      button('Reset', () => {
        for (const k of Object.keys(settings)) delete settings[k]
        resetters.forEach((f) => f())
        update()
      }),
      button('Apply', () => done(true), '', 'primary'),
    )
    update()
  })
  cancelAnimationFrame(frame)
  if (!apply) return
  busy('Applying adjustments…')
  try {
    const changed = Object.values(settings).some(Boolean)
    let data
    if (changed) {
      const canvas = document.createElement('canvas')
      render(source, canvas, settings, 2400)
      data = canvas.toDataURL(
        s.model.assets[original].startsWith('data:image/jpeg') ? 'image/jpeg' : 'image/png',
        0.94,
      )
      canvas.width = canvas.height = 1
      if (data === 'data:,' || data.length > 16 * 1024 * 1024)
        throw Error('Cannot save this adjustment. Choose a smaller image.')
    }
    s.edit(() => {
      if (changed) {
        o.originalAsset = original
        o.adjustments = settings
        o.asset = uid()
        s.model.assets[o.asset] = data
      } else {
        o.asset = original
        delete o.originalAsset
        delete o.adjustments
      }
    })
  } finally {
    busy()
  }
}
