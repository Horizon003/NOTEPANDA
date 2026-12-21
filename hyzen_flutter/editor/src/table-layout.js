import { drawObject } from './render.js'
import { newSlide } from './model.js'

// Measure with the same font metrics and wrapping rules as the slide renderer.
// Native PowerPoint cells need extra leading compared with HTML table cells.
export function measure(table) {
  const host = drawObject({ ...table, angle: 0, h: 1 }, {})
  Object.assign(host.style, { position: 'fixed', visibility: 'hidden', left: '0', top: '0' })
  host.querySelector('table').style.fontFamily = 'Arial'
  document.body.append(host)
  try {
    return Array.from(host.querySelectorAll('tr'), (row) => Math.ceil(row.offsetHeight * 1.12) + 2)
  } finally {
    host.remove()
  }
}

// Keep each UTF-16 surrogate pair and combining sequence together when
// splitting a data row. Measure each candidate with the export column widths.
function splitRow(spec, row, header, pageMerges, available) {
  const segmenter = typeof Intl.Segmenter === 'function'
    ? new Intl.Segmenter(undefined, {granularity: 'grapheme'}) : null
  const cells = row.map(value => segmenter
    ? Array.from(segmenter.segment(value), part => part.segment) : Array.from(value))
  const length = Math.max(...cells.map(cell => cell.length))
  const pieces = []
  for (let offset = 0; offset < length;) {
    let low = offset + 1, high = length, best
    while (low <= high) {
      const end = Math.floor((low + high) / 2)
      const values = cells.map(cell => cell.slice(offset, end).join(''))
      const rows = header ? [header, values] : [values]
      const height = measure({...spec, rows, merges: pageMerges}).at(-1)
      if (height <= available) {
        best = {values, height, end}
        low = end + 1
      } else high = end - 1
    }
    if (!best) throw Error('Reduce the table heading or font size to fit a data row.')
    pieces.push(best)
    offset = best.end
  }
  return pieces
}

export function exportView(session) {
  if (session.word) return session
  const slides = []
  const [width, height] = session.size
  for (const source of session.model.slides) {
    const slide = { ...source, objects: [] }
    const firstPage = slides.length
    slides.push(slide)
    for (const object of source.objects) {
      if(object.hidden)continue
      if (object.type !== 'table') {
        slide.objects.push(object)
        continue
      }
      const heights = measure(object)
      if (heights.reduce((sum, v) => sum + v, 0) <= object.h && object.y + object.h <= height) {
        slide.objects.push(object)
        continue
      }
      let [header] = object.rows
      const
        merges = object.merges || []
      let page = slide,
        spec = object,
        sizes = heights
      function place() {
        const next = {
          ...spec,
          rows: [header],
          merges: merges.filter((m) => m[0] === 0),
          rowHeights: [sizes[0]],
          h: sizes[0],
        }
        page.objects.push(next)
        return next
      }
      function nextPage() {
        page = newSlide(source.bg, [], source.layout + ' (continued)')
        slides.push(page)
        spec = { ...object, x: 60, y: 45, w: width - 120, h: height - 90, angle: 0 }
        delete spec.group
        delete spec.childrenOf
      }
      function more() {
        nextPage()
        if (sizes === heights) {
          sizes = measure(spec)
          const blank = header.map(() => '')
          const minimum = object.rows.length > 1
            ? measure({...spec, rows: [blank, blank], merges: []})[1] : 0
          if (sizes[0] + minimum > spec.h) {
            // A heading too tall to repeat gets its own editable slides.
            const spans = merges.filter(([r]) => r === 0)
            const parts = splitRow(spec, header, null, spans, spec.h)
            let last
            for (const part of parts) {
              if (last) nextPage()
              header = part.values
              sizes[0] = part.height
              last = place()
            }
            if (object.rows.length === 1 && last) return last
            if (last) nextPage()
            header = blank
            sizes = measure({...spec, rows: [header, ...object.rows.slice(1)]})
          }
        }
        return place()
      }
      const limit = object.angle ? 0 : Math.min(height - object.y, object.h)
      let current = null
      if (object.rows.length === 1) {
        if (more().h > spec.h) throw Error('Table heading exceeds one slide.')
      }
      // Treat connected vertical spans as indivisible blocks.
      for (let start = 1; start < object.rows.length; ) {
        let end = start + 1
        for (let r = start; r < end; r++)
          for (const [y, , h] of merges) if (y === r) end = Math.max(end, y + h)
        const blockHeight = () => sizes.slice(start, end).reduce((sum, n) => sum + n, 0)
        if (!current) current = sizes[0] + blockHeight() <= limit ? place() : more()
        else if (current.h + blockHeight() > (page === slide ? limit : spec.h)) current = more()
        if (current.h + blockHeight() > spec.h) {
          // A vertical span cannot cross native slide boundaries. Split only
          // oversized blocks, retaining the text in each original anchor.
          for (let row = start; row < end; row++) {
            const spans = merges.filter(([r, , , w]) => r === row && w > 1)
            const rowMerges = spans.map(([, c, , w]) => [1, c, 1, w])
            const pageMerges = [...merges.filter(([r]) => r === 0), ...rowMerges]
            const available = spec.h - sizes[0]
            const values = object.rows[row]
            const fullHeight = measure({...spec, rows: [header, values], merges: pageMerges})[1]
            const pieces = fullHeight <= available
              ? [{values, height: fullHeight}]
              : splitRow(spec, values, header, pageMerges, available)
            if (!pieces.length) throw Error('Reduce the table font size to fit a row.')
            for (const piece of pieces) {
              if (current.h + piece.height > spec.h) current = more()
              for (const [, c, , w] of rowMerges)
                current.merges.push([current.rows.length, c, 1, w])
              current.rows.push(piece.values)
              current.rowHeights.push(piece.height)
              current.h += piece.height
            }
          }
          start = end
          continue
        }
        for (const [r, c, h, w] of merges)
          if (r >= start && r < end) current.merges.push([current.rows.length + r - start, c, h, w])
        current.rows.push(...object.rows.slice(start, end))
        current.rowHeights.push(...sizes.slice(start, end))
        current.h += blockHeight()
        start = end
      }
    }
    if (!slide.objects.length && !slide.image && slides.length > firstPage + 1) {
      const first = slides.splice(firstPage + 1, 1)[0]
      slide.objects = first.objects
    }
  }
  // Reuse renderSlide and pageTotal against the export-only model.
  return Object.assign(Object.create(session), { model: { ...session.model, slides } })
}
