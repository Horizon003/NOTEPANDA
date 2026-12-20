import * as D from 'docx'
import { ShapeRun } from 'docx/shapes'
import { contentWidth, wordMargins, PAGE_SIZES, clamp } from './model.js'
import { croppedSource } from './bitmap.js'
import { hex, clean, inlineValues, imageBytes } from './office-common.js'

const twips = (value) => Math.round(value * 15)
const emu = (value) => Math.round(value * 9525)
const half = (value) => Math.max(2, Math.round(value * 1.5))
const align = (key) =>
  ({ left: 'left', right: 'right', center: 'center', justify: 'both' })[key] || 'left'
const line = (color, size = 6) => ({ color: hex(color, 'B9B7C1'), size, style: D.BorderStyle.SINGLE })
const shading = (value) => ({ fill: hex(value), type: D.ShadingType.CLEAR, color: 'auto' })
const edges = (v) => ({ top: v, right: v, bottom: v, left: v })
const transform = (o) => ({ width: o.w, height: o.h, rotation: o.angle || 0 })
const floating = (o, i) => ({
  horizontalPosition: { relative: D.HorizontalPositionRelativeFrom.PAGE, offset: emu(o.x) },
  verticalPosition: { relative: D.VerticalPositionRelativeFrom.PAGE, offset: emu(o.y) },
  allowOverlap: true,
  layoutInCell: false,
  behindDocument: false,
  zIndex: i + 1,
  wrap: { type: D.TextWrappingType.NONE },
})
function picture(data, transformation, position, description) {
  return new D.ImageRun({
    type: data.startsWith('data:image/jpeg') ? 'jpg' : 'png',
    data: imageBytes(data),
    transformation,
    floating: position,
    altText: { name: 'Picture', description: description || 'Image', title: description || 'Image' },
  })
}
function pictureInText(node, model) {
  const { asset, width, height, wrap } = node.attrs
  return picture(
    model.assets[asset],
    { width, height },
    wrap === 'inline'
      ? undefined
      : {
          horizontalPosition: {
            relative: D.HorizontalPositionRelativeFrom.MARGIN,
            align: wrap === 'left' ? D.HorizontalPositionAlign.LEFT : D.HorizontalPositionAlign.RIGHT,
          },
          verticalPosition: { relative: D.VerticalPositionRelativeFrom.PARAGRAPH, offset: 0 },
          wrap: {
            type: D.TextWrappingType.SQUARE,
            side: wrap === 'left' ? D.TextWrappingSide.RIGHT : D.TextWrappingSide.LEFT,
            margins: edges(emu(9)),
          },
        },
  )
}
function startsRightToLeft(text) {
  const first = text?.match(/\p{Letter}/u)?.[0]
  return !!first && /[\p{Script=Arabic}\p{Script=Hebrew}]/u.test(first)
}

