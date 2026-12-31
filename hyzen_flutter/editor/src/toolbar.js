import { decorateTool } from './notebook-icons.js'
import { button, el, $$, notice } from './ui.js'
import { Studio } from './studio.js'
import { TextTools } from './format.js'
import { ObjectTools } from './objects.js'
import { LayoutTools } from './layout.js'

const sections = {
  templates: ['Templates','design'], elements: ['Elements','elements'], lettering: ['Text','textBox'], photos: ['Photos','images'],
  format: ['Format', 'format'],
  paragraph: ['Paragraph', 'align'],
  edit: ['Text', 'text'],
  insert: ['Insert', 'insert'],
  table: ['Table', 'table'],
  picture: ['Picture', 'images'],
  slides: ['Slides', 'layout'],
  page: ['Layout', 'file'],
  design: ['Design', 'design'],
  object: ['Element', 'shape'],
  arrange: ['Arrange', 'layers'],
  move: ['Move', 'move'],
}
const objectTabs = {
  shape: ['Shape', 'shape'],
  image: ['Image', 'images'],
  text: ['Text box', 'text'],
  chart: ['Chart', 'chart'],
  table: ['Table', 'table'],
}
export class Toolbar {
  open = ''
  constructor(s, parent) {
    this.s = s
    this.text = new TextTools(this)
    this.studio = new Studio(this)
    this.layout = new LayoutTools(this)
    this.objects = new ObjectTools(this)
    this.root = el('section', 'footer', parent)
    this.root.addEventListener('mousedown', (e) => {
      if (e.target.closest('button')) e.preventDefault()
    })
    this.panel = el('section', 'context', this.root)
    this.panel.hidden = true
    this.controls = el('div', 'context-tools', this.panel)
    this.controls.setAttribute('role', 'toolbar')
    this.panel.append(button('Close tools', () => this.show(''), 'close', 'hide-tools'))
    this.finish = button('Finish selection', () => { this.s.setMove(false); this.s.select([]); this.show('') }, 'check','finish')
    this.panel.append(this.finish)
    this.dock = el('nav', 'editor-dock', this.root)
    this.dock.setAttribute('aria-label', 'Editing categories')
    this.tabs = el('div', 'categories', this.dock)
    this.moveButton = button(
      'Move',
      () => this.show(this.open === 'move' ? '' : 'move'),
      'move',
      'category move-tab',
      true,
    )
    this.moveButton.lastElementChild.classList.add('category-label')
    this.watch = []
  }
  categories() {
    const s = this.s
    if (s.selected.length) {
      return [
        ...(s.textEditor ? ['format', 'paragraph', 'edit'] : []),
        'object',
        'arrange',
        'insert',
        ...(s.word ? ['page'] : ['slides']),
      ]
    }
    if (s.word) {
      return [
        ...(s.wordEditor?.state.selection.node?.type.name === 'flowImage' ? ['picture'] : []),
        ...(s.wordEditor?.isActive('table') ? ['table'] : []),
        'format',
        'insert',
        'paragraph',
        'edit',
        'page',
      ]
    }
    return ['templates', 'elements', 'lettering', 'photos', 'slides', 'insert', 'design', 'arrange']
  }
  selectionChanged() {
    if (this.s.move) this.open = 'move'
    else if (this.s.selected.length)
      this.open = this.s.multi || this.open === 'arrange' ? 'arrange' : 'object'
    else if (['object', 'arrange', 'picture'].includes(this.open)) this.open = ''
    this.refresh()
  }
  show(key) {
    if (['templates','elements','lettering','photos'].includes(key)) {
      if (this.s.move) this.s.setMove(false)
      return this.studio[key]()
    }
    const s = this.s
    if (key === 'move') s.setMove(true)
    else if (s.move) s.setMove(false)
    this.open = key
    if (key !== 'arrange') s.multi = false
    this.refresh()
    if (key) {
      this.controls.scrollLeft = 0
      if (!s.reduce)
        this.panel.animate(
          [
            { opacity: 0.3, transform: 'translateY(7px)' },
            { opacity: 1, transform: 'none' },
          ],
          { duration: 170, easing: 'cubic-bezier(.17,.83,.24,1)' },
        )
    }
  }
  refresh() {
    const s = this.s
    const keys = this.categories()
    if (this.open && this.open !== 'move' && !keys.includes(this.open))
      this.open = s.selected.length ? 'object' : ''
    const current = s.selected.length === 1 ? objectTabs[s.object?.type] : null
    const signature = keys.join(',') + current?.[0]
    if (this.signature !== signature) {
      this.signature = signature
      this.tabs.replaceChildren()
      for (const key of keys) {
        const [name, mark] = key === 'object' && current ? current : sections[key]
        const b = button(name, () => this.show(this.open === key ? '' : key), mark, 'category', true)
        b.dataset.key = key
        decorateTool(b, mark)
        b.lastElementChild.classList.add('category-label')
        this.tabs.append(b)
      }
      this.tabs.append(this.moveButton)
      this.tabs.scrollLeft = 0
    }
    const key = this.open
    for (const b of $$('.category', this.tabs)) {
      const active = b.dataset.key === key
      b.setAttribute('aria-expanded', String(active))
      b.classList.toggle('active', active)
      b.classList.toggle('suggested', !key && b === this.tabs.firstChild)
    }
    this.moveButton.classList.toggle('active', key === 'move')
    this.moveButton.setAttribute('aria-pressed', String(key === 'move'))
    this.finish.hidden = !s.selected.length
    this.panel.classList.toggle('selected-tools',!!s.selected.length)
    this.panel.hidden = !key
    // The same rail changes contents on selection. Keep one scroll owner,
    // including Move, so short screens have the full canvas height.
    const single = !!key && (!!s.selected.length || !s.word)
    this.dock.classList.toggle('contextual',single)
    if(single){
      if(this.panel.parentElement!==this.dock)this.dock.prepend(this.panel)
    }else{
      if(this.panel.parentElement!==this.root)this.root.prepend(this.panel)
      if(this.tabs.parentElement!==this.dock)this.dock.append(this.tabs)
    }
    this.watch = []
    const prev = key === this.last ? this.controls.scrollLeft : 0
    this.last = key
    this.controls.replaceChildren()
    if (!key) return
    const category = !single && this.tabs.querySelector('.active')
    if (category) {
      const bringIntoView = () => {
        if (!category.isConnected || !category.classList.contains('active')) return
        const rect = category.getBoundingClientRect(),
          parent = this.tabs.getBoundingClientRect()
        const offset =
          rect.left < parent.left ? rect.left - parent.left : Math.max(0, rect.right - parent.right)
        if (offset) this.tabs.scrollBy({ left: offset, behavior: s.reduce ? 'auto' : 'smooth' })
      }
      requestAnimationFrame(bringIntoView)
      clearTimeout(this.scrollTimer)
      this.scrollTimer = setTimeout(bringIntoView, 220)
    }
    this.controls.setAttribute('aria-label', sections[key][0])
    const add = (label, action, mark = '', opts = {}) => {
      const b = button(
        label,
        async () => {
          await action()
          this.sync()
        },
        mark,
        'tool' + (opts.danger ? ' danger' : ''),
        !opts.letter,
      )
      if (key === 'insert') decorateTool(b, mark)
      b.disabled = !!opts.disabled
      if (opts.mirror) b.classList.add('mirror')
      if (opts.letter) {
        const span = el('span', 'letter', b)
        span.dataset.label = label
        this.watch.push(
          () => (span.textContent = typeof opts.letter === 'function' ? opts.letter() : opts.letter),
        )
      }
      if (opts.active) this.watch.push(() => b.setAttribute('aria-pressed', String(!!opts.active())))
      this.controls.append(b)
      return b
    }
    switch (key) {
      case 'format':
        this.text.format(add)
        break
      case 'paragraph':
        this.text.paragraphPanel(add)
        break
      case 'edit':
        this.text.edit(add)
        break
      case 'table':
        this.text.table(add)
        break
      case 'picture':
        add('Picture options', () => this.objects.flow(), 'images')
        break
      case 'object':
        this.objects.object(add)
        if (!s.word && s.selected.length === 1) add('Animate', () => this.layout.animate(), 'time')
        break
      case 'insert':
        this.objects.insert(add)
        break
      case 'move':
        this.objects.move(add)
        break
      case 'arrange':
        this.objects.arrange(add)
        break
      case 'page':
        this.layout.page(add)
        break
      case 'slides':
        this.layout.slides(add)
        break
      case 'design':
        this.layout.design(add)
        break
    }
    if(single){
      this.controls.append(this.tabs)
      this.tabs.scrollLeft = 0
    }
    this.controls.scrollLeft = prev
    this.sync()
  }
  sync() {
    for (const fn of this.watch) fn()
  }
  find() {
    this.text.find().catch((e) => notice(e.message, true))
  }
}
