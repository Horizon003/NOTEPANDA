import {polygon} from './polygon.js'
import {pathOf} from './hierarchy.js'
import { spanGrid, fractions } from './table-spans.js'
import { writeTiming } from './slide-timing.js'
import pptxgen from 'pptxgenjs'
import JSZip from 'jszip'
import { croppedSource, decodeImage } from './bitmap.js'
import { hex, pt, clean, inlineValues } from './office-common.js'

const inch = (px) => px / 96
const emu = (px) => String(Math.round(px * 9525))
const angle = (o) => ((o.angle % 360) + 360) % 360
const transparency = (o) => Math.round(100 - o.opacity * 100)
const location = (o) => ({ x: inch(o.x), y: inch(o.y), w: inch(o.w), h: inch(o.h) })
const nsP = 'http://schemas.openxmlformats.org/presentationml/2006/main'
const nsA = 'http://schemas.openxmlformats.org/drawingml/2006/main'
function textRuns(o) {
  const runs = []
  function paragraph(node, list, level) {
    const a = node.attrs || {},
      content = node.content || []
    const base = {
      family: a.font || o.family,
      fontSize: a.size || o.fontSize,
      color: a.ink || o.color,
      bold: o.bold || node.type === 'heading',
    }
    const props = {
      align: a.textAlign || o.align,
      paraSpaceBefore: pt(a.before || 0),
      paraSpaceAfter: pt(a.after || 0),
      lineSpacing: pt((a.spacing || o.lineHeight) * base.fontSize),
      ...(list
        ? { bullet: { type: list, indent: pt(base.fontSize) }, indentLevel: Math.min(level, 8) }
        : {}),
    }
    if (!content.length) runs.push({ text: '', options: { ...props, breakLine: true } })
    for (const [i, n] of content.entries()) {
      const v = inlineValues(n, base)
      runs.push({
        text: clean(n.text),
        options: {
          ...props,
          color: v.color,
          fontFace: v.font,
          fontSize: v.size,
          charSpacing: pt(o.tracking || 0),
          bold: v.bold,
          italic: v.italic,
          underline: v.underline ? { style: 'sng' } : undefined,
          strike: v.strike ? 'sngStrike' : undefined,
          superscript: v.super,
          subscript: v.sub,
          highlight: v.highlight || undefined,
          transparency: transparency(o),
          hyperlink: v.href ? { url: v.href } : undefined,
          breakLine: i === content.length - 1 || n.type === 'hardBreak',
        },
      })
    }
  }
  function walk(nodes, list = null, level = 0) {
    for (const n of nodes || []) {
      if (n.type === 'paragraph' || n.type === 'heading') paragraph(n, list, level)
      else if (n.type === 'bulletList' || n.type === 'orderedList') {
        walk(n.content, n.type === 'bulletList' ? 'bullet' : 'number', list ? level + 1 : level)
      } else if (n.content) walk(n.content, list, level)
    }
  }
  walk(o.doc.content)
  if (runs.length) runs[runs.length - 1].options.breakLine = false
  return runs
}
async function background(data, w, h) {
  const img = await decodeImage(data)
  const scale = Math.max(w / img.naturalWidth, h / img.naturalHeight)
  const a = w / (img.naturalWidth * scale),
    b = h / (img.naturalHeight * scale)
  return croppedSource(data, [(1 - a) / 2, (1 - b) / 2, a, b])
}
async function addObject(pptx, slide, o, index, model) {
  const frame = { ...location(o), objectName: o.type + ' ' + (index + 1) }
  const opts = { ...frame, rotate: angle(o), transparency: transparency(o) }
  if (o.type === 'text') {
    slide.addText(textRuns(o), {
      ...opts,
      margin: 0,
      isTextBox: true,
      align: o.align,
      valign: 'top',
      lineSpacing: pt(o.fontSize * o.lineHeight),
      paraSpaceAfter: 0,
      paraSpaceBefore: 0,
      fontFace: o.family,
      fontSize: pt(o.fontSize),
      bold: o.bold,
      color: hex(o.color),
      wrap: true,
    })
  } else if (o.type === 'image') {
    slide.addImage({
      ...opts,
      altText: o.alt || 'Image',
      data: await croppedSource(model.assets[o.asset], o.crop),
    })
  } else if (o.type === 'shape') {
    const rule = o.style === 'line' || o.style === 'arrow'
    const type = { polygon:'rect', round: 'roundRect', arrow: 'line', star: 'star5' }[o.style] || o.style
    slide.addShape(type, {
      ...opts,
      ...(o.shadow ? {shadow: {type: 'outer', opacity: 0.25, color: '000000',
        angle: 90, blur: 0, offset: pt(o.shadow)}} : {}),
      ...(rule ? { y: inch(o.y + o.h / 2), h: 0 } : {}),
      fill: rule ? { transparency: 100 } : { color: hex(o.fill), transparency: transparency(o) },
      line: {
        color: hex(rule ? o.fill : o.stroke),
        width: pt(o.strokeWidth || (rule ? 4 : 0)),
        transparency: rule || o.strokeWidth ? transparency(o) : 100,
        endArrowType: o.style === 'arrow' ? 'triangle' : undefined,
      },
    })
  } else if (o.type === 'table') {
    const rows = o.rows.map((row, r) =>
      row.map((cell) => ({
        text: clean(cell),
        options: {
          bold: r === 0,
          color: r ? '242431' : 'FFFFFF',
          fill: { color: hex(r ? o.fill : o.header), transparency: transparency(o) },
        },
      })),
    )
    slide.addTable(rows, {
      ...frame,
      autoPage: false,
      margin: [0.0625, 0.125, 0.0625, 0.125],
      rowH: o.rowHeights ? o.rowHeights.map(inch) : frame.h / o.rows.length,
      colW: fractions(o).map((n) => frame.w * n),
      border: { type: 'solid', pt: 0.75, color: hex(o.border) },
      valign: 'middle',
      fontSize: pt(o.fontSize),
      fontFace: 'Arial',
    })
  } else if (o.type === 'chart') {
    const size = pt(Math.min(24, o.w / (o.labels.length * 4.8), o.h * 0.12))
    slide.addChart(
      pptx.ChartType.bar,
      [{ name: 'Values', labels: o.labels.map(clean), values: o.values }],
      {
        ...frame,
        barDir: 'col',
        barGrouping: 'clustered',
        chartColors: [hex(o.fill)],
        showValue: true,
        showLegend: false,
        showTitle: false,
        showCatName: false,
        showCatNameOnLegendKey: false,
        dataLabelPosition: 'outEnd',
        dataLabelColor: '21212D',
        dataLabelFormatCode: 'General',
        dataLabelFormatBold: false,
        dataLabelFormatFontSize: size,
        dataLabelFormatFontFace: 'Arial',
        catAxisLabelFontSize: size,
        catAxisLabelColor: '21212D',
        catAxisLabelFontFace: 'Arial',
        catAxisLineShow: false,
        valAxisHidden: true,
        valAxisMinVal: 0,
        catAxisMajorTickMark: 'none',
        valGridLine: { style: 'none' },
        catAxisLabelPos: 'low',
      },
    )
  } else throw Error('Unsupported element type.')
}
function xmlNode(doc, parent, name, attrs = {}) {
  const node = doc.createElementNS(name.startsWith('a:') ? nsA : nsP, name)
  for (const [key, v] of Object.entries(attrs)) node.setAttribute(key, String(v))
  parent.append(node)
  return node
}
function group(doc, tree, nodes, objects, id, rotate = 0) {
  const x = Math.min(...objects.map((o) => o.x)),
    y = Math.min(...objects.map((o) => o.y))
  const w = Math.max(...objects.map((o) => o.x + o.w)) - x
  const h = Math.max(...objects.map((o) => o.y + o.h)) - y
  const grp = doc.createElementNS(nsP, 'p:grpSp')
  tree.insertBefore(grp, nodes.at(-1))
  const nv = xmlNode(doc, grp, 'p:nvGrpSpPr')
  xmlNode(doc, nv, 'p:cNvPr', { id, name: 'Group ' + id })
  xmlNode(doc, nv, 'p:cNvGrpSpPr')
  xmlNode(doc, nv, 'p:nvPr')
  const transform = xmlNode(
    doc,
    xmlNode(doc, grp, 'p:grpSpPr'),
    'a:xfrm',
    rotate ? { rot: Math.round(rotate * 60000) } : {},
  )
  for (const [name, attrs] of [
    ['off', { x: emu(x), y: emu(y) }],
    ['ext', { cx: emu(w), cy: emu(h) }],
    ['chOff', { x: emu(x), y: emu(y) }],
    ['chExt', { cx: emu(w), cy: emu(h) }],
  ]) {
    xmlNode(doc, transform, 'a:' + name, attrs)
  }
  for (const node of nodes) grp.append(node)
  return grp
}
// PptxGenJS writes native shapes, editable tables and chart workbooks. The
// drawing tree also carries logical groups and the supported slide transition.
async function finishSlide(zip, index, slide, height) {
  const path = 'ppt/slides/slide' + (index + 1) + '.xml'
  const xml = await zip.file(path).async('string')
  const doc = new DOMParser().parseFromString(xml, 'application/xml')
  const root = doc.documentElement,
    tree = doc.getElementsByTagNameNS(nsP, 'spTree')[0]
  if (!tree || doc.querySelector('parsererror'))
    throw Error('Presentation markup could not be verified.')
  const nodes = Array.from(tree.children).filter((n) =>
    ['sp', 'pic', 'graphicFrame', 'cxnSp'].includes(n.localName),
  )
  if (nodes.length !== slide.objects.length)
    throw Error('Check the elements on slide ' + (index + 1) + '.')
  // PptxGenJS repeats paragraph properties between differently styled
  // runs. DrawingML allows just one pPr before the first run.
  for(const paragraph of doc.getElementsByTagNameNS(nsA,'p')){
    const properties=Array.from(paragraph.children).filter(n=>n.localName==='pPr')
    if(properties.length){
      paragraph.prepend(properties[0])
      for(const extra of properties.slice(1))extra.remove()
    }
  }
  const groups = new Map()
  let id = 10000 + nodes.length
  for (const [i, o] of slide.objects.entries()) {
    if (o.type === 'shape' && (o.style==='polygon'||o.gradient || o.radius !== undefined)) {
      const properties = nodes[i].getElementsByTagNameNS(nsP, 'spPr')[0]
      if (o.gradient) {
        const solid = Array.from(properties.children).find(node => node.localName === 'solidFill')
        const gradient = xmlNode(doc, properties, 'a:gradFill')
        const stops = xmlNode(doc, gradient, 'a:gsLst')
        for (const [pos, value] of [[0, o.fill], [100000, o.gradient.end]]) {
          const stop = xmlNode(doc, stops, 'a:gs', {pos})
          const color = xmlNode(doc, stop, 'a:srgbClr', {val: hex(value)})
          xmlNode(doc, color, 'a:alpha', {val: Math.round(o.opacity * 100000)})
        }
        xmlNode(doc, gradient, 'a:lin', {ang: Math.round(o.gradient.angle * 60000), scaled: 0})
        solid.replaceWith(gradient)
      }
      if(o.style==='polygon'){
        const geometry=properties.getElementsByTagNameNS(nsA,'prstGeom')[0]
        const custom=xmlNode(doc,properties,'a:custGeom')
        geometry.replaceWith(custom)
        for(const name of ['avLst','gdLst','ahLst','cxnLst'])xmlNode(doc,custom,'a:'+name)
        xmlNode(doc,custom,'a:rect',{l:'l',t:'t',r:'r',b:'b'})
        const path=xmlNode(doc,xmlNode(doc,custom,'a:pathLst'),'a:path',{w:100000,h:100000})
        const point=(parent,[x,y])=>xmlNode(doc,parent,'a:pt',{x:Math.round(x*1000),y:Math.round(y*1000)})
        polygon(o).forEach(([a,b,c],index)=>{
          point(xmlNode(doc,path,index?'a:lnTo':'a:moveTo'),a)
          const curve=xmlNode(doc,path,'a:quadBezTo')
          point(curve,b)
          point(curve,c)
        })
        xmlNode(doc,path,'a:close')
      }else if (o.radius !== undefined && o.style !== 'ellipse') {
        const geometry = properties.getElementsByTagNameNS(nsA, 'prstGeom')[0]
        geometry.setAttribute('prst', 'roundRect')
        const adjustments = geometry.getElementsByTagNameNS(nsA, 'avLst')[0]
        adjustments.replaceChildren()
        xmlNode(doc, adjustments, 'a:gd', {name: 'adj', fmla: 'val ' + Math.round(o.radius * 1000)})
      }
    }
    if (o.type === 'table' && o.merges?.length) {
      const trs = nodes[i].getElementsByTagNameNS(nsA, 'tr')
      spanGrid(o).forEach((row, r) =>
        row.forEach((m, c) => {
          if (!m) return
          const tc = trs[r].getElementsByTagNameNS(nsA, 'tc')[c]
          const [y, x, h, w] = m
          if (c !== x) tc.setAttribute('hMerge', '1')
          else if (w > 1) tc.setAttribute('gridSpan', String(w))
          if (r !== y) tc.setAttribute('vMerge', '1')
          else if (h > 1) tc.setAttribute('rowSpan', String(h))
        }),
      )
    }
    for(const [depth,key] of pathOf(o).entries()){
      if(!groups.has(key))groups.set(key,{depth,indices:[]})
      groups.get(key).indices.push(i)
    }
    if (o.angle && ['chart', 'table'].includes(o.type))
      nodes[i] = group(doc, tree, [nodes[i]], [o], id++, angle(o))
  }
  // Nest inner groups first. Retain references to the original shape IDs for timing.
  const roots=nodes.slice()
  for(const {indices} of [...groups.values()].sort((a,b)=>b.depth-a.depth)){
    const children=[...new Set(indices.map(i=>roots[i]))]
    if(children.length<2)continue
    const parent=group(doc,tree,children,indices.map(i=>slide.objects[i]),id++)
    for(const i of indices)roots[i]=parent
  }
  if (slide.transition === 'push' || slide.transition === 'fade') {
    const transition = xmlNode(doc, root, 'p:transition', { spd: 'fast' })
    xmlNode(
      doc,
      transition,
      'p:' + slide.transition,
      slide.transition === 'push' ? { dir: 'l' } : {},
    )
    const after = Array.from(root.children).find((n) => ['timing', 'extLst'].includes(n.localName))
    if (after) root.insertBefore(transition, after)
  }
  writeTiming(doc, slide, nodes, height, xmlNode)
  zip.file(
    path,
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      new XMLSerializer().serializeToString(root),
  )
}
// A minimal Excel sheet may omit all style indices. Supply the conventional
// Normal entry so chart data opens without worksheet readers inventing a
// default style. Keep any worksheet that already has cell formats intact.
async function finishChartSheets(zip) {
  for (const entry of zip.file(/^ppt\/embeddings\/[^/]+\.xlsx$/)) {
    const sheet = await JSZip.loadAsync(await entry.async('uint8array'))
    const styles = sheet.file('xl/styles.xml')
    if (!styles) continue
    const doc = new DOMParser().parseFromString(await styles.async('string'), 'application/xml')
    const root = doc.documentElement
    if (root.localName !== 'styleSheet') throw Error('The chart workbook could not be read.')
    if (
      Array.from(root.children).some((el) =>
        ['cellStyleXfs', 'cellXfs', 'cellStyles'].includes(el.localName),
      )
    )
      continue
    const reference = Array.from(root.children).find((el) =>
      ['dxfs', 'tableStyles', 'colors', 'extLst'].includes(el.localName),
    )
    const style = (list, name, attrs) => {
      const group = doc.createElementNS(root.namespaceURI, list)
      const value = doc.createElementNS(root.namespaceURI, name)
      group.setAttribute('count', '1')
      for (const [key, attr] of Object.entries(attrs)) value.setAttribute(key, attr)
      group.append(value)
      root.insertBefore(group, reference || null)
    }
    const defaults = { numFmtId: 0, fontId: 0, fillId: 0, borderId: 0 }
    style('cellStyleXfs', 'xf', defaults)
    style('cellXfs', 'xf', { ...defaults, xfId: 0 })
    style('cellStyles', 'cellStyle', { name: 'Normal', xfId: 0, builtinId: 0 })
    sheet.file(styles.name, new XMLSerializer().serializeToString(doc))
    zip.file(entry.name, await sheet.generateAsync({ type: 'uint8array', compression: 'DEFLATE' }))
  }
}

