import {pathOf,reorderBlock,block} from './hierarchy.js'
import { button, dialog, el } from './ui.js'
import { drawObject } from './render.js'

// Test projections on both rectangles' rotated axes.
function intersects(a, b) {
  const axes = (o) => {
    const r = (o.angle * Math.PI) / 180
    return [
      [Math.cos(r), Math.sin(r)],
      [-Math.sin(r), Math.cos(r)],
    ]
  }
  const dot = ([x, y], [u, v]) => x * u + y * v
  const span = (o, n) =>
    axes(o).reduce((sum, v, i) => sum + (Math.abs(dot(v, n)) * (i ? o.h : o.w)) / 2, 0)
  const delta = [a.x + a.w / 2 - b.x - b.w / 2, a.y + a.h / 2 - b.y - b.h / 2]
  return (
    a.page === b.page &&
    [...axes(a), ...axes(b)].every((n) => Math.abs(dot(delta, n)) <= span(a, n) + span(b, n))
  )
}

export function layers(s, labels,focusGroup) {
  return dialog('Layers', (body, done) => {
    const tabs = el('div', 'layer-tabs', body)
    const list = el('div', 'layer-list', body)
    let overlap = false
    const all = button('All', () => render(false))
    const related = button('Overlapping', () => render(true))
    related.disabled = !s.activeObjects.length
    tabs.append(all, related)
    const collapsed=new Set()
    const selected=new Set(s.selected)
    let picking=false
    const pick=button('Select',()=>{
      if(picking&&selected.size)return done([...selected])
      picking=!picking
      render(overlap)
    })
    if(!s.word)tabs.append(pick)
    function toggle(items,key){
      const set=!items.every(o=>o[key])
      s.edit(()=>{for(const o of items)o[key]=set})
      if(set){
        for(const o of items)selected.delete(o.id)
        s.select(s.selected.filter(id=>!items.some(o=>o.id===id)))
      }
      render(overlap)
    }
    function actions(row,items){
      if(s.word)return
      const locked=items.every(o=>o.locked),hidden=items.every(o=>o.hidden)
      row.append(button(hidden?'Show layer':'Hide layer',()=>toggle(items,'hidden'),hidden?'hidden':'eye'),
        button(locked?'Unlock layer':'Lock layer',()=>toggle(items,'locked'),locked?'lock':'unlock'))
    }
    function reorder(o, to) {
      const from = s.objects.indexOf(o)
      if (from === to || to < 0 || to >= s.objects.length) return
      s.edit(()=>reorderBlock(s.objects,o,s.objects[to]))
      render(overlap)
    }
    function render(filter) {
      overlap = filter
      all.setAttribute('aria-pressed', String(!filter))
      related.setAttribute('aria-pressed', String(filter))
      pick.textContent=picking?(selected.size?'Done ('+selected.size+')':'Cancel'):'Select'
      pick.setAttribute('aria-label',pick.textContent)
      list.replaceChildren()
      const rendered=new Set()
      for (const o of [...s.objects].reverse()) {
        if (filter && !s.activeObjects.some((a) => intersects(a, o))) continue
        if(focusGroup&&o.group!==focusGroup)continue
        const path=pathOf(o)
        let skip=false
        for(const [depth,key] of path.entries()){
          if(!rendered.has(key)){
            rendered.add(key)
            const items=block(s.objects,o,depth)
            const head=el('div','layer-group',list)
            head.style.paddingLeft=Math.min(depth,3)*8+'px'
            const expand=button('Group · '+items.length,()=>{
              if(collapsed.has(key))collapsed.delete(key)
              else collapsed.add(key)
              render(filter)
            },collapsed.has(key)?'next':'down','layer-select',true)
            expand.setAttribute('aria-expanded',String(!collapsed.has(key)))
            const choose=button('Select group',()=>done(items.map(i=>i.id)),'group')
            choose.disabled=items.some(i=>i.hidden||i.locked)
            head.append(expand,choose)
            actions(head,items)
          }
          if(collapsed.has(key)){skip=true;break}
        }
        if(skip)continue
        const row = el('div', 'layer-row', list)
        row.style.paddingLeft=Math.min(path.length,3)*6+'px'
        const i = s.objects.indexOf(o)
        row.dataset.index = i
        const thumb = drawObject({ ...o, x: 0, y: 0,hidden:false }, s.model.assets)
        const title = o.alt || thumb.textContent.trim().slice(0, 48) || labels[o.type]
        const select = button(title, () => {
          if(!picking)return done(path.length?[o.id]:o.id)
          const items=block(s.objects,o)
          if(items.some(i=>i.locked||i.hidden))return
          const remove=items.every(i=>selected.has(i.id))
          for(const item of items)if(remove)selected.delete(item.id);else selected.add(item.id)
          render(filter)
        }, '', 'layer-select', true)
        select.disabled=o.locked||o.hidden
        select.setAttribute('aria-pressed', String(selected.has(o.id)))
        const preview = el('div', 'layer-thumb')
        preview.append(thumb)
        select.prepend(preview)
        thumb.style.transformOrigin = 'top left'
        thumb.style.transform =
          'translate(20px,20px) scale(' +
          36 / Math.hypot(o.w, o.h) +
          ') rotate(' +
          o.angle +
          'deg) translate(-50%,-50%)'
        const up = button('Bring forward', () => reorder(o, i + 1), 'up')
        const down = button('Send backward', () => reorder(o, i - 1), 'down')
        up.disabled = i === s.objects.length - 1
        down.disabled = i === 0
        const grip = el('div', 'layer-grip', row, '⠿')
        grip.setAttribute('aria-hidden', 'true')
        row.append(select)
        actions(row,[o])
        up.disabled ||= !!o.locked
        down.disabled ||= !!o.locked
        row.append(up,down)
        if(o.locked){grip.style.opacity='.25';continue}
        let target
        const clear = () => {
          target?.classList.remove('insert-layer')
          target = null
        }
        grip.onpointerdown = (e) => {
          grip.setPointerCapture(e.pointerId)
          e.preventDefault()
        }
        grip.onpointermove = (e) => {
          if (!grip.hasPointerCapture(e.pointerId)) return
          clear()
          const bounds = body.getBoundingClientRect()
          body.scrollTop +=
            e.clientY > bounds.bottom - 36 ? 12 : e.clientY < bounds.top + 36 ? -12 : 0
          target = document.elementFromPoint(e.clientX, e.clientY)?.closest('.layer-row')
          target?.classList.add('insert-layer')
        }
        grip.onpointercancel = clear
        grip.onpointerup = () => {
          if (target) reorder(o, Number(target.dataset.index))
          clear()
        }
      }
    }
    render(false)
  })
}
