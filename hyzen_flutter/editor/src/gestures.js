import { button, el, $$, notice } from './ui.js'
import { position } from './render.js'
import { clamp } from './model.js'

const distance = (a, b) => Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY)
const middle = (a, b) => ({ x: (a.clientX + b.clientX) / 2, y: (a.clientY + b.clientY) / 2 })
const rotate = (x, y, angle) => {
  const t = (angle * Math.PI) / 180,
    c = Math.cos(t),
    s = Math.sin(t)
  return [x * c - y * s, x * s + y * c]
}
function aligned(value, span, candidates, limit) {
  let shift = limit,
    guide = null
  for (const target of candidates) {
    for (const anchor of [value, value + span / 2, value + span]) {
      const gap = target - anchor
      if (Math.abs(gap) < Math.abs(shift)) {
        guide = target
        shift = gap
      }
    }
  }
  return [guide === null ? value : value + shift, guide]
}
function bounds(items) {
  const left = Math.min(...items.map((o) => o.x))
  const top = Math.min(...items.map((o) => o.y))
  return {
    x: left,
    y: top,
    w: Math.max(...items.map((o) => o.x + o.w)) - left,
    h: Math.max(...items.map((o) => o.y + o.h)) - top,
    angle: 0,
    page: items[0].page,
  }
}
export class CanvasGestures {
  constructor(session) {
    this.s = session
    const v = session.viewport
    v.addEventListener('pointerdown', (e) => this.down(e))
    v.addEventListener('pointermove', (e) => {
      if (!this.action || this.action.id !== e.pointerId) return
      this.pending = e
      if (!this.frame) this.frame = requestAnimationFrame(() => this.flush())
    })
    v.addEventListener('pointerup', (e) => this.up(e))
    v.addEventListener('pointercancel', (e) => this.up(e, true))
    v.addEventListener('lostpointercapture', (e) => {
      if (e.target === v && this.action?.id === e.pointerId) this.up(e, true)
    })
    v.addEventListener(
      'touchstart',
      (event) => {
        if (event.touches.length !== 2) return
        this.cancel()
        const [a, b] = event.touches
        this.pinch = {
          span: Math.max(6, distance(a, b)),
          center: middle(a, b),
          scale: session.zoom,
        }
        event.preventDefault()
      },
      { passive: false },
    )
    v.addEventListener(
      'touchmove',
      (e) => {
        if (!this.pinch || e.touches.length !== 2) return
        e.preventDefault()
        const [a, b] = e.touches,
          p = middle(a, b),
          rect = v.getBoundingClientRect(),
          before = this.pinch.center
        session.setZoom((this.pinch.scale * distance(a, b)) / this.pinch.span, {
          x: before.x - rect.left,
          y: before.y - rect.top,
        })
        v.scrollBy(before.x - p.x, before.y - p.y)
        this.pinch.center = p
      },
      { passive: false },
    )
    for (const type of ['touchend', 'touchcancel'])
      v.addEventListener(type, (e) => {
        if (e.touches.length < 2) this.pinch = null
      })
    v.addEventListener(
      'wheel',
      (event) => {
        if (!event.ctrlKey && !event.metaKey) return
        event.preventDefault()
        const rect = v.getBoundingClientRect()
        session.setZoom(session.zoom * Math.exp(-event.deltaY * 0.004), {
          x: event.clientX - rect.left,
          y: event.clientY - rect.top,
        })
      },
      { passive: false },
    )
    v.addEventListener('click', (e) => {
      const o = e.target.closest('.object')
      if (e.detail === 0 && o && !o.classList.contains('typing')) session.selectObject(o.dataset.id)
      if (e.target.closest('a')) e.preventDefault()
    })
  }
  flush() {
    cancelAnimationFrame(this.frame)
    this.frame = null
    const event = this.pending
    this.pending = null
    if (event) this.drag(event)
  }
  drawHandles(geometryOnly = false) {
    const s = this.s
    const objects = s.activeObjects
    const signature = objects.map((o) => o.id).join(',')
    if (this.signature !== signature) {
      s.handles.replaceChildren()
      this.signature = signature
      this.outlines = new Map()
      this.guideX = this.guideY = null
    }
    if (!geometryOnly)
      for (const [index, node] of $$('.object', s.objectLayer).entries()) {
        const o = s.objects[index]
        if (node.classList.contains('typing')) {
          node.removeAttribute('role')
          node.removeAttribute('tabindex')
          continue
        }
        node.setAttribute('role', 'button')
        node.tabIndex = 0
        node.setAttribute('aria-label', (o?.alt || o?.type || 'Element') + ' ' + (index + 1))
        node.setAttribute('aria-pressed', String(s.selected.includes(node.dataset.id)))
        node.onkeydown = (e) => {
          if (e.target !== node) return
          if (e.key === 'Enter' || e.key === ' ') {
            e.preventDefault()
            if (!s.move && o?.type === 'text' && s.selected.includes(o.id)) s.editText()
            else s.selectObject(node.dataset.id)
          }
        }
      }
    if (!objects.length) return
    if (objects.length > 1) for (const o of objects) this.outline(o, false)
    const box = objects.length === 1 ? objects[0] : bounds(objects)
    this.outline(box, true)
    this.guideX ??= el('div', 'guide vertical', s.handles)
    this.guideY ??= el('div', 'guide horizontal', s.handles)
    this.guideX.hidden = this.guideY.hidden = true
  }
  outline(o, interactive) {
    const s = this.s,
      z = s.zoom
    const key = interactive ? 'primary' : o.id
    let box = this.outlines.get(key)
    if (!box) {
      box = el('div', 'boundary' + (interactive ? ' primary-boundary' : ''), s.handles)
      box.controls = new Map()
      this.outlines.set(key, box)
    }
    const w = o.w * z,
      h = o.h * z
    Object.assign(box.style, {
      width: w + 'px',
      height: h + 'px',
      left: o.x * z + 'px',
      top: (o.y + (o.page || 0) * s.objectOffset) * z + 'px',
      transform: 'rotate(' + o.angle + 'deg)',
    })
    if (!interactive) return
    const shown = new Set()
    const add = (x, y, kind, label, mark = '', action = null) => {
      shown.add(kind)
      let b = box.controls.get(kind)
      if (!b) {
        b = button(
          label,
          action || (() => this.keyboardHandle(kind)),
          mark,
          'handle ' + kind,
          false,
        )
        if (kind !== 'remove') b.dataset.handle = kind
        box.controls.set(kind, b)
        box.append(b)
      }
      b.style.left = x + 'px'
      b.style.top = y + 'px'
      b.style.setProperty('--upright', -o.angle + 'deg')
    }
    // Keep touch targets unscaled. At very small zoom show a two-handle
    // strip and one proportional corner, plus precise controls in Resize.
    const left = Math.max(-o.x * z, Math.min(0, (w - 50) / 2))
    const right = Math.min((s.size[0] - o.x) * z, Math.max(w, left + 50))
    const top = Math.max(-o.y * z, Math.min(0, (h - 50) / 2))
    // Place the visible 31 px controls tangent to the two corners. An
    // inside handle would obscure the first characters at fit-to-screen
    // scale. Along a page edge, use the available side instead.
    const lift = top === 0 && o.y * z >= 25 ? 16 : 0
    const outsideLeft = !lift && o.x * z >= 25 ? 16 : 0
    const outsideRight = !lift && (s.size[0] - o.x - o.w) * z >= 25 ? 16 : 0
    add(
      Math.min(left, right - 50) - outsideLeft,
      top - lift,
      'remove',
      'Delete selection',
      'close',
      () => s.deleteSelection(),
    )
    add(right + outsideRight, top - lift, 'move', 'Move selection', 'move')
    if (s.selected.length > 1) return
    const bottom = Math.max(h, top + 50)
    add(right, bottom, 'se', 'Resize from bottom right', 'resize')
    if (w >= 50 && h >= 42) add(left, bottom, 'sw', 'Resize from bottom left')
    // Leave the centre of a thin text box available for a second tap to
    // edit. When it is short, an unscaled 48 px edge grip covers the text.
    if (w >= 103 && h >= 54) {
      add(w / 2, 0, 'n', 'Resize from top')
      if (h >= 53) add(w / 2, bottom, 's', 'Resize from bottom')
    }
    if (h >= 103 && w >= 54) {
      add(0, h / 2, 'w', 'Resize from left')
      if (w >= 52) add(w, h / 2, 'e', 'Resize from right')
    }
    if (w >= 58 && h >= 42) {
      const below = (o.y + o.h) * z + 52 <= s.size[1] * z
      // Keep the rotation hit target separate from both corner tools.
      const above = w >= 98 ? -49 : top - lift - 49
      if (below || o.y * z + above >= 0)
        add(w / 2, below ? h + 49 : above, 'rotate', 'Rotate selection', 'rotate')
    }
    for (const [key, control] of box.controls)
      if (!shown.has(key)) {
        control.remove()
        box.controls.delete(key)
      }
  }
  keyboardHandle(kind) {
    if (kind === 'move') this.s.toolbar.show('move')
    else this.s.toolbar.show('object')
  }
  down(e) {
    if (!e.isPrimary || e.button !== 0 || this.pinch) return
    const s = this.s,
      target = e.target,
      handle = target.closest('[data-handle]')?.dataset.handle
    if (target.closest('button') && !handle) return
    const node = target.closest('.object')
    if (!handle && node?.classList.contains('typing')) return
    this.didDrag = false
    this.tap = null
    if (!handle && (!node || s.multi)) {
      this.tap = { x: e.clientX, y: e.clientY, id: e.pointerId, object: node?.dataset.id }
      if (node) e.preventDefault()
      return
    }
    e.preventDefault()
    s.stopText()
    const editOnTap =
      !handle && !s.move && s.object?.id === node.dataset.id && s.object.type === 'text'
    if (!handle && !s.selected.includes(node.dataset.id)) s.selectObject(node.dataset.id)
    const items = s.activeObjects
    if (!items.length) return
    const frame = s.frame(),
      selected = items.map((o) => ({ ...o })),
      first = selected[0]
    const rect = s.surfaceArea.getBoundingClientRect()
    const cx = rect.left + (first.x + first.w / 2) * s.zoom,
      cy = rect.top + (first.y + first.h / 2 + (first.page || 0) * s.objectOffset) * s.zoom
    const [w, h] = s.size,
      targetsX = [0, w / 2, w],
      targetsY = [0, h / 2, h]
    for (const o of s.objects) {
      if (o.page !== first.page || s.selected.includes(o.id)) continue
      targetsX.push(o.x, o.x + o.w / 2, o.x + o.w)
      targetsY.push(o.y, o.y + o.h / 2, o.y + o.h)
    }
    const group = bounds(selected)
    this.action = {
      id: e.pointerId,
      kind: handle || 'move',
      x: e.clientX,
      y: e.clientY,
      frame,
      items,
      selected,
      nodes: items.map((o) => s.nodeFor(o.id)),
      editOnTap,
      handle: !!handle,
      group,
      targetsX,
      targetsY,
      cx,
      cy,
      theta: Math.atan2(e.clientY - cy, e.clientX - cx),
    }
    s.viewport.setPointerCapture(e.pointerId)
    s.dragging = true
  }
  drag(e) {
    const a = this.action,
      s = this.s
    if (!a || e.pointerId !== a.id) return
    const dx = (e.clientX - a.x) / s.zoom,
      dy = (e.clientY - a.y) / s.zoom
    if (!this.didDrag && Math.hypot(dx, dy) * s.zoom < 3) return
    this.didDrag = true
    const [w, h] = s.size,
      o = a.items[0],
      before = a.selected[0],
      kind = a.kind
    let gx = null,
      gy = null
    if (kind === 'move') {
      const { x, y, w: bw, h: bh } = a.group
      const tolerance = e.altKey ? 0 : 5 / s.zoom
      let [tx, xLine] = aligned(x + dx, bw, a.targetsX, tolerance)
      let [ty, yLine] = aligned(y + dy, bh, a.targetsY, tolerance)
      gx = xLine
      gy = yLine
      tx = clamp(tx, Math.min(0, w - bw), Math.max(0, w - bw))
      ty = clamp(ty, Math.min(0, h - bh), Math.max(0, h - bh))
      for (const [i, item] of a.items.entries()) {
        item.x = a.selected[i].x + tx - x
        item.y = a.selected[i].y + ty - y
      }
    } else if (kind === 'rotate') {
      const angle =
        before.angle + ((Math.atan2(e.clientY - a.cy, e.clientX - a.cx) - a.theta) * 180) / Math.PI
      const snap = Math.round(angle / 15) * 15
      o.angle = Math.round(Math.abs(snap - angle) < 3 ? snap : angle) % 360
    } else {
      const [u, v] = rotate(dx, dy, -before.angle)
      const x = kind.includes('e') ? 1 : kind.includes('w') ? -1 : 0
      const y = kind.includes('s') ? 1 : kind.includes('n') ? -1 : 0
      let width = clamp(before.w + u * x, 8, 2 * w)
      let height = clamp(before.h + v * y, 4, 2 * h)
      if (o.lock || e.shiftKey) {
        const ratio = before.w / before.h
        if (!y || (x && Math.abs(u) > Math.abs(v * ratio))) height = width / ratio
        else width = height * ratio
      }
      const [ox, oy] = rotate(
        ((width - before.w) * x) / 2,
        ((height - before.h) * y) / 2,
        before.angle,
      )
      o.x = clamp(before.x + (before.w - width) / 2 + ox, 8 - width, w - 8)
      o.y = clamp(before.y + (before.h - height) / 2 + oy, 4 - height, h - 4)
      o.w = width
      o.h = height
    }
    for (const [i, item] of a.items.entries())
      position(a.nodes[i], item, (item.page || 0) * s.objectOffset)
    this.drawHandles(true)
    if (gx !== null) {
      this.guideX.hidden = false
      this.guideX.style.left = gx * s.zoom + 'px'
    }
    if (gy !== null) {
      this.guideY.hidden = false
      this.guideY.style.top = (gy + (o.page || 0) * s.objectOffset) * s.zoom + 'px'
    }
  }
  up(e, cancel = false) {
    const s = this.s,
      a = this.action,
      tap = this.tap
    this.tap = null
    if (a && a.id === e.pointerId) {
      if (cancel) {
        this.cancel()
        return
      }
      this.flush()
      this.action = null
      s.dragging = false
      if (this.didDrag) {
        s.record(a.frame)
        s.drawObjects()
        s.toolbar.refresh()
      } else if (a.handle) this.keyboardHandle(a.kind)
      else if (a.editOnTap) s.editText()
      return
    }
    if (
      !tap ||
      tap.id !== e.pointerId ||
      cancel ||
      this.pinch ||
      Math.hypot(tap.x - e.clientX, tap.y - e.clientY) > 8
    )
      return
    if (!tap.object) {
      if (s.selected.length) s.select([])
      if (!s.move && s.toolbar.open && !e.target.closest('.tiptap')) s.toolbar.show('')
      return
    }
    if (
      !s.multi &&
      s.selected.length === 1 &&
      tap.object === s.object?.id &&
      s.object.type === 'text'
    )
      s.editText()
    else s.selectObject(tap.object)
  }
  cancel() {
    this.tap = null
    const a = this.action
    if (!a) return
    cancelAnimationFrame(this.frame)
    this.frame = this.pending = null
    this.action = null
    this.s.dragging = false
    // The second finger may land on the same element. A redraw here
    // detaches the original touch target and WebView stops forwarding pinch
    // updates to the viewport. Restore these nodes in place on cancellation.
    for (const [i, o] of a.items.entries()) {
      Object.assign(o, a.selected[i])
      position(a.nodes[i], o, (o.page || 0) * this.s.objectOffset)
    }
    this.drawHandles(true)
  }
}
