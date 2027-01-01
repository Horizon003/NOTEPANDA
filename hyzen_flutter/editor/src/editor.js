import {block,normalizeGroups} from './hierarchy.js'
import {downloadOptions,isPicture} from './download.js'
import { exportView } from './table-layout.js'
import { slideshow } from './playback.js'
import {
  History,
  clone,
  snapshot,usedAssets,
  slideSize,
  wordSize,
  GAP,
  clamp,
  validateModel,
  copyObjects,
  duplicateSlide,
  uid,
} from './model.js'
import { connectBridge, native, base64, loadWriter } from './bridge.js'
import { button, el, ask, choose, dialog, $, $$, busy, notice, icon, nextPaint } from './ui.js'
import { Gallery } from './gallery.js'
import { drawObject, slideSurface, position, applyText } from './render.js'
import { makeEditor, adjustBreaks, pagesIn, setSelection, richHTML } from './rich.js'
import { layoutFor, illustration, themes } from './templates.js'
import { Toolbar } from './toolbar.js'
import { dragSlide } from './slide-drag.js'
import { CanvasGestures } from './gestures.js'

export class Session {
  history = new History()
  selected = []
  slideIndex = 0
  pageIndex = 0
  pageCount = 1
  zoom = 1
  fit = true
  move = false
  multi = false
  revision = 0
  saved = 0
  disposers = []
  constructor(model, title, created) {
    this.model = model
    this.title = title
    this.word = model.kind === 'word'
    this.created = created
  }
  get size() {
    return this.word ? wordSize(this.model.page) : slideSize(this.model.ratio)
  }
  get slide() {
    return this.model.slides?.[this.slideIndex]
  }
  get objects() {
    return this.word ? this.model.objects : this.slide.objects
  }
  get object() {
    return this.objects.find((o) => o.id === this.selected[0])
  }
  get activeObjects() {
    return this.objects.filter((o) => this.selected.includes(o.id))
  }
  get activeEditor() {
    return this.textEditor || (this.word && !this.selected.length ? this.wordEditor : null)
  }
  get pageTotal() {
    return this.word ? this.pageCount : this.model.slides.length
  }
  get objectOffset() {
    return this.word ? this.size[1] + GAP : 0
  }
  get view() {
    const sel = this.activeEditor?.state.selection
    return {
      selected: [...this.selected],
      slide: this.slideIndex,
      page: this.pageIndex,
      cursor: sel ? [sel.from, sel.to] : null,
      editing: !!this.textEditor,
    }
  }
  frame() {
    return this.history.capture(this.model, this.view)
  }
  record(frame, group = '') {
    this.history.record(frame, group)
    this.changed()
  }
  changed() {
    this.revision++
    this.status('Saving…')
    this.updateHeader()
    clearTimeout(this.saveTimer)
    this.saveTimer = setTimeout(() => this.save().catch(() => {}), 460)
  }
  async save() {
    clearTimeout(this.saveTimer)
    if (this.saving) return this.saving
    if (this.saved === this.revision) return
    this.saving = (async () => {
      while (this.saved !== this.revision) {
        const revision = this.revision
        const title = this.title
        // A pointer gesture may still be cancelled. Persist its last committed
        // geometry until pointerup records an independent undo frame.
        const drag = this.gestures?.action?.frame
        const current = drag ? { ...drag.state, assets: drag.assets } : this.model
        const result = await native('save', {
          data: snapshot(current, { prune: !drag }),
          title,
          pages: this.pageTotal,
        })
        this.saved = revision
        if (title === this.title) this.title = result.title
      }
      this.status('Saved')
      this.updateHeader()
      this.previewLater()
    })()
    try {
      await this.saving
    } catch (error) {
      this.status('Retry save')
      notice(error.message, true)
      throw error
    } finally {
      this.saving = null
    }
  }
  status(text) {
    this.stateLabel.textContent = text
    this.stateLabel.classList.toggle('saving', text === 'Saving…')
    this.stateLabel.classList.toggle('danger', text === 'Retry save')
    this.nameButton.setAttribute('aria-label', this.title + ' · ' + text + '. Rename file')
  }
  previewLater() {
    clearTimeout(this.previewTimer)
    this.previewTimer = setTimeout(() => this.preview(), 1500)
  }
  async coverImage() {
    if (this.cover?.revision === this.revision) return this.cover.data
    const revision = this.revision
    const preview = (await loadWriter('pdf')).preview
    const data = await preview(this)
    if (revision !== this.revision || this.dragging) return null
    if (data && data.length < 699000) {
      this.cover = { data, revision }
      return data
    }
    return null
  }
  async preview() {
    this.previewTimer = null
    if (
      this.exporting ||
      this.previewing ||
      this.dragging ||
      this.saving ||
      this.saved !== this.revision ||
      document.hidden
    )
      return
    this.previewing = true
    try {
      const data = await this.coverImage()
      if (data) await native('preview', { data, pages: this.pageTotal })
    } catch (_) {
      // A thumbnail is derived data. Saving the model must not depend on it.
    } finally {
      this.previewing = false
    }
  }
  async back() {
    if (this.closing || !$('#busy').hidden) return
    if (this.dragging) {
      this.gestures.cancel()
      return
    }
    if ($('#sheet').open) {
      $('#sheet').close()
      return
    }
    if (this.playback) {
      this.endPlayback()
      return
    }
    if(this.canvasOptions && !this.viewBar.hidden){
      this.toggleView(false)
      return
    }
    if(this.strip?.classList.contains('expanded')){
      this.toggleThumbnails(false)
      return
    }
    if (this.toolbar.open) {
      this.toolbar.show('')
      return
    }
    if (this.selected.length || this.move) {
      this.setMove(false)
      this.select([])
      return
    }
    // A system Back and an on-screen Back can arrive during the same
    // async save. Only one close attempt owns the save and the preview.
    this.closing = true
    let discard = false
    const revision = this.revision
    try {
      try {
        await this.save()
        if (this.revision !== revision) return
        if (this.previewTimer && !this.previewing) {
          clearTimeout(this.previewTimer)
          await this.preview()
        }
      } catch (_) {
        const leave = await choose('Changes are not saved', [
          ['stay', 'Keep editing'],
          ['leave', 'Leave without saving'],
        ])
        if (leave !== 'leave') return
        discard = true
      }
      if (this.revision !== revision || this.dragging || this.exporting) return
      if (
        !discard &&
        (await choose('Close editor?', [
          ['stay', 'Keep editing'],
          ['exit', 'Save and close'],
        ])) !== 'exit'
      )
        return
      // Typing or starting a gesture during a slow save cancels the exit.
      // The newer change will follow the normal autosave path.
      if (this.revision !== revision || this.dragging || this.exporting || $('#sheet').open) return
      await native('exit')
    } finally {
      this.closing = false
    }
  }

