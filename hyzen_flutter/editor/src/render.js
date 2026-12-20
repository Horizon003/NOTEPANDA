import {polygon} from './polygon.js'
import { spanGrid, fractions } from './table-spans.js'
import { $, el, esc } from './ui.js'
import { richHTML, hydrateImages } from './rich.js'
import { wordMargins, slideSize, wordSize, GAP } from './model.js'

export function position(node, o, offset = 0) {
  Object.assign(node.style, {
    left: o.x + 'px',
    top: o.y + offset + 'px',
    width: o.w + 'px',
    height: o.h + 'px',
    transform: 'rotate(' + o.angle + 'deg)',
    opacity: o.opacity,
  })
}
export function applyText(node, o) {
  Object.assign(node.style, {
    fontFamily: o.family,
    fontSize: o.fontSize + 'px',
    fontWeight: o.bold ? 700 : 400,
    color: o.color,
    lineHeight: o.lineHeight,
    letterSpacing: (o.tracking || 0) + 'px',
    textAlign: o.align,
  })
}
export function drawObject(o, assets, offset = 0) {
  const node = el('div', 'object ' + o.type)
  node.dataset.id = o.id
  if(o.hidden)node.style.display='none'
  if(o.locked)node.style.pointerEvents='none'
  position(node, o, offset)
  if (o.type === 'text') {
    applyText(node, o)
    const content = el('div', 'rich', node)
    content.innerHTML = richHTML(o.doc)
    hydrateImages(content, assets)
  } else if (o.type === 'image') {
    const image = el('img', '', node)
    image.src = assets[o.asset]
    image.alt = o.alt || 'Image'
    image.draggable = false
    const [x, y, w, h] = o.crop
    Object.assign(image.style, {
      width: 100 / w + '%',
      height: 100 / h + '%',
      left: (-x / w) * 100 + '%',
      top: (-y / h) * 100 + '%',
    })
  } else if (o.type === 'shape') {
    if (['line', 'arrow'].includes(o.style)) {
      const line = el('div', 'rule', node)
      line.style.height = (o.strokeWidth || 4) + 'px'
      line.style.background = o.fill
      if (o.style === 'arrow') {
        const point = el('div', 'arrowhead', node)
        point.style.borderLeftColor = o.fill
      }
    } else if (['star', 'diamond', 'heart','polygon'].includes(o.style)) {
      const paths = {
        star: 'M50 3 62 36 98 37 70 59 79 95 50 75 20 95 30 59 2 37 38 36Z',
        heart: 'M50 94 12 55 C-15 23 19 -10 50 18 C81 -10 115 23 88 55Z',
        diamond: 'M50 2 98 50 50 98 2 50Z',
      }
      const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
      const p = document.createElementNS(svg.namespaceURI, 'path')
      svg.setAttribute('viewBox', '0 0 100 100')
      svg.setAttribute('preserveAspectRatio', 'none')
      svg.setAttribute('width', '100%')
      svg.setAttribute('height', '100%')
      p.setAttribute('d', o.style==='polygon'
        ? polygon(o).map(([a,b,c],i)=>(i?'L':'M')+a+' Q'+b+' '+c).join(' ')+'Z'
        : paths[o.style])
      p.setAttribute('fill', o.fill)
      p.setAttribute('stroke', o.stroke)
      p.setAttribute('stroke-width', (o.strokeWidth * 100) / o.w)
      svg.append(p)
      node.append(svg)
    } else {
      node.style.background = o.gradient
        ? `linear-gradient(${o.gradient.angle + 90}deg, ${o.fill}, ${o.gradient.end})`
        : o.fill
      node.style.border = o.strokeWidth + 'px solid ' + o.stroke
      if (o.shadow) node.style.boxShadow = '0 ' + o.shadow + 'px 0 rgba(0,0,0,0.25)'
      if (o.style === 'ellipse') node.style.borderRadius = '50%'
      if (o.style === 'round' || o.radius)
        node.style.borderRadius = Math.min(o.w, o.h) * (o.radius ?? 16) / 100 + 'px'
    }
  } else if (o.type === 'chart') {
    const ceiling = Math.max(1, ...o.values)
    for (const [i, label] of o.labels.entries()) {
      const column = el('div', 'bar-group', node)
      const area = el('div', 'bar-track', column)
      const bar = el('div', 'bar', area)
      bar.style.background = o.fill
      bar.style.height = (o.values[i] / ceiling) * 100 + '%'
      el('span', '', bar, String(o.values[i]))
      el('div', 'bar-label', column, label)
    }
    node.style.fontSize = Math.min(24, o.w / (o.labels.length * 4.8), o.h * 0.12) + 'px'
  } else if (o.type === 'table') {
    const table = el('table', '', node)
    const spans = spanGrid(o)
    const cols = el('colgroup', '', table)
    for (const f of fractions(o)) el('col', '', cols).style.width = f * 100 + '%'
    table.style.fontSize = o.fontSize + 'px'
    for (const [r, row] of o.rows.entries()) {
      const tr = el('tr', '', table)
      if (o.rowHeights) {
        tr.style.height = o.rowHeights[r] + 'px'
        table.style.fontFamily = 'Arial'
      }
      for (const [c, value] of row.entries()) {
        const m = spans[r][c]
        if (m && (m[0] !== r || m[1] !== c)) continue
        const cell = el(r ? 'td' : 'th', '', tr, value)
        if (m) {
          cell.rowSpan = m[2]
          cell.colSpan = m[3]
        }
        cell.style.background = r ? o.fill : o.header
        cell.style.borderColor = o.border
      }
    }
  }
  return node
}

