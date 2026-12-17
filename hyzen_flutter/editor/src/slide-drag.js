import { $$ } from './ui.js'

// WebView decides native pan eligibility at pointerdown. Keeping the gesture
// here lets a light swipe scroll and a deliberate hold reorder the same strip.
export function dragSlide(s, event, tab, from) {
  if (!event.isPrimary || event.button !== 0 || !tab.isConnected) return
  const strip = s.strip,
    id = event.pointerId,
    start = event.clientX,
    scroll = strip.scrollLeft
  const rect = strip.getBoundingClientRect()
  let active = false,
    scrolling = false,
    to = from,
    x = start,
    frame,
    previous = 0
  const nodes = $$('.slide-thumb', strip)
  const centers = nodes.map((node) => {
    const box = node.getBoundingClientRect()
    return box.left + box.width / 2
  })
  tab.setPointerCapture(id)
  const timer = setTimeout(() => {
    if (!tab.hasPointerCapture(id) || !tab.isConnected || scrolling) return
    active = true
    tab.classList.add('lifted')
    tab.setAttribute('aria-grabbed', 'true')
  }, 300)

  function update(time) {
    frame = null
    if (!active || !tab.isConnected) return
    const edge = 36
    const speed =
      x > rect.right - edge
        ? Math.min(1, (x - rect.right + edge) / edge)
        : x < rect.left + edge
          ? -Math.min(1, (rect.left + edge - x) / edge)
          : 0
    const before = strip.scrollLeft
    if (speed) strip.scrollLeft += speed * Math.min(34, time - previous) * 0.46
    previous = time
    const dx = x - start + strip.scrollLeft - scroll
    tab.style.transform = 'translateX(' + dx + 'px) scale(' + (s.reduce ? 1 : 1.045) + ')'
    const center = centers[from] + dx
    let closest = Infinity,
      index = from
    for (let i = 0; i < centers.length; i++) {
      const diff = Math.abs(center - centers[i])
      if (diff < closest) {
        closest = diff
        index = i
      }
    }
    if (index !== to) {
      nodes[to].classList.remove('target')
      if (index !== from) nodes[index].classList.add('target')
      to = index
    }
    if (speed && strip.scrollLeft !== before) frame = requestAnimationFrame(update)
  }
  tab.onpointermove = (e) => {
    if (e.pointerId !== id) return
    x = e.clientX
    if (!active) {
      if (Math.abs(x - start) > 7) {
        clearTimeout(timer)
        scrolling = true
      }
      if (scrolling) strip.scrollLeft = scroll + start - x
      return
    }
    if (!frame) frame = requestAnimationFrame(update)
  }
  tab.onpointerup =
    tab.onpointercancel =
    tab.onlostpointercapture =
      (e) => {
        if (e.pointerId !== id) return
        clearTimeout(timer)
        tab.onpointermove = tab.onpointerup = tab.onpointercancel = tab.onlostpointercapture = null
        if (frame) {
          cancelAnimationFrame(frame)
          if (e.type === 'pointerup') {
            x = e.clientX
            update(performance.now())
            cancelAnimationFrame(frame)
          }
        }
        if (scrolling || active) s.blockTapUntil = performance.now() + 280
        tab.classList.remove('lifted')
        tab.removeAttribute('aria-grabbed')
        tab.style.transform = ''
        nodes[to].classList.remove('target')
        if (active && e.type === 'pointerup' && from !== to) {
          active = false
          const positions = nodes.map((n) => n.getBoundingClientRect().left)
          s.moveSlide(from, to)
          if (!s.reduce) {
            // Animate only visible items from their previous positions. No change
            // to actual slide geometry or to the order recorded in history.
            $$('.slide-thumb', s.strip).forEach((node, i) => {
              if (i < Math.min(from, to) || i > Math.max(from, to)) return
              const previous = i === to ? from : i + (to > from ? 1 : -1)
              const difference = positions[previous] - node.getBoundingClientRect().left
              if (i === to) {
                node.animate([{ transform: 'scale(.96)' }, { transform: 'none' }], {
                  duration: 175,
                  easing: 'ease-out',
                })
              } else if (Math.abs(difference) < 260) {
                node.animate(
                  [{ transform: 'translateX(' + difference + 'px)' }, { transform: 'none' }],
                  { duration: 210, easing: 'cubic-bezier(.18,.85,.26,1)' },
                )
              }
            })
          }
        }
        active = false
      }
}