  mount() {
    const app = $('#app')
    app.replaceChildren()
    app.classList.toggle('studio',!this.word)
    this.top = el('header', 'top', app)
    this.nameButton = button(
      'Rename file',
      async () => {
        if (this.stateLabel.textContent === 'Retry save') {
          await this.save()
          return
        }
        const name = await ask('Rename file', this.title, 'File name')
        if (name && name !== this.title) {
          this.title = name
          this.changed()
          await this.save()
        }
      },
      '',
      'editor-title',
      false,
    )
    this.nameLabel = el('span', 'file-name', this.nameButton, this.title)
    this.stateLabel = el('span', 'save-state', this.nameButton, 'Saved')
    this.stateLabel.setAttribute('role', 'status')
    this.undoButton = button('Undo', () => this.undo(false), 'undo')
    this.redoButton = button('Redo', () => this.undo(true), 'redo')
    const actions = el('div', 'action-pill')
    this.top.append(
      button('Back', () => this.back(), 'back'),
      this.nameButton,
      actions,
    )
    if(!this.word){
      this.canvasOptions=button('Canvas options',()=>this.toggleView(this.viewBar.hidden),'more')
      this.canvasOptions.setAttribute('aria-controls','canvas-view')
      this.canvasOptions.setAttribute('aria-expanded','false')
    }
    actions.append(
      this.undoButton,
      this.redoButton,
      ...(!this.word ? [this.canvasOptions] : []),
      button('Export', () => this.exportFile(), 'export', 'export'),
    )
    this.viewport = el('div', 'viewport', app)
    this.viewport.setAttribute('aria-label', this.word ? 'Document canvas' : 'Slide canvas')
    this.surfaceArea = el('div', 'surface-area', this.viewport)
    this.scaler = el('div', 'scale-origin', this.surfaceArea)
    this.scene = el('div', 'scene', this.scaler)
    this.handles = el('div', 'handles', this.surfaceArea)
    this.viewBar = el('div', 'view-bar', app)
    this.positionLabel = button('Go to page', () => this.goToPage(), '', 'position', false)
    this.zoomLabel = button('Reset zoom', () => this.setZoom(1), '', 'zoom-label', false)
    this.zoomLabel.setAttribute(
      'aria-description',
      'Drag horizontally to adjust zoom. Tap to reset.',
    )
    this.enableZoomScrub()
    this.viewBar.append(
      this.positionLabel,
      button('Zoom out', () => this.setZoom(this.zoom / 1.22), 'minus'),
      this.zoomLabel,
      button('Zoom in', () => this.setZoom(this.zoom * 1.22), 'insert'),
      button('Fit to screen', () => this.fitView(), 'fit'),
    )
    if (!this.word) {
      this.viewBar.hidden=true
      this.viewBar.id='canvas-view'
      this.top.after(this.viewBar)
      this.viewBar.append(
        button('Play slideshow', () => this.play(), 'play'),
        button('Share options', () => this.shareOptions(), 'share'),
      )
      this.dots=button('Slide thumbnails',()=>this.toggleThumbnails(!this.strip.classList.contains('expanded')),'','slide-dots',false)
      this.dots.setAttribute('aria-controls','slide-list')
      this.dots.setAttribute('aria-expanded','false')
      app.append(this.dots)
      this.strip = el('nav', 'slide-strip', app)
      this.strip.id='slide-list'
      this.strip.addEventListener('contextmenu', (e) => e.preventDefault())
      this.compact = matchMedia('(max-height: 600px)')
      this.compact.addEventListener('change', () => {
        this.toggleThumbnails(false)
        this.toolbar.refresh()
      })
    }
    app.classList.add('editing')
    this.toolbar = new Toolbar(this, app)
    this.gestures = new CanvasGestures(this)
    this.render()
    this.fitView()
    this.resizeObserver = new ResizeObserver(() =>
      this.fit ? this.fitView() : this.setZoom(this.zoom),
    )
    this.resizeObserver.observe(this.viewport)
    this.viewport.addEventListener(
      'scroll',
      () => {
        if (!this.word) return
        const current = clamp(
          Math.floor(
            (this.viewport.scrollTop + this.viewport.clientHeight * 0.4) /
              this.zoom /
              this.objectOffset,
          ),
          0,
          this.pageCount - 1,
        )
        if (current !== this.pageIndex) {
          this.pageIndex = current
          this.updateHeader()
        }
      },
      { passive: true },
    )
    this.status(this.created ? 'Saving…' : 'Saved')
    if (this.created) this.changed()
  }

