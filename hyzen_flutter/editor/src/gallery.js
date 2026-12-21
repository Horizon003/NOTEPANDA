import { openCode } from './code-import.js'
import { ask, button, el, $, notice } from './ui.js'
import { wordTemplate, deckTemplate, wordTitles, slideTitles } from './templates.js'
import { scaledPreview } from './render.js'
import { native } from './bridge.js'

export class Gallery {
  constructor(kind, start) {
    this.word = kind === 'word'
    this.names = this.word ? wordTitles : slideTitles
    this.make = this.word ? wordTemplate : deckTemplate
    this.start = start
    this.cleanup = []
    this.list()
  }
  reset() {
    this.cleanup.splice(0).forEach((stop) => stop())
    $('#app').replaceChildren()
  }
  header(title, action) {
    const head = el('header', 'top gallery-head', $('#app'))
    head.append(button('Back', action, 'back'))
    el('h1', '', head, title)
    return head
  }
  list() {
    this.reset()
    this.previewing = false
    this.header(this.word ? 'Word Document' : 'PowerPoint Presentation', () => this.back())
    const body = el('section', 'gallery', $('#app'))
    const blank = button(this.names[0], () => this.create(0), 'insert', 'blank-button', true)
    body.append(blank)
    if(!this.word) body.append(button('Create with Code',()=>openCode(this),'text','choice',true))
    el('h2', '', body, 'Templates')
    const grid = el('div', 'gallery-grid ' + (this.word ? 'documents' : 'presentations'), body)
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (!entry.isIntersecting) continue
          const host = entry.target
          observer.unobserve(host)
          const i = Number(host.dataset.template)
          this.cleanup.push(scaledPreview(host, this.make(i, true)))
        }
      },
      { root: body, rootMargin: '360px' },
    )
    this.cleanup.push(() => observer.disconnect())
    for (const [i, title] of this.names.entries()) {
      if (!i) continue
      const b = button(
        title,
        () => {
          this.listTop = body.scrollTop
          this.preview(i)
        },
        '',
        'tile',
      )
      const host = el('div', 'thumbnail')
      host.dataset.template = i
      host.style.aspectRatio = this.word ? '794 / 1123' : '16 / 9'
      b.prepend(host)
      grid.append(b)
      observer.observe(host)
    }
    body.scrollTop = this.listTop || 0
  }
  preview(index) {
    this.reset()
    this.previewing = true
    this.header(this.names[index], () => this.list())
    const model = this.make(index)
    const area = el('section', 'preview-screen', $('#app'))
    const hero = el('div', 'hero-preview thumbnail', area)
    const foot = el('footer', 'preview-actions', $('#app'))
    let slideIndex = 0,
      stop
    const count = this.word ? 1 : model.slides.length
    const show = (i) => {
      stop?.()
      slideIndex = i
      stop = scaledPreview(hero, model, i)
      if (count > 1) {
        previous.disabled = i === 0
        next.disabled = i === count - 1
        label.textContent = i + 1 + ' / ' + count + ' · ' + model.slides[i].layout
      }
    }
    const previous = button('Previous slide', () => show(slideIndex - 1), 'prev')
    const next = button('Next slide', () => show(slideIndex + 1), 'next')
    const label = el('span')
    if (count > 1) {
      const nav = el('div', 'preview-nav', foot)
      nav.append(previous, label, next)
    }
    show(0)
    this.cleanup.push(() => stop())
    foot.append(button('Use template', () => this.create(index, model), '', 'primary'))
  }
  async create(index, model) {
    const title = await ask(
      this.word ? 'New document' : 'New presentation',
      index ? this.names[index] : this.word ? 'Untitled document' : 'Untitled presentation',
      'File name',
      { ok: 'Create' },
    )
    if (!title) return
    this.reset()
    await this.start(model || this.make(index), title)
  }
  back() {
    if (this.importBack) return this.importBack()
    if (this.previewing) this.list()
    else native('exit')
  }
}
