import { croppedSource, decodeImage } from './bitmap.js'
export { croppedSource, decodeImage } from './bitmap.js'
import { native } from './bridge.js'
import { el, button, dialog, field, busy } from './ui.js'
import { clamp, uid } from './model.js'
export async function pickImage(session) {
  await session?.save()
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
export function cropDialog(source, initial, placement) {
  return dialog('Crop image', (body, done) => {
    const stage = el('div', 'canvas-crop', body)
    const frame = el('div', 'crop-preview', stage)
    const radians = placement.angle * Math.PI / 180
    const cos = Math.cos(radians), sin = Math.sin(radians)
    function placeFrame() {
      const [x, y, w, h] = initial
      const width = placement.width / w, height = placement.height / h
      const bounds = stage.getBoundingClientRect()
      if (!bounds.width || !bounds.height) return
      const rotatedW = Math.abs(cos) * width + Math.abs(sin) * height
      const rotatedH = Math.abs(sin) * width + Math.abs(cos) * height
      const margin = 18
      const scale = Math.min(1, (bounds.width - 2 * margin) / rotatedW,
        (bounds.height - 2 * margin) / rotatedH)
      if (scale <= 0) return
      const dx = (.5 - x - w / 2) * width, dy = (.5 - y - h / 2) * height
      const halfW = rotatedW * scale / 2, halfH = rotatedH * scale / 2
      const left = clamp(placement.x - bounds.left + dx*cos - dy*sin,
        margin + halfW, bounds.width - margin - halfW)
      const top = clamp(placement.y - bounds.top + dx*sin + dy*cos,
        margin + halfH, bounds.height - margin - halfH)
      Object.assign(frame.style, {
        width: width * scale + 'px', height: height * scale + 'px',
        left: left + 'px', top: top + 'px',
        transform: 'translate(-50%, -50%) rotate(' + placement.angle + 'deg)',
      })
    }
    const observer = new ResizeObserver(placeFrame)
    observer.observe(stage)
    body.closest('dialog').addEventListener('close', () => observer.disconnect(), {once:true})
    const img = el('img', '', frame)
    img.draggable = false
    img.src = source
    const zone = el('div', 'crop-zone', frame)
    const select = el('select', 'crop-ratios', body)
    select.setAttribute('aria-label', 'Crop ratio')
    for (const name of ['Free', 'Original', '1:1', '4:3', '3:4', '16:9', '9:16', '3:2', '2:3'])
      select.add(new Option(name, name))
    const pointers = new Map()
    let rect = [...initial],
      start,
      handle,
      ratio = 0
    function update(x, y, w, h) {
      w = clamp(w, 0.02, 1)
      h = clamp(h, 0.02, 1)
      if (ratio) {
        w = Math.min(w, h * ratio)
        h = w / ratio
      }
      rect = [clamp(x, 0, 1 - w), clamp(y, 0, 1 - h), w, h]
      ;['left', 'top', 'width', 'height'].forEach((k, i) => (zone.style[k] = rect[i] * 100 + '%'))
    }
    select.onchange = () => {
      const [a, b] = select.value.split(':').map(Number)
      ratio =
        select.value === 'Original' ? 1 : b ? ((a / b) * img.naturalHeight) / img.naturalWidth : 0
      const [x, y, w, h] = rect
      update(...rect)
      update(x + (w - rect[2]) / 2, y + (h - rect[3]) / 2, rect[2], rect[3])
    }
    function measure() {
      const [p, q = p] = pointers.values()
      return { x: (p.x + q.x) / 2, y: (p.y + q.y) / 2, d: Math.hypot(p.x - q.x, p.y - q.y), rect }
    }
    const point = (e) => {
      const b = frame.getBoundingClientRect()
      const dx = e.clientX - b.left - b.width / 2, dy = e.clientY - b.top - b.height / 2
      return {x: .5 + (dx*cos + dy*sin) / frame.offsetWidth,
        y: .5 + (dy*cos - dx*sin) / frame.offsetHeight}
    }
    function adjust(key, [x, y, w, h], dx, dy) {
      if (!key) return update(x + dx, y + dy, w, h)
      const sx = key.includes('w') ? -1 : key.includes('e') ? 1 : 0
      const sy = key.includes('n') ? -1 : key.includes('s') ? 1 : 0
      const maxW = sx < 0 ? x + w : 1 - x,
        maxH = sy < 0 ? y + h : 1 - y
      let nw = clamp(w + sx * dx, 0.02, maxW),
        nh = clamp(h + sy * dy, 0.02, maxH)
      if (ratio) {
        nw = Math.min(
          maxW,
          maxH * ratio,
          !sx || (sy && Math.abs(dy) > Math.abs(dx)) ? nh * ratio : nw,
        )
        nh = nw / ratio
      }
      update(sx < 0 ? x + w - nw : x, sy < 0 ? y + h - nh : y, nw, nh)
    }
    for (const k of ['nw', 'n', 'ne', 'w', 'e', 'sw', 's', 'se']) {
      const grip = el('button', 'crop-grip', zone)
      grip.dataset.edge = k
      grip.setAttribute('aria-label', 'Crop ' + k.toUpperCase())
      grip.style.left = k.includes('w') ? '0' : k.includes('e') ? '100%' : '50%'
      grip.style.top = k.includes('n') ? '0' : k.includes('s') ? '100%' : '50%'
      grip.onkeydown = (e) => {
        const delta = {
          ArrowUp: [0, -0.01],
          ArrowDown: [0, 0.01],
          ArrowLeft: [-0.01, 0],
          ArrowRight: [0.01, 0],
        }[e.key]
        if (delta) {
          e.preventDefault()
          adjust(k, rect, ...delta)
        }
      }
    }
    const move = button('Move crop frame', () => move.focus(), 'move', 'crop-move')
    move.onkeydown = (e) => {
      const delta = {
        ArrowUp: [0, -0.01],
        ArrowDown: [0, 0.01],
        ArrowLeft: [-0.01, 0],
        ArrowRight: [0.01, 0],
      }[e.key]
      if (delta) {
        e.preventDefault()
        adjust(null, rect, ...delta)
      }
    }
    zone.append(move)
    img.style.transformOrigin = '0 0'
    function movePhoto(x, y, w, h) {
      update(x, y, w, h)
      const [u, v, a, b] = rect
      const [left, top, width, height] = start.rect
      const sx = width / a,
        sy = height / b
      img.style.transform =
        'translate(' +
        (left - u * sx) * 100 +
        '%,' +
        (top - v * sy) * 100 +
        '%) scale(' +
        sx +
        ',' +
        sy +
        ')'
      ;['left', 'top', 'width', 'height'].forEach(
        (k, i) => (zone.style[k] = start.rect[i] * 100 + '%'),
      )
    }
    frame.onpointerdown = (e) => {
      if (pointers.size >= 2) return
      frame.setPointerCapture(e.pointerId)
      pointers.set(e.pointerId, point(e))
      handle = e.target.closest('.crop-move') ? 'frame' : e.target.dataset.edge
      start = measure()
    }
    frame.onpointermove = (e) => {
      if (!pointers.has(e.pointerId)) return
      pointers.set(e.pointerId, point(e))
      const now = measure()
      const [x, y, w, h] = start.rect
      if (pointers.size === 1) {
        if (handle)
          return adjust(
            handle === 'frame' ? null : handle,
            start.rect,
            now.x - start.x,
            now.y - start.y,
          )
        return movePhoto(x + start.x - now.x, y + start.y - now.y, w, h)
      }
      const scale = clamp(
        start.d / Math.max(0.001, now.d),
        0.02 / Math.min(w, h),
        1 / Math.max(w, h),
      )
      movePhoto(start.x + (x - now.x) * scale, start.y + (y - now.y) * scale, w * scale, h * scale)
    }
    frame.onlostpointercapture = (e) => {
      img.style.transform = ''
      update(...rect)
      pointers.delete(e.pointerId)
      handle = null
      if (pointers.size) start = measure()
    }
    update(...rect)
    const controls = el('div', 'action-row', body)
    controls.append(
      button('Cancel', () => done()),
      button('Reset', () => {
        ratio = 0
        select.value = 'Free'
        update(0, 0, 1, 1)
      }),
      button('Done', () => done(rect), 'check', 'primary', true),
    )
  })
}