  toggleView(open){
    if(open)this.toggleThumbnails(false)
    this.viewBar.hidden=!open
    this.canvasOptions.setAttribute('aria-expanded',String(open))
  }
  toggleThumbnails(open){
    if(open){
      this.toggleView(false)
      if(this.compact.matches)this.toolbar.show('')
    }
    this.strip.classList.toggle('expanded',open)
    this.dots.setAttribute('aria-expanded',String(open))
    if(open)this.strip.querySelector('[aria-current=true]')?.scrollIntoView({block:'nearest',inline:'nearest'})
  }
  updateHeader() {
    this.undoButton.disabled = !this.history.past.length
    this.redoButton.disabled = !this.history.future.length
    this.nameLabel.textContent = this.title
    this.positionLabel.textContent =
      1 + (this.word ? this.pageIndex : this.slideIndex) + ' / ' + this.pageTotal
    this.positionLabel.setAttribute('aria-label', this.word ? 'Go to page' : 'Go to slide')
    this.zoomLabel.textContent = Math.round(this.zoom * 100) + '%'
  }
  async goToPage() {
    const current = this.word ? this.pageIndex : this.slideIndex
    const result = await ask(
      this.word ? 'Go to page' : 'Go to slide',
      String(current + 1),
      'Number',
      {
        type: 'number',
        min: 1,
        max: this.pageTotal,
      },
    )
    if (!result) return
    if (this.word) this.viewport.scrollTop = (Number(result) - 1) * this.objectOffset * this.zoom
    else this.selectSlide(Number(result) - 1)
  }

  enableZoomScrub() {
    const label = this.zoomLabel
    let start = null
    let scrubbed = false
    label.onpointerdown = (event) => {
      if (!event.isPrimary || event.button !== 0) return
      start = { id: event.pointerId, x: event.clientX, zoom: this.zoom }
      scrubbed = false
      label.setPointerCapture(event.pointerId)
    }
    label.onpointermove = (event) => {
      if (start?.id !== event.pointerId) return
      const delta = event.clientX - start.x
      if (!scrubbed && Math.abs(delta) < 5) return
      scrubbed = true
      label.classList.add('scrubbing')
      this.setZoom(start.zoom * Math.pow(2, delta / 72))
    }
    // Android can suppress the click after a quick touch scrub. Handle a
    // stationary touch here as well as keyboard and mouse clicks below.
    label.onpointerup = (event) => {
      if (start?.id === event.pointerId && event.pointerType === 'touch' && !scrubbed) {
        this.setZoom(1)
        scrubbed = true
      }
    }
    label.onlostpointercapture = (event) => {
      if (start?.id !== event.pointerId) return
      start = null
      label.classList.remove('scrubbing')
    }
    // A drag can produce a synthetic click on release. Preserve keyboard reset.
    label.addEventListener(
      'click',
      (event) => {
        if (scrubbed && event.detail) event.stopImmediatePropagation()
        scrubbed = false
      },
      true,
    )
  }

