import {defaults,effectNames,motion} from './effects.js'
import { wordMargins, PAGE_SIZES, duplicateSlide, slideSize } from './model.js'
import { themes, illustration, layouts, slideTitles, layoutFor, resizeSlide } from './templates.js'
import { ask, button, el, dialog, field, fields, choose, colorChoice } from './ui.js'
import { scaledPreview } from './render.js'
import { pickImage } from './images.js'
export class LayoutTools {
  constructor(toolbar) {
    this.toolbar = toolbar
    this.s = toolbar.s
  }
  page(add) {
    const t = this.toolbar.text,
      s = this.s
    add('Page setup', () => this.pageSetup(), 'file')
    add('Header & footer', () => this.header(), 'layout')
    add('Page numbers', () => this.updatePage({ numbers: !s.model.page.numbers }), 'notes', {
      active: () => s.model.page.numbers,
    })
    add('Page color', () => this.background(), 'palette')
    if (!s.selected.length) {
      add('Page break', () => t.pageBreak(), 'pageBreak')
      add('New page', () => t.pageBreak(true), 'addPage')
    }
    add('Go to page', () => s.goToPage(), 'next')
    add('Layers', () => this.toolbar.objects.layerPicker(), 'layers')
  }
  updatePage(values) {
    const s = this.s
    s.edit(() => {
      const old = s.size
      Object.assign(s.model.page, values)
      const [w, h] = s.size
      if (old[0] !== w || old[1] !== h) {
        const scale = Math.min(w / old[0], h / old[1], 1)
        for (const o of s.objects) {
          o.x = (o.x * w) / old[0]
          o.y = (o.y * h) / old[1]
          o.w *= scale
          o.h *= scale
          if (o.fontSize) o.fontSize *= scale
          o.x = Math.min(o.x, w - o.w)
          o.y = Math.min(o.y, h - o.h)
        }
      }
    }, 'all')
    s.fitView()
  }
  async pageSetup() {
    const p = this.s.model.page
    const original = wordMargins(p)
    const units = 25.4 / 96
    const sizes = {}
    const inputs = {}
    for (const [side, px] of Object.entries(original)) {
      sizes[side] = Math.round(px * units * 10) / 10
      inputs[side] = [
        side[0].toUpperCase() + side.slice(1) + ' margin (mm)',
        sizes[side],
        'number',
        { min: 0, max: 50.8, step: 0.1, required: true },
      ]
    }
    const values = await fields('Page setup', {
      size: ['Paper size', p.size, Object.keys(PAGE_SIZES)],
      direction: [
        'Orientation',
        p.landscape ? 'landscape' : 'portrait',
        [
          ['portrait', 'Portrait'],
          ['landscape', 'Landscape'],
        ],
      ],
      ...inputs,
    })
    if (!values) return
    const margins = {}
    for (const side of Object.keys(original)) {
      const mm = Number(values[side])
      // A page orientation change should never round imported measurements.
      margins[side] = mm === sizes[side] ? original[side] : mm / units
    }
    this.updatePage({
      size: values.size,
      landscape: values.direction === 'landscape',
      margin: margins.left,
      margins,
    })
  }
  async header() {
    const p = this.s.model.page
    const values = await fields('Header and footer', {
      header: ['Header', p.header, 'text', { maxLength: 110 }],
      footer: ['Footer', p.footer, 'text', { maxLength: 110 }],
      count: [
        'Page numbers',
        p.numbers ? 'yes' : 'no',
        [
          ['yes', 'Show'],
          ['no', 'Hide'],
        ],
      ],
    })
    if (values)
      this.updatePage({ header: values.header, footer: values.footer, numbers: values.count === 'yes' })
  }
  slides(add) {
    const s = this.s
    add('Add slide', () => this.layout(false), 'addPage')
    if (s.compact.matches)
      add(
        'Thumbnails',
        () => {
          s.strip.classList.toggle('expanded')
          if (s.strip.classList.contains('expanded')) {
            s.toolbar.show('')
            s.strip
              .querySelector('[aria-current=true]')
              ?.scrollIntoView({ block: 'nearest', inline: 'nearest' })
          }
        },
        'layout',
        { active: () => s.strip.classList.contains('expanded') },
      )
    add(
      'Duplicate',
      () =>
        s.slideChange(
          () => s.model.slides.splice(s.slideIndex + 1, 0, duplicateSlide(s.slide)),
          s.slideIndex + 1,
        ),
      'duplicate',
    )
    add('Layout', () => this.layout(true), 'layout')
    add('Reorder', () => this.reorder(), 'move', { disabled: s.pageTotal < 2 })
    add('Notes', () => this.notes(), 'notes')
    add('Animation order', () => this.timeline(), 'time')
    add('Transition', () => this.transition(), 'time')
    add('Delete slide', () => this.deleteSlide(), 'delete', { danger: true, disabled: s.pageTotal < 2 })
  }
  design(add) {
    const s = this.s
    add('Theme', () => this.theme(), 'design')
    add('Background', () => this.background(), 'palette')
    add('Background image', () => this.backgroundImage(), 'images')
    if (s.slide.image) add('Clear image', () => s.edit(() => delete s.slide.image), 'close')
    add('Aspect ratio', () => this.ratio(), 'resize')
    add('Transition', () => this.transition(), 'time')
    add('Slideshow', () => s.play(), 'play')
  }
  async layout(replace) {
    const s = this.s,
      theme = s.model.theme
    const cover = s.model.assets.cover || illustration(themes[theme].slice(1, 4), theme)
    const cleanup = []
    const value = await dialog(
      replace ? 'Change layout' : 'New slide',
      (body, done) => {
        const grid = el('div', 'gallery-grid', body)
        for (const i of [10, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]) {
          const b = button(layouts[i], () => done(i), '', 'tile')
          const host = el('div', 'thumbnail')
          b.prepend(host)
          grid.append(b)
          cleanup.push(
            scaledPreview(host, {
              ...s.model,
              assets: { cover },
              slides: [layoutFor(theme, i, 'cover', s.model.ratio)],
            }),
          )
        }
      },
      { wide: true },
    )
    cleanup.forEach((stop) => stop())
    if (value === null) return
    if (!replace) {
      s.addSlide(value)
      return
    }
    if (
      s.objects.length &&
      !(await choose('Replace this slide’s contents?', [
        [false, 'Keep original'],
        [true, 'Replace layout', 'layout'],
      ]))
    )
      return
    s.slideChange(() => {
      if (value !== 10) s.model.assets.cover = cover
      const { notes, transition, id } = s.slide
      s.model.slides[s.slideIndex] = {
        ...layoutFor(theme, value, 'cover', s.model.ratio),
        notes,
        transition,
        id,
      }
    }, s.slideIndex)
  }
  async reorder() {
    const s = this.s
    const index = await ask('Move slide', s.slideIndex + 1, 'New position', {
      type: 'number',
      min: 1,
      max: s.pageTotal,
    })
    if (index) s.moveSlide(s.slideIndex, Number(index) - 1)
  }
  async deleteSlide() {
    const s = this.s
    if (s.pageTotal < 2) return
    if (
      await choose('Delete slide ' + (s.slideIndex + 1) + '?', [
        [true, 'Delete slide', 'delete'],
        [false, 'Cancel'],
      ])
    ) {
      s.slideChange(() => s.model.slides.splice(s.slideIndex, 1), s.slideIndex)
    }
  }
  async notes() {
    const s = this.s
    const value = await ask('Speaker notes', s.slide.notes, 'Notes for this slide', {
      multi: true,
      empty: true,
      maxLength: 20000,
    })
    if (value !== null) s.edit(() => (s.slide.notes = value), 'meta')
  }
  async transition() {
    const s = this.s
    const value = await choose('Slide transition', [
      ['none', 'None'],
      ['fade', 'Fade'],
      ['push', 'Push'],
    ])
    if (value) s.edit(() => (s.slide.transition = value), 'meta')
  }
  async timeline() {
    const s = this.s
    const effects = s.objects.filter(o => !o.hidden &&
      [o.entrance, o.exit].some(name => name && name !== 'none'))
    const sorted = effects.slice().sort((a, b) => (a.order || 0) - (b.order || 0))
    const changes = await dialog('Animation order', (body, done) => {
      if (!sorted.length) {
        el('p', '', body, 'Select an element and choose Animate to add an effect.')
        return
      }
      el('p', '', body, 'Use the same order number to play effects together.')
      const form = el('form', 'form', body)
      const controls = sorted.map(o => {
        const title = o.alt || s.nodeFor(o.id)?.textContent.trim().slice(0, 42) ||
          o.type + ' ' + (s.objects.indexOf(o) + 1)
        const [label, input] = field(title, o.order || 0, 'number', {
          required: true, min: 0, max: 99, disabled: !!o.locked,
        })
        form.append(label)
        const start = o.trigger === 'tap' ? 'On tap' : 'Automatic'
        const names = [o.entrance, o.exit].filter(name => name && name !== 'none')
        el('small', '', label, [names.join(' → '), start, (o.duration || 380) + ' ms'].join(' · '))
        return input
      })
      el('button', 'primary', form, 'Apply').type = 'submit'
      form.onsubmit = event => {
        event.preventDefault()
        done(controls.map(input => input.valueAsNumber))
      }
    })
    if (changes && sorted.some((o, i) => !o.locked && changes[i] !== (o.order || 0))) {
      s.edit(() => sorted.forEach((o, i) => {
        if (!o.locked) o.order = changes[i]
      }), 'meta')
    }
  }
  async animate() {
    const s = this.s,
      o = s.object
    const values=await dialog('Slideshow effects',(body,done)=>{
      const form=el('form','form',body)
      const tiles=el('div','effect-tiles',form)
      const names=effectNames.map(name=>[name,name[0].toUpperCase()+name.slice(1)])
      const spec={
        entrance:['Entrance',o.entrance||'none',names],
        direction:['Direction',o.direction||'up',['up','down','left','right']],
        duration:['Duration (ms)',o.duration||380,'number',{required:true,min:80,max:5000}],
        delay:['Delay (ms)',o.delay||0,'number',{required:true,min:0,max:5000}],
        easing:['Easing',o.easing||'ease-out',['ease-out','ease-in','ease-in-out','linear']],
        trigger:['Start',o.trigger||'auto',[['auto','Automatically'],['tap','On tap']]],
        order:['Order (same number plays together)',o.order||0,'number',{required:true,min:0,max:99}],
        exit:['Exit',o.exit||'none',names],
      }
      const inputs={}
      for(const [key,args] of Object.entries(spec)){
        const [label,input]=field(...args)
        input.setAttribute("aria-label",args[0])
        form.append(label)
        inputs[key]=input
      }
      const read=()=>Object.fromEntries(Object.entries(inputs).map(([k,v])=>[k,v.type==='number'?v.valueAsNumber:v.value]))
      function mark(){
        for(const b of tiles.children)b.setAttribute('aria-pressed',String(b.dataset.effect===inputs.entrance.value))
      }
      for(const [name,title] of names){
        const tile=button(title,()=>{
          inputs.entrance.value=name
          mark()
          if(!s.reduce)motion(tile.firstElementChild,{...read(),delay:0})
        })
        tile.dataset.effect=name
        tiles.append(tile)
      }
      mark()
      inputs.entrance.onchange=mark
      form.append(button('Reset',()=>{
        for(const [k,v] of Object.entries({...defaults,entrance:'none',exit:'none'}))inputs[k].value=v
        mark()
      },'','choice'))
      el('button','primary',form,'Apply and preview').type='submit'
      form.onsubmit=e=>{e.preventDefault();done(read())}
    })
    if (values) {
      s.edit(() => Object.assign(o, values))
      s.play()
    }
  }
  async background() {
    const s = this.s
    const color = await colorChoice(
      s.word ? 'Page background' : 'Slide background',
      s.word ? s.model.page.background : s.slide.bg,false,s,
    )
    if (!color) return
    if (s.word) this.updatePage({ background: color })
    else
      s.edit(() => {
        s.slide.bg = color
        delete s.slide.image
      })
  }
  async backgroundImage() {
    const s = this.s,
      img = await pickImage(s)
    if (img)
      s.edit(() => {
        s.model.assets[img.asset] = img.data
        s.slide.image = img.asset
      })
  }
  async ratio() {
    const s = this.s
    const value = await choose('Slide aspect ratio', [
      ['16:9', 'Widescreen 16∶9'],
      ['4:3', 'Standard 4∶3'],
      ['1:1', 'Square 1∶1'],
    ])
    if (!value || value === s.model.ratio) return
    const old = s.size[1],
      next = slideSize(value)[1]
    s.edit(() => {
      s.model.ratio = value
      for (const slide of s.model.slides) resizeSlide(slide, old, next)
    }, 'all')
    s.fitView()
  }
  async theme() {
    const s = this.s
    const key = await dialog('Presentation theme', (body, done) => {
      for (const [i, theme] of themes.entries()) {
        const b = button(i ? theme[0] : 'Classic', () => done(i), '', 'choice')
        const swatch = el('span', 'theme-sample', b)
        for (const color of theme.slice(1, 4)) el('i', '', swatch).style.background = color
        b.setAttribute('aria-pressed', String(i === s.model.theme))
        body.append(b)
      }
    })
    if (key === null || key === s.model.theme) return
    s.edit(() => {
      const from = themes[s.model.theme],
        to = themes[key]
      const swap = (value) => {
        const i = from.indexOf(value)
        return i >= 1 && i <= 4 ? to[i] : value
      }
      for (const slide of s.model.slides) {
        slide.bg = swap(slide.bg)
        for (const o of slide.objects) {
          for (const attr of ['color', 'fill', 'stroke', 'header', 'border', 'family']) {
            if (o[attr]) o[attr] = swap(o[attr])
          }
        }
      }
      if (s.model.assets.cover) s.model.assets.cover = illustration(to.slice(1, 4), key)
      s.model.theme = key
    }, 'all')
  }
}
