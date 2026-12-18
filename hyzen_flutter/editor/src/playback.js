import {motion,effectNames} from './effects.js'
import { el, button } from './ui.js'
import { slideSurface } from './render.js'

// Native dialog focus containment keeps editor controls out of the tab order
// and accessibility tree until the presentation closes.
export function slideshow(session) {
  const frame = el('dialog', 'playback', document.body)
  frame.setAttribute('aria-label', 'Slideshow')
  const stage = el('div', 'play-stage', frame)
  // Only translate slide content. The tap target must stay fixed when
  // someone advances again before the entrance transition has settled.
  const content = el('div', 'play-content', stage)
  const controls = el('div', 'play-controls', frame)
  const counter = el('span')
  counter.setAttribute('aria-live', 'polite')
  const close = () => session.endPlayback()
  let index = session.slideIndex,
    showing = 0,
    leaving = false,
    drag = null
  const slides = session.model.slides
  const observer = new ResizeObserver(fit)
  function fit() {
    const [w, h] = session.size
    const el = content.firstElementChild
    if (!el) return
    el.style.transform =
      'translate(-50%,-50%) scale(' + Math.min(stage.clientWidth / w, stage.clientHeight / h) + ')'
  }
  let pending=[]
  function runBatch(scene,items,exit=false){
    const order=[...new Set(items.map(t=>t.o.order||0))].sort((a,b)=>a-b)
    const effects=[]
    let offset=exit?0:200
    for(const key of order){
      let span=0
      for(const {n,o} of items.filter(t=>(t.o.order||0)===key)){
        const node=scene.children[n]
        node.style.visibility=''
        if(session.reduce)continue
        const a=motion(node,o,exit,offset)
        if(!a)continue
        span=Math.max(span,a.effect.getTiming().duration+a.effect.getTiming().delay-offset)
        effects.push(a)
      }
      offset+=span
    }
    return effects
  }
  function show(i) {
    if (i < 0 || i >= slides.length) {
      close()
      return
    }
    const previous = index
    showing++
    leaving = false
    index = i
    const slide = slides[i]
    for (const animation of stage.getAnimations({ subtree: true })) animation.cancel()
    const scene = slideSurface(slide, session.model)
    content.replaceChildren(scene)
    fit()
    if (!session.reduce) {
      const timing = { duration: 380, easing: 'ease-out' }
      if (slide.transition === 'fade') scene.animate([{ opacity: 0 }, { opacity: 1 }], timing)
      if (slide.transition === 'push')
        content.animate(
          [
            { transform: 'translateX(' + (previous > i ? -60 : 60) + '%)' },
            { transform: 'translateX(0)' },
          ],
          timing,
        )
    }
    const items=slide.objects.map((o,n)=>({o,n})).filter(({o})=>!o.hidden&&effectNames.includes(o.entrance)&&o.entrance!=='none')
    pending=items.filter(t=>t.o.trigger==='tap').sort((a,b)=>(a.o.order||0)-(b.o.order||0))
    for(const {n} of pending)scene.children[n].style.visibility='hidden'
    runBatch(scene,items.filter(t=>t.o.trigger!=='tap'))
    counter.textContent = i + 1 + ' / ' + slides.length
    prev.disabled = i === 0
  }
  async function advance() {
    if (leaving) return
    if(pending.length){
      const key=pending[0].o.order||0
      runBatch(content.firstElementChild,pending.filter(t=>(t.o.order||0)===key))
      pending=pending.filter(t=>(t.o.order||0)!==key)
      return
    }
    leaving = true
    const token = showing
    if (!session.reduce) {
      const scene = content.firstElementChild
      for(const a of scene.getAnimations({subtree:true}))a.cancel()
      const effects=runBatch(scene,slides[index].objects.map((o,n)=>({o,n})).filter(t=>!t.o.hidden&&t.o.exit&&t.o.exit!=='none'),true).map(a=>a.finished)
      // Previous, Close and a new presentation can interrupt this wait.
      // An old completion must never advance a newly rendered slide.
      if (effects.length) await Promise.allSettled(effects)
    }
    if (showing === token && frame.open) show(index + 1)
  }
  const previous = () => {
    if (index > 0) show(index - 1)
  }
  const prev = button('Previous', previous, 'prev')
  controls.append(
    prev,
    counter,
    button('Next', advance, 'next'),
    button('Close slideshow', close, 'close'),
  )
  function chrome(show) {
    controls.classList.toggle('concealed', !show)
    if (!show) stage.focus({ preventScroll: true })
  }
  stage.tabIndex = -1
  stage.setAttribute('aria-label', 'Tap the centre to toggle controls. Swipe to change slides.')
  stage.onpointerdown = (e) => {
    if (!e.isPrimary || e.button !== 0) return
    drag = { x: e.clientX, y: e.clientY, id: e.pointerId }
    stage.setPointerCapture(e.pointerId)
  }
  stage.onpointercancel = (e) => {
    if (e.pointerId === drag?.id) drag = null
  }
  stage.onpointerup = (e) => {
    if (e.pointerId !== drag?.id) return
    const dx = e.clientX - drag.x,
      dy = e.clientY - drag.y
    drag = null
    if (Math.abs(dx) > 42 && Math.abs(dx) > Math.abs(dy) * 1.25) {
      if (dx < 0) advance()
      else previous()
    } else if (Math.hypot(dx, dy) <= 10) {
      // Android can suppress a compatibility click when a swipe replaces
      // its original target. Use the primary pointer for both taps and swipes.
      tap(e.clientX)
    }
  }
  function tap(x) {
    const fraction = x / stage.clientWidth
    if (fraction < 0.28) previous()
    else if (fraction > 0.72) advance()
    else chrome(controls.classList.contains('concealed'))
  }
  // Assistive activation does not have a corresponding pointer gesture.
  stage.onclick = (e) => {
    if (e.detail === 0) chrome(true)
  }
  controls.onfocusin = () => chrome(true)
  frame.onkeydown = (e) => {
    if (e.key === 'Tab') {
      chrome(true)
      return
    }
    if (
      e.key === 'ArrowRight' ||
      e.key === 'PageDown' ||
      (e.key === ' ' && !e.target.closest('button'))
    ) {
      e.preventDefault()
      advance()
    } else if (e.key === 'ArrowLeft' || e.key === 'PageUp') {
      e.preventDefault()
      previous()
    }
  }
  frame.oncancel = (e) => {
    e.preventDefault()
    close()
  }
  frame.showModal()
  stage.focus({ preventScroll: true })
  show(index)
  observer.observe(stage)
  return () => {
    showing++
    observer.disconnect()
    for (const animation of stage.getAnimations({ subtree: true })) animation.cancel()
    frame.close()
    frame.remove()
  }
}
