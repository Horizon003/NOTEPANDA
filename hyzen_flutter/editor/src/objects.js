import {boxPatch} from './studio.js'
import {drawObject} from './render.js'
import {block,makeGroup,ungroup,arranged} from './hierarchy.js'
import { spanGrid } from './table-spans.js'
import { adjustImage } from './adjustments.js'
import { layers } from './layers.js'
import {
  contentWidth,
  wordMargins,
  boxIsBold,
  boxWeight,
  fontList,
  uid,
  clamp,
  image,
  textBox,
  shape,
  table,
  chart,
} from './model.js'
import { button, el, fields, field, dialog, choose, ask, colorChoice, notice } from './ui.js'
import { pickImage, cropDialog, decodeImage, croppedSource } from './images.js'

const num = (name, value, min, max, step = 1) => [
  name,
  Math.round(value / step) * step,
  'number',
  { min, max, required: true, step },
]
const wordFlow = (s) => s.word && s.activeEditor === s.wordEditor
const labels = { text: 'Text box', shape: 'Shape', table: 'Table', image: 'Image', chart: 'Chart' }
export class ObjectTools {
  constructor(toolbar) {
    this.toolbar = toolbar
    this.s = toolbar.s
  }
  get o() {
    return this.s.object
  }
  change(values) {
    const o = this.o
    if (o) this.s.edit(() => Object.assign(o, values))
  }
  insert(add) {
    const s = this.s,
      [w, h] = s.size
    add(
      'Text box',
      () =>
        s.insert(
          textBox('Text', w * 0.17, h * 0.42, w * 0.64, s.word ? 48 : 85, {
            fontSize: s.word ? 26 : 44,
          }),
        ),
      'text',
    )
    add('Image', () => this.image(), 'images')
    add('Shape', () => this.shape(), 'shape')
    add(
      'Line',
      () =>
        s.insert(shape('line', w * 0.24, h * 0.49, w * 0.52, 20, '#37344c', { strokeWidth: 4 })),
      'line',
    )
    add(
      'Arrow',
      () =>
        s.insert(shape('arrow', w * 0.24, h * 0.49, w * 0.52, 30, '#37344c', { strokeWidth: 6 })),
      'arrow',
    )
    add('Icons', () => this.icons(), 'symbol')
    if (!s.word) {
      add('Table', () => this.slideTable(true), 'table')
      add('Chart', () => this.slideChart(true), 'chart')
    }
    if (wordFlow(s)) {
      const text = this.toolbar.text
      add('Table', () => text.insertTable(), 'table')
      add('Link', () => text.link(), 'link')
      add('Divider', () => text.run((c) => c.setHorizontalRule()), 'minus')
      add('Symbols', () => text.symbol(), 'symbol')
      add('Page break', () => text.pageBreak(), 'pageBreak')
      add('New page', () => text.pageBreak(true), 'addPage')
    }
  }
  async shape() {
    const value = await choose('Insert shape', [
      ['rect', 'Rectangle', 'layout'],
      ['round', 'Rounded rectangle', 'shape'],
      ['ellipse', 'Ellipse', 'opacity'],
      ['diamond', 'Diamond', 'layers'],
    ])
    if (!value) return
    const [w, h] = this.s.size
    this.s.insert(shape(value, w * 0.32, h * 0.35, w * 0.36, h * 0.26, '#b4a4e9'))
  }
  async icons() {
    const value = await choose('Insert editable icon', [
      ['star', 'Star'],
      ['heart', 'Heart'],
      ['diamond', 'Diamond'],
      ['arrow', 'Arrow'],
    ])
    if (!value) return
    const [w, h] = this.s.size,
      size = Math.min(w, h) * 0.19
    this.s.insert(
      shape(value, (w - size) / 2, (h - size) / 2, size, value === 'arrow' ? 30 : size, '#7351ac'),
    )
  }
  async image() {
    const s = this.s
    const img = await pickImage(s)
    if (!img) return
    const [w, h] = s.size
    const ratio = Math.min(1, (w * 0.56) / img.w, (h * 0.54) / img.h)
    const width = img.w * ratio,
      height = img.h * ratio
    // Keep payloads immutable. History frames share their data strings.
    s.model.assets[img.asset] = img.data
    s.insert(image(img.asset, (w - width) / 2, (h - height) / 2, width, height))
    s.nodeFor(s.object.id)?.scrollIntoView({ block: 'center', inline: 'center' })
  }
  async replace() {
    const s = this.s,
      o = this.o
    const img = await pickImage(s)
    if (!img) return
    s.edit(() => {
      s.model.assets[img.asset] = img.data
      o.asset = img.asset
      delete o.originalAsset
      delete o.adjustments
      o.crop = [0, 0, 1, 1]
      if (o.lock) o.h = Math.min(s.size[1], (o.w * img.h) / img.w)
    })
  }
  async wrap() {
    const s = this.s,
      o = this.o
    const value = await choose('Text wrapping', [
      ['inline', 'In line with text'],
      ['left', 'Left, wrap text on the right'],
      ['right', 'Right, wrap text on the left'],
    ])
    if (!value) return
    const ed = s.wordEditor
    const start = s.frame()
    const asset = uid()
    const src = await croppedSource(s.model.assets[o.asset], o.crop, o.opacity)
    s.model.assets[asset] = src
    const width = Math.min(contentWidth(s.model.page), o.w)
    const json = {
      type: 'flowImage',
      attrs: {
        asset,
        width: Math.round(width),
        height: Math.round((o.h * width) / o.w),
        wrap: value,
      },
    }
    const index = s.objects.indexOf(o)
    s.objects.splice(index, 1)
    s.select([])
    s.skipHistory = true
    try {
      if (!ed.commands.insertContent(json))
        throw Error('Place the text cursor in a paragraph first.')
      s.drawObjects()
      s.record(start)
      notice('Tap the image to change wrapping or make it float.')
    } catch (e) {
      s.objects.splice(index, 0, o)
      s.drawObjects()
      throw e
    } finally {
      s.skipHistory = false
    }
  }
  async flow() {
    const s = this.s,
      ed = s.wordEditor
    const current = ed.state.selection.node
    if (current?.type.name !== 'flowImage') {
      notice('Tap an image inside the document first.')
      return
    }
    const a = current.attrs
    const wrap = await choose('Picture in text', [
      ['float', 'Make floating', 'move'],
      ['inline', 'In line with text', 'text'],
      ['left', 'Wrap left', 'left'],
      ['right', 'Wrap right', 'right'],
      ['resize', 'Resize', 'resize'],
      ['delete', 'Delete', 'delete'],
    ])
    if (!wrap) return
    if (wrap === 'float') {
      const frame = s.frame()
      const coords = ed.view.nodeDOM(ed.state.selection.from)?.getBoundingClientRect()
      const origin = s.surfaceArea.getBoundingClientRect()
      const page = s.pageIndex
      const x = coords ? (coords.x - origin.x) / s.zoom : wordMargins(s.model.page).left
      const y = coords
        ? (coords.y - origin.y) / s.zoom - page * s.objectOffset
        : wordMargins(s.model.page).top
      const picture = image(
        a.asset,
        clamp(x, 0, s.size[0] - a.width),
        clamp(y, 0, s.size[1] - a.height),
        a.width,
        a.height,
        { page },
      )
      s.skipHistory = true
      try {
        ed.commands.deleteSelection()
      } finally {
        s.skipHistory = false
      }
      s.objects.push(picture)
      s.drawObjects()
      s.select([picture.id])
      s.record(frame)
    } else if (wrap === 'delete') this.toolbar.text.run((c) => c.deleteSelection())
    else if (wrap === 'resize') {
      const width = Number(
        await ask('Resize image', a.width, 'Width in px', {
          type: 'number',
          min: 16,
          max: contentWidth(s.model.page),
        }),
      )
      if (width)
        this.toolbar.text.run((c) =>
          c.updateAttributes('flowImage', {
            width,
            height: Math.round((width * a.height) / a.width),
          }),
        )
    } else this.toolbar.text.run((c) => c.updateAttributes('flowImage', { wrap }))
  }
  sizeControl(o, font) {
    const s = this.s,
      base = { ...o },
      label = el('label', 'size-control', this.toolbar.controls)
    const title = el('span', '', label),
      slider = el('input', '', label)
    slider.type = 'range'
    slider.setAttribute('aria-label', font ? 'Font size' : 'Element width')
    slider.min = font ? 6 : Math.min(16, o.w)
    slider.max = font
      ? 250
      : Math.max(o.w, Math.min(s.size[0] - o.x, ((s.size[1] - o.y) * o.w) / o.h))
    slider.step = 'any'
    slider.value = font ? o.fontSize : o.w
    const update = () => {
      title.textContent = (font ? 'Font ' : 'Size ') + Math.round(+slider.value) + ' px'
    }
    update()
    let before
    slider.oninput = () => {
      if (s.object !== o) return
      if (!before) {
        s.stopText()
        before = s.frame()
      }
      const value = +slider.value
      if (font) Object.assign(o,boxPatch(o,{fontSize:value}))
      else {
        o.w = value
        o.h = (base.h * value) / base.w
      }
      update()
      s.drawObjects()
    }
    const finish = () => {
      if (before) {
        s.record(before)
        before = null
      }
    }
    slider.onchange = slider.onblur = slider.onpointercancel = finish
  }
  object(add) {
    const s = this.s,
      o = this.o
    if (!o) return
    if(s.selected.length>1){
      this.arrange(add)
      return
    }
    if (s.selected.length === 1) {

      if (o.type === 'text') {
        add(
          'Edit text',
          () => {
            s.setMove(false)
            s.editText()
            this.toolbar.show('format')
          },
          'text',
        )
        this.toolbar.studio.typography(add)
        add('Box style', () => this.boxStyle(), 'format')
      } else if (o.type === 'image') {
        add('Crop', () => this.crop(), 'crop')
        add('Replace', () => this.replace(), 'images')
        add('Adjust', () => adjustImage(s, o), 'palette')
        if (s.word) add('Wrap text', () => this.wrap(), 'wrap')
        add('Alt text', () => this.alt(), 'text')
      } else if (o.type === 'shape') {
        add('Fill', () => this.fill(), 'palette')
        if (!s.word && !['line','arrow'].includes(o.style)) {
          add('Shape', () => this.toolbar.studio.replaceShape(), 'elements')
          add('Corners', () => this.toolbar.studio.corners(), 'corner')
        }
        if (!s.word && ['rect', 'round', 'ellipse'].includes(o.style))
          add('Shape style', () => this.shapeStyle(), 'shape')
        if (!['line', 'arrow'].includes(o.style)) add('Border', () => this.border(), 'shape')
        else add('Thickness', () => this.thickness(), 'line')
      } else if (o.type === 'table') {
        add('Edit table', () => this.slideTable(false), 'table')
        add('Merge cells', () => this.mergeCells(), 'table')
        if (o.merges?.length) add('Unmerge all', () => this.change({ merges: [] }), 'grid')
        add('Table style', () => this.tableStyle(), 'palette')
      } else if (o.type === 'chart') {
        add('Edit chart', () => this.slideChart(false), 'chart')
        add('Bar color', () => this.fill(), 'palette')
      }
      if (!s.word) {
        add('Position', () => this.toolbar.studio.position(), 'positionBox')
        add('Layers', () => this.layerPicker(), 'layers')

      }
      if(o.type!=='text')this.sizeControl(o,false)
      if(s.word)add('Resize', () => this.resize(), 'resize')
      add('Rotate', () => this.rotate(), 'rotate')
      add('Opacity', () => this.opacity(), 'opacity')
      add('Lock ratio', () => this.change({ lock: !o.lock }), 'lock', { active: () => !!o.lock })
    }