  fitView() {
    this.fit = true
    const [w, h] = this.size
    const fitWidth = (this.viewport.clientWidth - (this.viewport.clientWidth < 380 ? 20 : 38)) / w
    const fitHeight = (this.viewport.clientHeight - 36) / h
    const zoom = Math.max(0.08, Math.min(1.2, fitWidth, this.word ? Infinity : fitHeight))
    this.setZoom(zoom, null, true)
  }
  setZoom(value, anchor = null, auto = false) {
    this.fit = auto
    const old = this.zoom,
      box = this.viewport.getBoundingClientRect()
    const x = anchor?.x ?? box.width / 2,
      y = anchor?.y ?? box.height / 2
    const targetX = (this.viewport.scrollLeft + x - this.surfaceArea.offsetLeft) / old
    const targetY = (this.viewport.scrollTop + y - this.surfaceArea.offsetTop) / old
    this.zoom = clamp(value, 0.06, 3.5)
    this.viewport.classList.toggle('paging', !this.word && auto && this.pageTotal>1)
    const [w, h] = this.size
    const height = this.word ? this.pageCount * (h + GAP) - GAP : h
    this.surfaceArea.style.width = w * this.zoom + 'px'
    this.surfaceArea.style.height = height * this.zoom + 'px'
    this.scaler.style.width = w + 'px'
    this.scaler.style.height = height + 'px'
    this.scaler.style.transform = 'scale(' + this.zoom + ')'
    this.viewport.scrollLeft = targetX * this.zoom - x + this.surfaceArea.offsetLeft
    this.viewport.scrollTop = targetY * this.zoom - y + this.surfaceArea.offsetTop
    this.updateHeader()
    this.gestures.drawHandles()
  }

