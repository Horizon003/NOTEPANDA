import { el } from './ui.js'

export const isPicture = (format) => ['png', 'jpg', 'webp'].includes(format)

export function pageNumbers(text, total) {
  const pages = new Set()
  for (const item of text.split(',')) {
    const match = item.trim().match(/^(\d+)(?:\s*-\s*(\d+))?$/)
    if (!match) return null
    const first = Number(match[1]),
      last = Number(match[2] ?? first)
    if (first < 1 || first > last || last > total) return null
    for (let i = first; i <= last; i++) pages.add(i - 1)
  }
  return [...pages]
}

export function downloadOptions(body, formats, session) {
  const container = el('div', 'download-options', body)
  const select = (label, choices) => {
    const field = el('label', '', container, label)
    const control = el('select', '', field)
    control.setAttribute('aria-label', label)
    for (const [value, name] of choices) control.add(new Option(name, value))
    return control
  }
  const scope = select('Select pages', [
    ['all', 'All slides'],
    ['current', 'This slide'],
    ['custom', 'Custom range'],
  ])
  const pages = el('input', 'studio-search', container)
  pages.placeholder = '1, 3-5'
  pages.setAttribute('aria-label', 'Slide numbers')
  const preset = select('PDF preset', [
    ['standard', 'Standard'],
    ['digital', 'Digital · compressed'],
    ['print', 'Print · high resolution'],
  ])
  const [w, h] = session.size
  const scale = select(
    'Image size',
    [1, 1.5, 2, 3].map((n) => [n, w * n + ' × ' + h * n]),
  )
  const quality = select('Image quality', [
    [0.92, 'High'],
    [0.78, 'Medium'],
    [0.55, 'Low'],
  ])
  const transparent = select('Background', [
    ['normal', 'Keep background'],
    ['clear', 'Transparent'],
  ])
  const format = () => formats.querySelector(':checked').value
  function sync() {
    const ext = format(),
      image = isPicture(ext)
    scope.parentNode.hidden = image
    pages.hidden = image || scope.value !== 'custom'
    pages.setCustomValidity('')
    preset.parentNode.hidden = ext !== 'pdf'
    scale.parentNode.hidden = !image
    quality.parentNode.hidden = !image || ext === 'png'
    transparent.parentNode.hidden = !image || ext === 'jpg'
    help.textContent = image ? 'Exports the current slide as a single image.' : ''
    help.hidden = !image
  }
  const help = el('p', '', container)
  formats.onchange = scope.onchange = pages.oninput = sync
  sync()
  return () => {
    const image = isPicture(format())
    const selected =
      image || scope.value === 'current'
        ? [session.slideIndex]
        : scope.value === 'custom'
          ? pageNumbers(pages.value, session.pageTotal)
          : undefined
    if (selected === null) {
      pages.setCustomValidity('Choose slide numbers from 1 to ' + session.pageTotal + '.')
      pages.reportValidity()
      return null
    }
    return {
      selected,
      preset: preset.value,
      quality: +quality.value,
      scale: +scale.value,
      clear: format() !== 'jpg' && transparent.value === 'clear',
    }
  }
}