export function slideSurface(slide, model) {
  const node = el('div', 'slide paper')
  const [w, h] = slideSize(model.ratio)
  Object.assign(node.style, { width: w + 'px', height: h + 'px', backgroundColor: slide.bg })
  if (slide.image) node.style.backgroundImage = 'url("' + model.assets[slide.image] + '")'
  for (const o of slide.objects) node.append(drawObject(o, model.assets))
  return node
}
export function wordCover(model) {
  const page = model.page
  const [w, h] = wordSize(page)
  const m = wordMargins(page)
  const node = el('div', 'paper word-page')
  Object.assign(node.style, {
    width: w + 'px',
    height: h + 'px',
    backgroundColor: page.background,
    padding: [m.top, m.right, m.bottom, m.left].map((n) => n + 'px').join(' '),
  })
  if (page.header) node.style.paddingTop = Math.max(14, m.top - 36) + 'px'
  el('div', 'preview-header', node, page.header)
  const content = el('div', 'rich', node)
  content.innerHTML = richHTML(model.doc)
  hydrateImages(content, model.assets)
  for (const o of model.objects) if (!o.page) node.append(drawObject(o, model.assets))
  const footer = el('div', 'preview-footer', node)
  footer.style.left = m.left + 'px'
  footer.style.right = m.right + 'px'
  footer.style.bottom = Math.max(14, m.bottom - 36) + 'px'
  el('span', '', footer, page.footer)
  if (page.numbers) el('span', '', footer, '1')
  return node
}
export function scaledPreview(host, model, index = 0) {
  const word = model.kind === 'word'
  const [w, h] = word ? wordSize(model.page) : slideSize(model.ratio)
  const surface = word ? wordCover(model) : slideSurface(model.slides[index], model)
  host.style.aspectRatio = w + ' / ' + h
  host.replaceChildren(surface)
  surface.setAttribute('aria-hidden', 'true')
  const fit = () => {
    surface.style.transform = 'scale(' + host.clientWidth / w + ')'
  }
  const observer = new ResizeObserver(fit)
  observer.observe(host)
  fit()
  return () => observer.disconnect()
}