  render(cursor = null) {
    this.stopText()
    this.wordObserver?.disconnect()
    this.wordEditor?.destroy()
    this.wordEditor = null
    this.scene.replaceChildren()
    if (this.word) {
      const root = el('div', 'word-root', this.scene)
      root.style.background = this.model.page.background
      const holder = el('div', 'word-flow', root)
      this.objectLayer = el('div', 'object-layer', root)
      this.wordEditor = makeEditor({
        element: holder,
        doc: this.model.doc,
        page: this.model.page,
        assets: this.model.assets,
        update: (doc, editor) => {
          this.updateText(doc, 'word')
          this.paginate()
          this.followCursor(editor)
        },
        selection: (editor) => this.selectionChanged(editor),
        ready: (editor) => {
          this.wordObserver = new ResizeObserver(() => this.paginate())
          this.wordObserver.observe(editor.view.dom)
          this.paginate()
          if (cursor) setSelection(editor, ...cursor)
        },
        undo: (redo) => this.undo(redo),
      })
      this.wordEditor.setEditable(!this.move, false)
      this.drawObjects()
    } else {
      this.objectLayer = slideSurface(this.slide, this.model)
      this.scene.append(this.objectLayer)
      this.renderStrip()
    }
    this.toolbar.refresh()
    this.updateHeader()
    if (this.fit) this.fitView()
    else this.setZoom(this.zoom)
    this.gestures.drawHandles()
  }
  paginate() {
    cancelAnimationFrame(this.layoutRequest)
    this.layoutRequest = requestAnimationFrame(() => {
      if (!this.wordEditor || this.wordEditor.isDestroyed) return
      adjustBreaks(this.wordEditor, this.model.page, this.zoom)
      const count = Math.max(
        pagesIn(this.wordEditor.view.dom),
        1,
        ...this.objects.map((o) => (o.page || 0) + 1),
      )
      if (count !== this.pageCount) {
        this.pageCount = count
        this.setZoom(this.zoom, null, this.fit)
        if (this.revision > 0) this.changed()
      }
    })
  }
  followCursor(editor) {
    if (!editor?.isFocused || this.move) return
    requestAnimationFrame(() => {
      if (editor.isDestroyed || !editor.isFocused) return
      const rect = editor.view.coordsAtPos(editor.state.selection.head)
      const view = this.viewport.getBoundingClientRect()
      if (rect.bottom > view.bottom - 20) this.viewport.scrollTop += rect.bottom - view.bottom + 34
      if (rect.top < view.top + 16) this.viewport.scrollTop += rect.top - view.top - 26
      if (rect.right > view.right - 20) this.viewport.scrollLeft += rect.right - view.right + 32
      if (rect.left < view.left + 20) this.viewport.scrollLeft += rect.left - view.left - 32
    })
  }
  selectionChanged(editor) {
    if (editor === this.wordEditor && editor.isFocused && this.selected.length) this.select([])
    this.followCursor(editor)
    if (editor === this.wordEditor) {
      const key =
        editor.state.selection.node?.type.name === 'flowImage'
          ? 'picture'
          : editor.isActive('table')
            ? 'table'
            : 'text'
      if (this.contextKey !== key) {
        this.contextKey = key
        if (key === 'picture') this.toolbar.show('picture')
        else if (this.toolbar.open === 'picture') this.toolbar.show('')
        this.toolbar.refresh()
      }
    }
    this.toolbar.sync()
  }
  updateText(doc, key) {
    const group = this.formatting ? this.formatGroup || '' : 'typing-' + key
    const frame = this.skipHistory || this.history.canMerge(group) ? null : this.frame()
    if (key === 'word') this.model.doc = doc
    else {
      const o = this.objects.find((o) => o.id === key)
      if (!o) return
      o.doc = doc
      const target = this.nodeFor(key)
      if (target) {
        o.h = Math.max(o.h, $('.tiptap', target)?.scrollHeight || 0)
        position(target, o, (o.page || 0) * this.objectOffset)
        this.gestures.drawHandles()
      }
      this.refreshThumbnail()
    }
    if (!this.skipHistory) this.record(frame, group)
  }
  nodeFor(id) {
    return $$('.object', this.objectLayer).find((n) => n.dataset.id === id)
  }
  drawObjects() {
    this.stopText()
    if (this.word) {
      this.objectLayer.replaceChildren()
      for (const o of this.objects)
        this.objectLayer.append(drawObject(o, this.model.assets, (o.page || 0) * this.objectOffset))
      this.paginate()
    } else {
      const node = slideSurface(this.slide, this.model)
      this.objectLayer.replaceWith(node)
      this.objectLayer = node
      this.refreshThumbnail()
    }
    this.gestures.drawHandles()
  }
  stopText() {
    if (!this.textEditor) return
    const obj = this.objects.find((o) => o.id === this.editingId)
    this.textEditor.destroy()
    this.textEditor = null
    const target = this.nodeFor(this.editingId)
    if (obj && target)
      target.replaceWith(drawObject(obj, this.model.assets, (obj.page || 0) * this.objectOffset))
    this.editingId = null
  }
  editText(cursor = null, selectAll = false) {
    const obj = this.object
    if (obj?.type !== 'text' || this.move) return
    if (this.textEditor) {
      this.textEditor.commands.focus()
      return
    }
    const parent = this.nodeFor(obj.id)
    parent.replaceChildren()
    parent.classList.add('typing')
    this.editingId = obj.id
    this.textEditor = makeEditor({
      element: parent,
      doc: obj.doc,
      update: (doc) => this.updateText(doc, obj.id),
      ready: (editor) => {
        editor.commands.focus(selectAll ? 'all' : 'end', { scrollIntoView: false })
        if (cursor) setSelection(editor, ...cursor)
        this.followCursor(editor)
      },
      selection: (editor) => this.selectionChanged(editor),
      undo: (redo) => this.undo(redo),
    })
    this.toolbar.refresh()
  }
  setMove(on) {
    this.move = on
    if (on) {
      this.stopText()
      this.wordEditor?.commands.blur()
    }
    this.wordEditor?.setEditable(!on, false)
    this.scene.classList.toggle('moving', on)
    this.gestures.drawHandles()
    this.toolbar.refresh()
  }
  select(ids) {
    this.stopText()
    this.selected = ids
    if (ids.length) this.wordEditor?.commands.blur()
    if (!ids.length) this.multi = false
    this.gestures.drawHandles()
    this.toolbar.selectionChanged()
  }
  selectObject(id) {
    const o = this.objects.find((o) => o.id === id)
    if (!o) return
    const members=block(this.objects,o)
    if(members.some(item=>item.hidden||item.locked)){
      this.select([])
      notice('Use Layers to show or unlock this selection.')
      return
    }
    const ids=members.map(item=>item.id)
    if (this.multi) {
      if (this.word && this.object && this.object.page !== o.page) {
        notice('Select elements on the same page.')
        return
      }
      this.select(
        this.selected.includes(id)
          ? this.selected.filter((key) => !ids.includes(key))
          : [...new Set([...this.selected, ...ids])],
      )
    } else this.select(ids)
  }