function wordRun(node, base, model) {
  if (node.type === 'flowImage') return pictureInText(node, model)
  if (node.type === 'hardBreak') return new D.TextRun({ break: 1 })
  const v = inlineValues(node, base)
  const run = new D.TextRun({
    text: clean(node.text),
    rightToLeft: startsRightToLeft(node.text) || undefined,
    characterSpacing: base.tracking ? twips(base.tracking) : undefined,
    font: v.font,
    bold: v.bold,
    boldComplexScript: v.bold,
    italics: v.italic,
    italicsComplexScript: v.italic,
    color: v.href ? '354BB3' : v.color,
    underline: v.underline ? { type: D.UnderlineType.SINGLE } : undefined,
    strike: v.strike,
    size: Math.round(v.size * 2),
    sizeComplexScript: Math.round(v.size * 2),
    subScript: v.sub,
    superScript: v.super,
    shading: v.highlight ? shading(v.highlight) : undefined,
  })
  return v.href ? new D.ExternalHyperlink({ link: v.href, children: [run] }) : run
}
function paragraph(node, ctx, options = {}) {
  const a = node.attrs || {},
    heading = node.type === 'heading',
    level = heading ? a.level : 0,
    box = options.box
  const role = a.role,
    cell = options.cell
  const base = {
    fontSize: a.size || box?.fontSize || [16, 36, 25, 20][level],
    tracking: box?.tracking,
    family: a.font || box?.family || 'Arial',
    bold: heading || box?.bold || options.header,
    color: a.ink || box?.color || '#242431',
  }
  const style =
    role === 'title'
      ? D.HeadingLevel.TITLE
      : role === 'subtitle'
        ? 'Subtitle'
        : heading
          ? D.HeadingLevel['HEADING_' + level]
          : role?.startsWith('custom')
            ? role
            : undefined
  const before = a.before ?? (level > 1 ? 16 : 0),
    after = a.after ?? (cell || box ? 0 : heading ? 10 : 12)
  const spacing = a.spacing || box?.lineHeight || (heading ? 1.16 : 1.35)
  const rtl = startsRightToLeft((node.content || []).map(item => item.text || '').join(''))
  const runs = (node.content || []).map((item) => wordRun(item, base, ctx.model))
  return new D.Paragraph({
    style,
    children: [...(options.anchors || []), ...runs],
    bidirectional: rtl || undefined,
    alignment: align(a.textAlign || cell?.align || box?.align || (rtl ? 'right' : 'left')),
    spacing: {
      before: twips(before),
      after: twips(after),
      line: Math.round(spacing * 215),
      lineRule: D.LineRuleType.AUTO,
    },
    indent: a.indent ? { left: twips(a.indent) } : undefined,
    numbering: options.list,
    keepNext: heading,
    keepLines: false,
    widowControl: false,
  })
}
function table(node, ctx) {
  const cells = node.content || []
  const cols = Math.max(
    1,
    ...cells.map((row) => row.content.reduce((n, c) => n + (c.attrs?.colspan || 1), 0)),
  )
  const width = ctx.contentWidth
  const widths = Array(cols).fill(0)
  for (const row of cells) {
    let col = 0
    for (const cell of row.content) {
      const attrs = cell.attrs || {}
      if (attrs.colwidth)
        for (const [i, px] of attrs.colwidth.entries()) if (px && col + i < cols) widths[col + i] = px
      col += attrs.colspan || 1
    }
  }
  const available = width - widths.reduce((n, px) => n + px, 0)
  const remaining = widths.filter((v) => !v).length
  const sizes = widths.map((px) => px || Math.max(16, available / Math.max(1, remaining)))
  const sum = sizes.reduce((n, px) => n + px, 0)
  const columnWidths = sizes.map((px) => twips((px * width) / sum))
  const rows = cells.map((row) => {
    const height = Math.max(...row.content.map((c) => c.attrs?.height || 0))
    let col = 0
    return new D.TableRow({
      tableHeader: row.content.every((c) => c.type === 'tableHeader'),
      height: height ? { value: twips(height), rule: D.HeightRule.ATLEAST } : undefined,
      children: row.content.map((c) => {
        const a = c.attrs || {},
          header = c.type === 'tableHeader'
        const end = col + (a.colspan || 1)
        const cellWidth = columnWidths.slice(col, end).reduce((n, v) => n + v, 0)
        col = end
        return new D.TableCell({
          columnSpan: a.colspan || 1,
          rowSpan: a.rowspan || 1,
          borders: edges(line(a.border)),
          shading: shading(a.fill || (header ? 'ECEAF5' : 'FFFFFF')),
          margins: edges(twips(9)),
          width: { size: cellWidth, type: D.WidthType.DXA },
          children: blocks(c.content, ctx, { cell: a, header }),
        })
      }),
    })
  })
  return new D.Table({
    rows,
    columnWidths,
    width: { size: twips(width), type: D.WidthType.DXA },
    layout: D.TableLayoutType.FIXED,
  })
}
function blocks(nodes, ctx, opts = {}) {
  const result = []
  for (const [i, n] of (nodes || []).entries()) {
    const anchors = opts.root ? ctx.anchors.get(i) : undefined
    if (anchors?.length && !['paragraph', 'heading'].includes(n.type)) {
      result.push(
        new D.Paragraph({
          children: anchors,
          spacing: { before: 0, after: 0, line: 1, lineRule: 'exact' },
        }),
      )
    }
    switch (n.type) {
      case 'paragraph':
      case 'heading':
        result.push(paragraph(n, ctx, { ...opts, anchors }))
        break
      case 'horizontalRule':
        result.push(
          new D.Paragraph({
            border: { bottom: line('BEBECA', 9) },
            spacing: { before: 60, after: 180, line: 60, lineRule: 'exact' },
          }),
        )
        break
      case 'pageBreak':
        result.push(new D.Paragraph({ children: [new D.PageBreak()], spacing: { before: 0, after: 0 } }))
        break
      case 'table':
        result.push(table(n, ctx))
        break
      case 'bulletList':
      case 'orderedList': {
        const level = Math.min(8, opts.level || 0)
        const numbered = n.type === 'orderedList'
        const ref = 'list' + ctx.numbering.length
        ctx.numbering.push({
          reference: ref,
          levels: Array.from({ length: 9 }, (_, k) => ({
            level: k,
            format: numbered ? D.LevelFormat.DECIMAL : D.LevelFormat.BULLET,
            start: numbered && k === level ? Number(n.attrs?.start) || 1 : 1,
            text: numbered ? '%' + (k + 1) + '.' : ['•', '◦', '▪'][k % 3],
            alignment: 'left',
            style: { paragraph: { indent: { left: (k + 1) * 480, hanging: 300 } } },
          })),
        })
        for (const item of n.content || []) {
          const parts = item.content || []
          result.push(
            ...blocks(parts.slice(0, 1), ctx, {
              ...opts,
              root: false,
              list: { reference: ref, level },
              level: level + 1,
            }),
          )
          result.push(
            ...blocks(parts.slice(1), ctx, { ...opts, root: false, list: undefined, level: level + 1 }),
          )
        }
        break
      }
      case 'codeBlock':
        result.push(paragraph(n, ctx, { box: { family: 'Courier New', fontSize: 16 } }))
        break
      default:
        if (n.content) result.push(...blocks(n.content, ctx, { ...opts, root: false }))
    }
  }
  return result
}
async function floatingShape(o, index, ctx) {
  if (o.type === 'image') {
    const data = await croppedSource(ctx.model.assets[o.asset], o.crop, o.opacity)
    return picture(data, transform(o), floating(o, index), o.alt)
  }
  const text = o.type === 'text'
  const rule = o.style === 'arrow' || o.style === 'line'
  const type = text
    ? 'rectangle'
    : { rect: 'rectangle', round: 'roundedRectangle', star: 'star5', arrow: 'line' }[o.style] || o.style
  const transparency = Math.round(100 - 100 * o.opacity)
  const geometry = rule ? { ...o, h: 0.1, y: o.y + o.h / 2 } : o
  return new ShapeRun({
    type,
    transformation: transform(geometry),
    floating: floating(geometry, index),
    fill: text || rule ? undefined : { color: hex(o.fill), transparency },
    line:
      !text && (o.strokeWidth || rule)
        ? {
            color: hex(rule ? o.fill : o.stroke),
            width: (o.strokeWidth || 4) * 0.75,
            transparency,
            endArrow: o.style === 'arrow' ? 'triangle' : undefined,
          }
        : { width: 0, transparency: 100 },
    children: text ? blocks(o.doc.content, ctx, { box: o }) : undefined,
    textOptions: text ? { verticalAlignment: 'top', margins: edges(0), wrap: true } : undefined,
    altText: { name: (text ? 'Text box' : 'Shape') + ' ' + (index + 1) },
  })
}
function pageAnchors(session) {
  const pages = new Map([[0, 0]])
  const view = session.wordEditor.view
  const y = view.dom.getBoundingClientRect().top
  view.state.doc.forEach((node, pos, i) => {
    const target = view.nodeDOM(pos)
    if (!target?.getBoundingClientRect) return
    const p = Math.floor((target.getBoundingClientRect().top - y) / session.zoom / session.objectOffset)
    if (p >= 0 && !pages.has(p)) pages.set(p, i)
  })
  return pages
}
function customStyles(model) {
  return [{ id: 'Subtitle', name: 'Subtitle', size: 23, ink: '#505263' }, ...model.styles].map((a) => ({
    id: a.id || a.role,
    name: a.name,
    basedOn: 'Normal',
    next: 'Normal',
    quickFormat: true,
    run: { font: a.font || 'Arial', size: half(a.size), color: hex(a.ink) },
    paragraph: { spacing: { after: twips(a.after || 12), line: Math.round((a.spacing || 1.35) * 215) } },
  }))
}
async function write(session, progress) {
  const model = session.model,
    p = model.page
  const ctx = { model, numbering: [], anchors: new Map(), contentWidth: contentWidth(p) }
  const pages = pageAnchors(session)
  for (const [i, o] of model.objects.entries()) {
    progress('Preparing element ' + (i + 1) + ' of ' + model.objects.length + '…')
    const key = pages.get(o.page) ?? Math.max(0, model.doc.content.length - 1)
    if (!ctx.anchors.has(key)) ctx.anchors.set(key, [])
    ctx.anchors.get(key).push(await floatingShape(o, i, ctx))
  }
  const body = blocks(model.doc.content, ctx, { root: true })
  const m = wordMargins(p),
    [w, h] = PAGE_SIZES[p.size]
  const props = { font: 'Arial', size: 21, color: '51515D' }
  const footerText = [new D.TextRun({ ...props, text: clean(p.footer) })]
  if (p.numbers)
    footerText.push(new D.TextRun({ ...props, children: [new D.Tab(), D.PageNumber.CURRENT] }))
  const doc = new D.Document({
    title: session.title,
    creator: 'Note Panda',
    description: 'Created locally in Note Panda',
    background: { color: hex(p.background) },
    features: { updateFields: true },
    styles: {
      default: {
        document: {
          run: { font: 'Arial', color: '242431', size: 24 },
          paragraph: { spacing: { after: 180, line: 290 }, widowControl: false },
        },
      },
      paragraphStyles: customStyles(model),
    },
    numbering: { config: ctx.numbering },
    sections: [
      {
        properties: {
          page: {
            size: {
              width: twips(w),
              height: twips(h),
              orientation: p.landscape ? D.PageOrientation.LANDSCAPE : D.PageOrientation.PORTRAIT,
            },
            margin: {
              left: twips(m.left),
              right: twips(m.right),
              top: twips(m.top),
              bottom: twips(m.bottom),
              header: twips(m.top * 0.43),
              footer: twips(m.bottom * 0.43),
            },
          },
        },
        headers: p.header
          ? {
              default: new D.Header({
                children: [
                  new D.Paragraph({
                    children: [new D.TextRun({ ...props, text: clean(p.header) })],
                    spacing: { before: 0, after: 0 },
                  }),
                ],
              }),
            }
          : undefined,
        footers:
          p.footer || p.numbers
            ? {
                default: new D.Footer({
                  children: [
                    new D.Paragraph({
                      children: footerText,
                      spacing: { before: 0, after: 0 },
                      tabStops: [{ type: D.TabStopType.RIGHT, position: twips(ctx.contentWidth) }],
                    }),
                  ],
                }),
              }
            : undefined,
        children: body,
      },
    ],
  })
  progress('Writing editable Word document…')
  return D.Packer.toBlob(doc)
}
window.pandaWriters ??= {}
window.pandaWriters.word = { write }