// PptxGenJS 4 emits two extra schema violations for native PowerPoint
// readers: notes master order, and a third (3-D-only) axis on 2-D charts.
// Normalize the related XML parts, keeping all relationships and data.
async function finishPresentation(zip) {
  const nsC = 'http://schemas.openxmlformats.org/drawingml/2006/chart'
  const parse = async (path) => {
    const doc = new DOMParser().parseFromString(
      await zip.file(path).async('string'),
      'application/xml',
    )
    if (doc.querySelector('parsererror')) throw Error('The presentation could not be written.')
    return doc
  }
  const path = 'ppt/presentation.xml'
  const main = await parse(path)
  const notes = main.getElementsByTagNameNS(nsP, 'notesMasterIdLst')[0]
  const slides = main.getElementsByTagNameNS(nsP, 'sldIdLst')[0]
  if (notes && slides) {
    main.documentElement.insertBefore(notes, slides)
    zip.file(path, new XMLSerializer().serializeToString(main))
  }
  for (const entry of zip.file(/^ppt\/charts\/chart\d+\.xml$/)) {
    const chart = await parse(entry.name)
    for (const plot of chart.getElementsByTagNameNS(nsC, 'plotArea')) {
      const axes = new Set()
      for (const axis of plot.children) {
        if (['catAx', 'dateAx', 'valAx'].includes(axis.localName)) {
          axes.add(axis.getElementsByTagNameNS(nsC, 'axId')[0]?.getAttribute('val'))
        }
      }
      for (const bars of plot.getElementsByTagNameNS(nsC, 'barChart')) {
        for (const id of Array.from(bars.getElementsByTagNameNS(nsC, 'axId'))) {
          if (!axes.has(id.getAttribute('val'))) id.remove()
        }
        if (bars.getElementsByTagNameNS(nsC, 'axId').length !== 2)
          throw Error('Check the chart axes before export.')
      }
    }
    zip.file(entry.name, new XMLSerializer().serializeToString(chart))
  }
}
async function write(session, progress) {
  const model = session.model
  const [w, h] = session.size
  const deck = new pptxgen()
  deck.defineLayout({ name: 'Note Panda', width: inch(w), height: inch(h) })
  deck.layout = 'Note Panda'
  deck.title = session.title
  deck.author = 'Note Panda'
  deck.company = 'Note Panda'
  deck.subject = session.title
  for (const [i, source] of model.slides.entries()) {
    progress('Preparing slide ' + (i + 1) + ' of ' + model.slides.length + '…')
    const slide = deck.addSlide()
    slide.background = source.image
      ? { data: await background(model.assets[source.image], w, h) }
      : { color: hex(source.bg, 'FFFFFF') }
    if (source.notes) slide.addNotes(clean(source.notes))
    for (const [j, o] of source.objects.entries()) await addObject(deck, slide, o, j, model)
    await new Promise((resolve) => requestAnimationFrame(resolve))
  }
  progress('Writing PowerPoint file…')
  const archive = await JSZip.loadAsync(await deck.write({ outputType: 'arraybuffer' }))
  await finishPresentation(archive)
  await finishChartSheets(archive)
  for (const [index, slide] of model.slides.entries()) await finishSlide(archive, index, slide, h)
  return archive.generateAsync({
    type: 'blob',
    compression: 'DEFLATE',
    mimeType: 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  })
}
window.pandaWriters ??= {}
window.pandaWriters.slides = { write }