  edit(change, mode = 'objects') {
    this.stopText()
    const frame = this.frame()
    change()
    if (mode === 'objects') this.drawObjects()
    else if (mode === 'all') this.render(frame.view.cursor)
    this.record(frame)
    this.toolbar.refresh()
  }
  undo(redo) {
    const restore = this.history.step(redo, this.frame())
    if (!restore) return
    this.stopText()
    const { model, view } = restore
    this.model = model
    this.slideIndex = view.slide
    this.selected = view.selected.filter(id=>this.objects.some(o=>o.id===id&&!o.locked&&!o.hidden))
    this.pageIndex = view.page
    this.setMove(false)
    this.render(view.editing ? null : view.cursor)
    if (view.editing && this.object?.type === 'text') this.editText(view.cursor)
    this.changed()
  }
  insert(o, selectAll = false) {
    if (this.word) o.page = this.pageIndex
    this.setMove(false)
    this.edit(() => this.objects.push(o))
    this.select([o.id])
    if (o.type === 'text') this.editText(null, selectAll)
  }
  deleteSelection() {
    if (!this.selected.length) return
    this.edit(() => {
      for (let i = this.objects.length - 1; i >= 0; i--) {
        if (this.selected.includes(this.objects[i].id)) this.objects.splice(i, 1)
      }
      normalizeGroups(this.objects)
    })
    this.select([])
  }
  copyLayers(){
    const objects=clone(this.activeObjects)
    normalizeGroups(objects)
    this.copied={objects,assets:usedAssets({kind:'slides',assets:this.model.assets,slides:[{objects}]})}
    this.toolbar.refresh()
    notice(this.word?'Copied to this document':'Copied to this presentation')
  }
  pasteLayers(){
    if(!this.copied)return
    const copies=copyObjects(this.copied.objects)
    const [w,h]=this.size
    const dx=copies.every(o=>o.x+o.w+18<=w)?18:0
    const dy=copies.every(o=>o.y+o.h+18<=h)?18:0
    for(const o of copies){o.x+=dx;o.y+=dy}
    this.edit(()=>{
      Object.assign(this.model.assets,this.copied.assets)
      this.objects.push(...copies)
    })
    this.select(copies.map(o=>o.id))
  }
  duplicate() {
    const copies = copyObjects(this.activeObjects)
    normalizeGroups(copies)
    for (const o of copies) {
      o.x += 18
      o.y += 18
    }
    this.edit(() => this.objects.push(...copies))
    this.select(copies.map((o) => o.id))
  }

  selectSlide(index) {
    if (this.word || !this.model.slides[index]) return
    this.select([])
    this.setMove(false)
    this.slideIndex = index
    this.render()
    this.fitView()
    this.viewport.scrollTo(0, 0)
  }
  slideChange(change, index) {
    const frame = this.frame()
    this.stopText()
    change()
    this.selectSlide(clamp(index, 0, this.model.slides.length - 1))
    this.record(frame)
  }
  moveSlide(from, to) {
    if (from === to || !this.model.slides[to]) return
    this.slideChange(() => {
      const slides = this.model.slides
      slides.splice(to, 0, slides.splice(from, 1)[0])
    }, to)
  }
  addSlide(layout = 10) {
    const index = this.slideIndex + 1
    this.slideChange(() => {
      if (layout !== 10 && !this.model.assets.cover)
        this.model.assets.cover = illustration(
          themes[this.model.theme].slice(1, 4),
          this.model.theme,
        )
      this.model.slides.splice(
        index,
        0,
        layoutFor(this.model.theme, layout, 'cover', this.model.ratio),
      )
    }, index)
  }