    add('Duplicate', () => s.duplicate(), 'duplicate')
    add('Delete', () => s.deleteSelection(), 'delete', { danger: true })
  }
  move(add) {
    const s = this.s
    add('Done', () => this.toolbar.show(''), 'check')
    if (!this.o) {
      add('Choose element', () => this.layerPicker(), 'layers')
      return
    }
    add('Position', () => s.word || s.selected.length > 1 ? this.coords() : this.toolbar.studio.position(), 'positionBox')
    this.increment ??= 1
    add(
      'Step ' + this.increment,
      async () => {
        const step = await choose(
          'Nudge distance',
          [1, 5, 10].map((v) => [v, v + ' px']),
        )
        if (step) {
          this.increment = step
          this.toolbar.show('move')
        }
      },
      'spacing',
    )
    for (const [label, x, y, mark] of [
      ['Left', -1, 0, 'prev'],
      ['Up', 0, -1, 'up'],
      ['Right', 1, 0, 'next'],
      ['Down', 0, 1, 'down'],
    ]) {
      const dx = x * this.increment, dy = y * this.increment
      const button = add(label, () => this.shift(dx, dy), mark)
      button.addEventListener('pointerdown', event => {
        if (!event.isPrimary || event.button !== 0) return
        delete button.dataset.repeated
        const selection = [...s.activeObjects]
        const controller = new AbortController()
        const options = { signal: controller.signal }
        let repeat
        let started = false
        const stop = () => {
          clearTimeout(repeat)
          controller.abort()
        }
        const tick = () => {
          if (!button.isConnected || document.hidden || !button.hasPointerCapture(event.pointerId)) {
            stop()
            return
          }
          button.dataset.repeated = 'true'
          const frame = started ? null : s.frame()
          this.moveObjects(selection, dx, dy)
          s.drawObjects()
          if (frame) {
            s.record(frame)
            started = true
          } else s.changed()
          repeat = setTimeout(tick, 90)
        }
        button.setPointerCapture(event.pointerId)
        repeat = setTimeout(tick, 420)
        button.addEventListener('lostpointercapture', stop, options)
        window.addEventListener('blur', stop, options)
      })
      button.addEventListener('click', event => {
        if (event.detail && button.dataset.repeated) {
          event.stopImmediatePropagation()
          delete button.dataset.repeated
        }
      }, true)
    }
    if (s.word && s.selected.length === 1) add('Resize', () => this.resize(), 'resize')
    add('Align', () => this.align(), 'align')
  }
  arrange(add) {
    const s = this.s
    add('Layers', () => this.layerPicker(), 'layers')
    if(s.copied)add('Paste',()=>s.pasteLayers(),'insert')
    if(!s.word)add('Snapping',async()=>{
      const value=await fields('Snapping',{
        mode:['Snap to',s.snapMode||'smart',[['smart','Edges, centers and spacing'],['grid','Grid'],['free','Off']]],
        step:num('Grid interval (px)',s.gridStep||20,4,160)
      })
      if(value){s.snapMode=value.mode;s.gridStep=value.step}
    },'grid')
    if (!this.o) return
    add(
      'Select more',
      () => {
        s.multi = !s.multi
        this.toolbar.refresh()
      },
      'group',
      { active: () => s.multi },
    )
    if (s.activeObjects.filter(o => o.type === 'shape').length > 1)
      add('Group colors', () => this.groupColors(), 'palette')
    const whole=this.o.group&&s.activeObjects.every(o=>o.group===this.o.group)&&block(s.objects,this.o).length===s.selected.length
    if(whole){
      add('Edit group',()=>this.layerPicker(this.o.group),'layers')
      add('Ungroup',()=>s.edit(()=>ungroup(s.objects,this.o)),'grid')
    }else if(s.selected.length>1){
      add('Group',()=>{
        s.edit(()=>makeGroup(s.objects,s.activeObjects))
        s.multi=false
        s.gestures.drawHandles()
      },'group')
    }
    if(!s.word){
      for(const [key,label,mark] of [['locked','Lock','lock'],['hidden','Hide','eye']]){
        add(label,()=>{
          s.edit(()=>s.activeObjects.forEach(o=>o[key]=true))
          s.select([])
          this.toolbar.show('arrange')
        },mark)
      }
      if(s.selected.length>1)add('Opacity',()=>this.opacity(),'opacity')
    }
    add('Copy',()=>s.copyLayers(),'duplicate')
    for(const [label,op,icon] of [['Forward','up','forward'],['Backward','down','backward'],['To front','front','up'],['To back','back','down']]){
      const order=arranged(s.objects,s.activeObjects,op)
      add(label,()=>s.edit(()=>s.objects.splice(0,s.objects.length,...order)),icon,{disabled:order.every((o,i)=>o===s.objects[i])})
    }
    add('Align', () => this.align(), 'align')
    if (s.activeObjects.length >= 3) add('Distribute', () => this.distribute(), 'spacing')
    add('Duplicate', () => s.duplicate(), 'duplicate')
    add('Delete', () => s.deleteSelection(), 'delete', { danger: true })
  }
  async groupColors() {
    const s = this.s
    const colors = new Map()
    for (const o of s.activeObjects) {
      if (o.type !== 'shape' || o.locked || o.hidden) continue
      const channels = [[o, 'fill']]
      if (o.strokeWidth) channels.push([o, 'stroke'])
      if (o.gradient) channels.push([o.gradient, 'end'])
      for (const [target, key] of channels) {
        const value = target[key]?.toLowerCase()
        if (!/^#[0-9a-f]{6}$/.test(value)) continue
        if (!colors.has(value)) colors.set(value, [])
        colors.get(value).push([target, key])
      }
    }
    if (!colors.size) return notice('Select shapes with solid colors.')
    const entries = [...colors.entries()]
    const controls = Object.fromEntries(entries.map(([color, uses], i) =>
      [i, [color.toUpperCase() + ' · ' + uses.length, color, 'color']]))
    const result = await fields('Group colors', controls)
    if (!result || entries.every(([color], i) => result[i] === color)) return
    s.edit(() => entries.forEach(([, uses], i) => {
      for (const [target, key] of uses) target[key] = result[i]
    }))
  }
  async boxStyle() {
    const o = this.o
    const wasBold = boxIsBold(o)
    const v = await fields('Text box defaults', {
      family: ['Font family', o.family, fontList],
      fontSize: num('Font size in px', o.fontSize, 6, 250),
      tracking: num('Letter spacing (px)', o.tracking || 0, -2, 24, 0.1),
      lineHeight: num('Line height', o.lineHeight, 0.75, 4, 0.05),
      bold: [
        'Weight',
        wasBold ? 'bold' : 'regular',
        [
          ['regular', 'Regular'],
          ['bold', 'Bold'],
        ],
      ],
      color: ['Text color', o.color, 'color'],
      align: ['Alignment', o.align, ['left', 'center', 'right', 'justify']],
    })
    if (v) {
      const isBold = v.bold === 'bold'
      const changes = Object.fromEntries(Object.entries(v).filter(([key,value])=>key!=='bold' && value!==o[key]))
      const patch = boxPatch(o,changes)
      if(wasBold !== isBold) patch.doc = boxWeight(patch.doc,isBold)
      this.change({...patch,bold:false})
    }
  }
  async shapeStyle() {
    const o = this.o
    const values = await fields('Shape style', {
      shadow: num('Shadow offset (px)', o.shadow || 0, 0, 40),
      mode: ['Fill type', o.gradient ? 'Gradient' : 'Solid', ['Solid', 'Gradient']],
      end: ['End color', o.gradient?.end || o.fill, 'color'],
      angle: num('Gradient angle', o.gradient?.angle ?? 0, 0, 359),
      ...(o.style === 'ellipse' ? {} : {
        radius: num('Corner radius (% of short side)', o.radius ?? (o.style === 'round' ? 16 : 0), 0, 50),
      }),
    })
    if (!values) return
    this.change({
      shadow: values.shadow,
      gradient: values.mode === 'Gradient' ? {end: values.end, angle: Number(values.angle)} : null,
      ...(values.radius === undefined ? {} : {radius: Number(values.radius)}),
    })
  }
  async border() {
    const o = this.o
    const v = await fields('Shape border', {
      stroke: ['Border color', o.stroke, 'color'],
      strokeWidth: num('Thickness in px', o.strokeWidth, 0, 96),
    })
    if (v) this.change(v)
  }
  async thickness() {
    const value = await ask('Line thickness', this.o.strokeWidth, 'Thickness in px', {
      type: 'number',
      min: 1,
      max: 64,
    })
    if (value) this.change({ strokeWidth: Number(value), h: Math.max(this.o.h, Number(value)) })
  }
  async fill() {
    const s=this.s,o=this.o
    const node=s.nodeFor(o.id)
    const settings=!s.word && o.type==='shape' && ['rect','round','ellipse'].includes(o.style)
      ? {gradient:o.gradient,opacity:o.opacity}:undefined
    const paint=(col,style=settings)=>{
      if(!node)return
      const temp=drawObject({...o,...style,fill:col},s.model.assets)
      node.replaceChildren(...temp.childNodes)
      node.style.background=temp.style.background
      node.style.opacity=temp.style.opacity
    }
    const value = await colorChoice('Color',o.fill,false,s,paint,settings)
    paint(o.fill,{})
    if (value) this.change({ fill:value,...settings })
  }
  async opacity() {
    const s = this.s
    const targets = s.activeObjects.map((o) => [s.nodeFor(o.id), o.opacity])
    const value = await dialog('Opacity', (body, done) => {
      const form = el('form', 'form', body)
      const label = el('label', 'field', form, 'Percent visible')
      const number = el('input', '', label)
      number.type = 'number'
      number.required = true
      const row = el('div', 'live-percent', form)
      const range = el('input', '', row)
      range.type = 'range'
      range.setAttribute('aria-label', 'Opacity slider')
      for (const input of [range, number]) {
        input.min = 0
        input.max = 100
        input.value = Math.round(this.o.opacity * 100)
        input.oninput = () => {
          if (input.validity.valid) preview(input.value)
        }
      }
      function preview(n) {
        range.value = number.value = Math.max(0, Math.min(100, n))
        for (const [node] of targets) if (node) node.style.opacity = range.value / 100
      }
      row.prepend(button('−', () => preview(Number(range.value) - 1)))
      row.append(button('+', () => preview(Number(range.value) + 1)))
      el('button', 'primary', form, 'Apply').type = 'submit'
      form.onsubmit = (e) => {
        e.preventDefault()
        done(number.value)
      }
    })
    for (const [node, opacity] of targets) if (node) node.style.opacity = opacity
    if (value !== null)
      s.edit(() => {
        for (const o of s.activeObjects) o.opacity = Number(value) / 100
      })
  }
  async rotate() {
    const value = await ask('Rotate', Math.round(this.o.angle), 'Degrees clockwise', {
      type: 'number',
      min: -360,
      max: 360,
      step: 0.5,
    })
    if (value !== null) this.change({ angle: Number(value) })
  }
  async alt() {
    const value = await ask('Image description', this.o.alt || '', 'Alt text', {
      multi: true,
      empty: true,
      maxLength: 500,
    })
    if (value !== null) this.change({ alt: value })
  }
  async crop() {
    const o = this.o
    const asset = this.s.model.assets[o.asset]
    const box = this.s.nodeFor(o.id).getBoundingClientRect()
    const crop = await cropDialog(asset, o.crop, {
      x: box.left + box.width / 2, y: box.top + box.height / 2,
      width: o.w * this.s.zoom, height: o.h * this.s.zoom, angle: o.angle,
    })
    if (!crop) return
    const image = await decodeImage(asset)
    const aspect = (image.naturalWidth * crop[2]) / (image.naturalHeight * crop[3])
    const h = Math.min(this.s.size[1], o.w / aspect)
    this.change({ crop, ...(o.lock ? { w: h * aspect, h } : {}) })
  }
  async resize() {
    const o = this.o,
      [w, h] = this.s.size
    const values = await dialog('Resize in pixels', (body, done) => {
      const f = el('form', 'form', body)
      const [wl, width] = field(...num('Width', o.w, 4, w * 2))
      const [hl, height] = field(...num('Height', o.h, 2, h * 2))
      let lock = o.lock
      const ratio = o.w / o.h
      const toggle = button(
        'Lock aspect ratio',
        () => {
          lock = !lock
          toggle.setAttribute('aria-pressed', String(lock))
          if (lock) width.oninput()
        },
        'lock',
        'choice',
        true,
      )
      toggle.setAttribute('aria-pressed', String(lock))
      width.oninput = () => {
        if (lock) height.value = Math.max(1, Math.round(width.value / ratio))
      }
      height.oninput = () => {
        if (lock) width.value = Math.max(1, Math.round(height.value * ratio))
      }
      f.append(wl, hl, toggle)
      el('button', 'primary', f, 'Apply').type = 'submit'
      f.onsubmit = (e) => {
        e.preventDefault()
        done({ w: Number(width.value), h: Number(height.value), lock })
      }
    })
    if (values) this.change(values)
  }
  async coords() {
    const s = this.s,
      o = this.o
    const [w, h] = s.size
    const values = await fields('Position', {
      x: num('Left in px', o.x, Math.min(0, -o.w + 1), w - 1),
      y: num('Top in px', o.y, Math.min(0, -o.h + 1), h - 1),
      ...(s.word ? { page: num('Page', o.page + 1, 1, s.pageTotal) } : {}),
    })
    if (values) this.shift(values.x - o.x, values.y - o.y, values.page)
  }
  shift(dx, dy, page) {
    this.s.edit(() => this.moveObjects(this.s.activeObjects, dx, dy, page))
  }
  moveObjects(objects, dx, dy, page) {
    const [w, h] = this.s.size
    for (const o of objects) {
      o.x = clamp(o.x + dx, 1 - o.w, w - 1)
      o.y = clamp(o.y + dy, 1 - o.h, h - 1)
      if (page) o.page = page - 1
    }
  }
  async layerPicker(focusGroup=null) {
    const s = this.s,
      objects = s.objects
    if (!objects.length) {
      notice('Insert an element first.')
      return
    }
    const result=await layers(s,labels,focusGroup)
    if(Array.isArray(result)){
      s.multi=false
      s.select(result)
      this.toolbar.show(result.length>1?'arrange':'object')
      return
    }
    const id=result
    if (!id) return
    s.selectObject(id)
    if (s.word && s.object) s.viewport.scrollTop = s.object.page * s.objectOffset * s.zoom
    s.nodeFor(id)?.scrollIntoView({ block: 'nearest', inline: 'nearest' })
  }
  async align(operation) {
    const s = this.s,
      objects = s.activeObjects,
      [w, h] = s.size
    const op = operation || await choose(objects.length > 1 ? 'Align to selection' : 'Align to page', [
      ['left', 'Left', 'left'],
      ['h', 'Horizontal center', 'center'],
      ['right', 'Right', 'right'],
      ['top', 'Top', 'up'],
      ['v', 'Vertical center', 'align'],
      ['bottom', 'Bottom', 'down'],
    ])
    if (!op) return
    const multi = objects.length > 1
    const x = multi ? Math.min(...objects.map((o) => o.x)) : 0,
      y = multi ? Math.min(...objects.map((o) => o.y)) : 0
    const r = multi ? Math.max(...objects.map((o) => o.x + o.w)) : w,
      b = multi ? Math.max(...objects.map((o) => o.y + o.h)) : h
    s.edit(() => {
      for (const o of objects) {
        if (op === 'left') o.x = x
        if (op === 'h') o.x = (x + r - o.w) / 2
        if (op === 'right') o.x = r - o.w
        if (op === 'top') o.y = y
        if (op === 'v') o.y = (y + b - o.h) / 2
        if (op === 'bottom') o.y = b - o.h
      }
    })
  }
  async distribute() {
    const s = this.s
    const axis = await choose('Distribute space', [
      ['x', 'Horizontal', 'align'],
      ['y', 'Vertical', 'spacing'],
    ])
    if (!axis) return
    const size = axis === 'x' ? 'w' : 'h',
      objects = s.activeObjects.sort((a, b) => a[axis] - b[axis])
    const start = objects[0][axis],
      last = objects.at(-1)
    const space =
      (last[axis] + last[size] - start - objects.reduce((sum, o) => sum + o[size], 0)) /
      (objects.length - 1)
    let cursor = start
    s.edit(() => {
      for (const o of objects) {
        o[axis] = cursor
        cursor += o[size] + space
      }
    })
  }
  async mergeCells() {
    const o = this.o
    const v = await fields('Merge empty neighbours', {
      row: num('First row', 1, 1, o.rows.length),
      col: num('First column', 1, 1, o.rows[0].length),
      height: num('Rows', 1, 1, o.rows.length),
      width: num('Columns', Math.min(2, o.rows[0].length), 1, o.rows[0].length),
    })
    if (!v || v.width * v.height < 2) return
    const merges = [...(o.merges || []), [v.row - 1, v.col - 1, v.height, v.width]]
    spanGrid({ ...o, merges })
    this.change({ merges })
  }
  async slideTable(create) {
    const s = this.s,
      [w, h] = s.size
    const initial = create
      ? [
          ['Column 1', 'Column 2'],
          ['', ''],
          ['', ''],
        ]
      : this.o.rows
    const rows = await gridEditor('Table', initial)
    if (!rows) return
    if (create)
      s.insert(table(rows, w * 0.12, h * 0.24, w * 0.76, Math.min(h * 0.68, rows.length * 78)))
    else {
      const widths = rows[0].length === initial[0].length ? this.o.widths : undefined
      spanGrid({ ...this.o, rows, widths })
      this.change({ rows, widths })
    }
  }
  async slideChart(create) {
    const s = this.s,
      [w, h] = s.size
    const o = create ? chart(w * 0.17, h * 0.2, w * 0.66, h * 0.6) : this.o
    const initial = o.labels.map((label, i) => [label, String(o.values[i])])
    const rows = await gridEditor('Column chart', initial, true)
    if (!rows) return
    const data = { labels: rows.map((r) => r[0]), values: rows.map((r) => Number(r[1])) }
    if (create) s.insert({ ...o, ...data })
    else this.change(data)
  }
  async tableStyle() {
    const o = this.o
    const v = await fields('Table style', {
      header: ['Header fill', o.header, 'color'],
      fill: ['Cell fill', o.fill, 'color'],
      border: ['Border color', o.border, 'color'],
      fontSize: num('Font size in px', o.fontSize, 6, 96),
    })
    if (v) this.change(v)
  }
}

function gridEditor(title, initial, numbers = false) {
  return dialog(
    title,
    (body, done) => {
      const rows = initial.map((row) => [...row])
      if (numbers) el('p', '', body, 'Enter a label and a non-negative value for each column.')
      const form = el('form', 'form', body)
      const grid = el('div', 'grid-editor', form)
      const controls = el('div', 'action-row', form)
      function render() {
        grid.replaceChildren()
        controls.replaceChildren()
        grid.style.gridTemplateColumns = 'repeat(' + rows[0].length + ',minmax(112px,1fr)) 48px'
        for (const [r, row] of rows.entries()) {
          for (const [c, value] of row.entries()) {
            const input = el('input', '', grid)
            if (numbers && c === 1) {
              input.type = 'number'
              input.min = 0
              input.max = 1e12
              input.step = 'any'
            }
            input.required = numbers
            input.maxLength = 500
            input.value = value
            input.setAttribute(
              'aria-label',
              numbers
                ? (c ? 'Value ' : 'Label ') + (r + 1)
                : 'Row ' + (r + 1) + ' column ' + (c + 1),
            )
            input.oninput = () => (rows[r][c] = input.value)
          }
          const del = button(
            'Remove row ' + (r + 1),
            () => {
              rows.splice(r, 1)
              render()
            },
            'minus',
          )
          del.disabled = rows.length <= 1
          grid.append(del)
        }
        if (rows.length < (numbers ? 16 : 30))
          controls.append(
            button(
              'Row',
              () => {
                rows.push(numbers ? ['', '0'] : rows[0].map(() => ''))
                render()
                grid.scrollTop = grid.scrollHeight
              },
              'insert',
              '',
              true,
            ),
          )
        if (!numbers) {
          if (rows[0].length < 12)
            controls.append(
              button(
                'Column',
                () => {
                  rows.forEach((row) => row.push(''))
                  render()
                  grid.scrollLeft = grid.scrollWidth
                },
                'insert',
                '',
                true,
              ),
            )
          if (rows[0].length > 1)
            controls.append(
              button(
                'Last column',
                () => {
                  rows.forEach((row) => row.pop())
                  render()
                },
                'minus',
                '',
                true,
              ),
            )
        }
      }
      render()
      el('button', 'primary', form, 'Apply').type = 'submit'
      form.onsubmit = (e) => {
        e.preventDefault()
        done(rows)
      }
    },
    { wide: true },
  )
}
