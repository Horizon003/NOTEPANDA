import { croppedSource, decodeImage } from './bitmap.js'
export { croppedSource, decodeImage } from './bitmap.js'
import { native } from './bridge.js'
import { el, button, dialog, field, busy } from './ui.js'
import { clamp, uid } from './model.js'
export async function pickImage(session) {
  await session.save()
  const source = await native('image')
  if (!source) return null
  busy('Preparing image…')
  try {
    const img = await decodeImage(source)
    const scale = Math.min(1, 2400 / Math.max(img.naturalWidth, img.naturalHeight))
    const w = Math.max(1, Math.round(img.naturalWidth * scale)),
      h = Math.max(1, Math.round(img.naturalHeight * scale))
    const canvas = document.createElement('canvas')
    canvas.width = w
    canvas.height = h
    const ctx = canvas.getContext('2d')
    ctx.imageSmoothingQuality = 'high'
    ctx.drawImage(img, 0, 0, w, h)
    const data = canvas.toDataURL(
      source.startsWith('data:image/jpeg') ? 'image/jpeg' : 'image/png',
      0.93,
    )
    canvas.width = canvas.height = 1
    if (data.length > 16 * 1024 * 1024)
      throw Error('This image is too large for the project. Choose a smaller picture.')
    return { asset: uid(), data, w, h }
  } finally {
    busy()
  }
}
// Store the crop in normalized source coordinates so that reset, re-edit
// and subsequent exports always use the original image.
export function cropDialog(source, [x, y, w, h]) {
  return dialog('Crop image', (body, done) => {
    const frame = el('div', 'crop-preview', body)
    const img = el('img', '', frame)
    img.src = source
    const zone = el('div', 'crop-zone', frame)
    const values = [x, y, 1 - x - w, 1 - y - h].map((t) => Math.round(t * 100))
    const inputs = []
    const update = () => {
      const [l, t, r, b] = values
      zone.style.inset = t + '% ' + r + '% ' + b + '% ' + l + '%'
      inputs.forEach(([slider, out], i) => {
        slider.value = values[i]
        out.textContent = values[i] + '%'
      })
    }
    for (const [i, label] of ['Left', 'Top', 'Right', 'Bottom'].entries()) {
      const wrap = el('label', 'crop-range', body, label)
      const slider = el('input', '', wrap)
      slider.type = 'range'
      slider.min = 0
      slider.max = 98
      slider.oninput = () => {
        values[i] = clamp(Number(slider.value), 0, 98 - values[(i + 2) % 4])
        update()
      }
      inputs.push([slider, el('span', '', wrap)])
    }
    update()
    const controls = el('div', 'action-row', body)
    controls.append(
      button('Reset', () => {
        values.fill(0)
        update()
      }),
      button(
        'Apply crop',
        () => {
          const [l, t, r, b] = values
          done([l / 100, t / 100, (100 - l - r) / 100, (100 - t - b) / 100])
        },
        'crop',
        'primary',
        true,
      ),
    )
  })
}