  renderStrip() {
    const previous = this.strip.scrollLeft
    this.strip.replaceChildren()
    this.dots.replaceChildren()
    const total=this.model.slides.length
    const count=Math.min(total,7)
    const start=clamp(this.slideIndex-3,0,total-count)
    for(let i=0;i<count;i++)el('span',i+start===this.slideIndex?'current':'',this.dots)
    this.dots.setAttribute('aria-description','Slide '+(this.slideIndex+1)+' of '+total)
    this.dots.title='Slide '+(this.slideIndex+1)+' of '+total+' · Show or hide thumbnails'
    this.strip.setAttribute('aria-label', 'Presentation slides')
    const [w, h] = this.size
    const items = this.model.slides.map((slide, i) => {
      const tab = button(
        'Slide ' + (i + 1),
        () => {
          if (performance.now() > (this.blockTapUntil || 0)) this.selectSlide(i)
        },
        '',
        'slide-thumb',
        false,
      )
      tab.dataset.index = i
      tab.setAttribute('aria-current', String(i === this.slideIndex))
      tab.style.width = Math.max(60, (48 * w) / h + 6) + 'px'
      const preview = el('div', 'slide-mini', tab)
      el('span', 'slide-number', tab, String(i + 1))
      this.strip.append(tab)
      tab.addEventListener('pointerdown', (event) => dragSlide(this, event, tab, i))
      return tab
    })
    this.strip.append(button('New slide', () => this.addSlide(), 'insert', 'new-slide'))
    this.strip.scrollLeft = previous
    const current = items[this.slideIndex]
    if (current) current.scrollIntoView({ block: 'nearest', inline: 'nearest' })
    this.thumbObserver?.disconnect()
    this.thumbObserver = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          const tab = entry.target
          if (entry.isIntersecting) this.drawThumb(tab)
          else $('.slide-mini', tab).replaceChildren()
        }
      },
      { root: this.strip, rootMargin: '100px' },
    )
    for (const t of items) this.thumbObserver.observe(t)
  }
  renderSlide(index) {
    return slideSurface(this.model.slides[index], this.model)
  }
  drawThumb(tab) {
    const slide = this.model.slides[Number(tab.dataset.index)]
    if (!slide) return
    const surface = slideSurface(slide, this.model)
    surface.style.transform = 'scale(' + 48 / this.size[1] + ')'
    surface.setAttribute('aria-hidden', 'true')
    $('.slide-mini', tab).replaceChildren(surface)
  }
  refreshThumbnail() {
    clearTimeout(this.thumbTimer)
    if (!this.word)
      this.thumbTimer = setTimeout(() => {
        const tab = $('[aria-current=true]', this.strip)
        if (tab) this.drawThumb(tab)
      }, 150)
  }
  play() {
    if (this.playback) return
    this.toggleView(false)
    this.toggleThumbnails(false)
    this.select([])
    this.setMove(false)
    this.toolbar.show('')
    this.playback = slideshow(this)
  }
  endPlayback() {
    this.playback?.()
    this.playback = null
  }

  async shareOptions(){
    const action=await choose('Share or present',[
      ['play','Present','play'],['export','Export and share','export'],
      ['pptx','Microsoft PowerPoint','layout']
    ],'Save a copy to Workspace, then share it or save it to your phone.')
    if(action==='play')this.play()
    else if(action)await this.exportFile(action==='pptx'?'pptx':'pdf')
  }
  async exportFile(preferred='pdf') {
    if (this.exporting) return
    const output = await dialog('Export a copy', (body, done) => {
      const field = el('label', 'field', body, 'File name')
      const name = el('input', '', field)
      name.maxLength = 100
      const stem = (value) => value.trim().replace(/(?:\.(?:pdf|docx?|pptx?|jpg|png|webp))+$/i, '').trim()
      name.value = stem(this.title)
      const formats = el('div', 'export-formats', body)
      formats.setAttribute('role', 'radiogroup')
      formats.setAttribute('aria-label', 'File type')
      for (const [ext, title] of [
        ['pdf', 'PDF (Recommended)'],
        this.word ? ['docx', 'Editable Word (.docx)'] : ['pptx', 'Editable PowerPoint (.pptx)'],
        ...(!this.word?[['jpg','JPG'],['png','PNG'],['webp','WebP']]:[]),
      ]) {
        const row = el('label', 'choice', formats)
        const radio = el('input', '', row)
        radio.type = 'radio'
        radio.name = 'format'
        radio.value = ext
        radio.checked = ext === preferred
        el('span', '', row, title)
      }
      const options=this.word?()=>({}):downloadOptions(body,formats,this)
      el(
        'p',
        '',
        body,
        'PDF is recommended for viewing, sharing, and printing. Some apps and file browsers may not preview Word or PowerPoint files. Open a DOCX in Word to edit it, or a PPTX in PowerPoint to present or edit it.',
      )
      if(!this.word&&this.model.slides.some(slide=>slide.objects.some(o=>o.hidden)))
        el('p','',body,'Hidden layers will be omitted from this copy. They remain in your project.')
      if(!this.word&&this.model.slides.some(slide=>slide.objects.some(o=>(o.entrance&&o.entrance!=='none')||(o.exit&&o.exit!=='none'))))
        el('p','',body,'PDF shows the finished design. PowerPoint keeps timing, tap groups and rise entrances. Other motion uses a fade in this copy.')
      if (this.word) {
        el('p', '', body, 'Word may reflow pages, substitute fonts or reposition floating objects.')
      } else if (this.model.slides.some(slide => slide.objects.some(o => o.type === 'table' && !o.hidden))) {
        el('p', '', body, 'Long tables continue on extra slides with repeated headings. Continued rows use upright, independent tables. Vertical merges too tall for one slide split into editable cells.')
      }
      const submit = button('Export', () => {
        const value = stem(name.value)
        const settings=options()
        if (value && settings) done({ name:value, format:formats.querySelector(':checked').value,...settings })
      }, 'export', 'primary', true)
      body.append(submit)
      name.oninput = () => { submit.disabled = !stem(name.value) }
      name.oninput()
    })
    if (!output) return
    return this.saveOutput(output)
  }
  async saveOutput(output) {
    const { name, format } = output
    this.exporting = true
    let file
    try {
      busy('Saving changes…')
      await nextPaint()
      await this.save()
      const writer = await loadWriter(format === 'pdf' || isPicture(format) ? 'pdf' : this.model.kind)
      busy('Preparing ' + format.toUpperCase() + '…')
      await nextPaint()
      const source=output.selected?Object.assign(Object.create(this),{
        model:{...this.model,slides:output.selected.map(i=>this.model.slides[i])},slideIndex:0
      }):this
      const outputSession=isPicture(format)?source:exportView(source)
      const blob=isPicture(format)?await writer.picture(source,output):await writer.write(outputSession,busy,output)
      if (!blob?.size) throw Error('The export is empty. Your project is still saved.')
      busy('Verifying and saving to Workspace…')
      // A derived thumbnail is optional. It must never block a valid export.
      const preview =
        format === 'pdf' || isPicture(format) || output.selected ? null : await this.coverImage().catch(() => null)
      file = await native('export', {
        extension: format,
        name,
        data: await base64(blob),
        pages: outputSession.pageTotal,
        preview,
      })
    } finally {
      this.exporting = false
      if (!this.previewTimer) this.previewLater()
      busy()
    }
    const action = await dialog('Saved to Workspace', (body, done) => {
      el('p', '', body, file)
      body.append(
        button('Share', () => done('share'), 'share', 'choice', true),
        button('Save a copy to phone', () => done('device'), 'export', 'choice', true),
        button('Done', () => done(), 'check', 'choice', true),
      )
    })
    if (action) {
      const result = await native(action)
      if (action === 'device' && result) notice('Saved to phone')
    }
  }
}
let session, gallery
window.pandaBack = () => {
  if ($('#sheet').open) {
    $('#sheet').close()
    return
  }
  if (session) return session.back().catch((e) => notice(e.message, true))
  else if (gallery) gallery.back()
  else native('exit')
}
window.pandaPause = () => session?.save().catch(() => {})
document.addEventListener('visibilitychange', () => {
  if (document.hidden) window.pandaPause()
})
document.addEventListener('keydown', (e) => {
  if ($('#sheet').open || !$('#busy').hidden) return
  if (e.key === 'Escape') {
    e.preventDefault()
    window.pandaBack()
    return
  }
  if (!session || session.playback) return
  if (e.ctrlKey || e.metaKey) {
    const key = e.key.toLowerCase()
    const canvasShortcut = !session.word && !session.textEditor &&
      !e.altKey && !e.shiftKey && !e.defaultPrevented &&
      !e.target.closest('input, textarea, select, [contenteditable=true]')
    if (canvasShortcut && key === 'c' && session.selected.length) {
      e.preventDefault()
      session.copyLayers()
    }
    if (canvasShortcut && key === 'v' && session.copied) {
      e.preventDefault()
      session.pasteLayers()
    }
    if (key === 's') {
      e.preventDefault()
      window.pandaPause()
    }
    if (key === 'f' && session.activeEditor) {
      e.preventDefault()
      session.toolbar.find()
    }
    if (!e.defaultPrevented && (key === 'z' || key === 'y')) {
      e.preventDefault()
      session.undo(key === 'y' || e.shiftKey)
    }
  }
  if (['Delete', 'Backspace'].includes(e.key) && session.selected.length && !session.textEditor) {
    e.preventDefault()
    session.deleteSelection()
  }
})
async function boot() {
  connectBridge()
  const config = await native('ready')
  const root = document.documentElement
  const systemMotion = matchMedia('(prefers-reduced-motion: reduce)')
  let reduce,
    appearance = config
  function updateAppearance(current) {
    appearance = current
    reduce = current.reduce || systemMotion.matches
    root.classList.toggle('dark', !!current.dark)
    root.classList.toggle('reduce', reduce)
    root.style.setProperty('--scale', clamp(current.scale || 1, 0.95, 2))
    if (session) session.reduce = reduce
    if (reduce) {
      for (const animation of document.getAnimations()) {
        if (animation.effect?.getTiming().iterations !== Infinity) animation.finish()
      }
    }
  }
  window.pandaAppearance = updateAppearance
  systemMotion.addEventListener('change', () => updateAppearance(appearance))
  updateAppearance(config)
  await document.fonts.ready
  async function start(model, title, created = true) {
    session = new Session(model, title, created)
    session.reduce = reduce
    gallery = null
    session.mount()
    if (created) {
      try {
        busy('Creating in Workspace…')
        await session.save()
      } finally {
        busy()
      }
    } else if (!config.hasPreview) session.previewLater()
    return session
  }
  if (config.data)
    await start(validateModel(JSON.parse(config.data), config.kind), config.title, false)
  else gallery = new Gallery(config.kind, start)
}
boot().catch((error) => {
  const app = $('#app')
  app.replaceChildren()
  const card = el('section', 'gallery', app)
  el('h1', '', card, 'Unable to open editor')
  el('p', '', card, error.message)
  card.append(button('Return to Workspace', () => native('exit'), 'back', 'choice', true))
})

// Programmatic updates from step buttons and direct pointer drags share a track.
function paintRange(node) {
  const min=Number(node.min||0), max=Number(node.max||100)
  node.style.setProperty('--fill', 100*(node.valueAsNumber-min)/(max-min||1)+'%')
}
document.addEventListener('input',e=>{
  if(e.target.matches('input[type=range]')) paintRange(e.target)
  else if(e.target.matches('input[type=number]')) e.target.parentNode.querySelectorAll('input[type=range]').forEach(paintRange)
})
document.addEventListener('click',e=>e.target.closest('button')?.parentNode?.querySelectorAll('input[type=range]').forEach(paintRange))
new MutationObserver(records=>{
  for(const record of records)for(const node of record.addedNodes){
    if(node.nodeType!==1)continue
    if(node.matches('input[type=range]'))paintRange(node)
    else node.querySelectorAll('input[type=range]').forEach(paintRange)
  }
}).observe(document.body,{childList:true,subtree:true})
