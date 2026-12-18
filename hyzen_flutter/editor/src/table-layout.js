import { drawObject } from './render.js'
import { newSlide } from './model.js'

// Measure with the same font metrics and wrapping rules as the slide renderer.
// Native PowerPoint cells need extra leading compared with HTML table cells.
function measure(table) {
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

export function exportView(session) {
  if (session.word) return session
  const slides = []
  const [width, height] = session.size
  for (const source of session.model.slides) {
    const slide = { ...source, objects: [] }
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
      if (object.angle || object.group)
        throw Error(
          'Unrotate or ungroup the overflowing table on slide ' +
            slides.length +
            ' before exporting.',
        )
      const [header] = object.rows,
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
      function more() {
        page = newSlide(source.bg, [], source.layout + ' (continued)')
        slides.push(page)
        spec = { ...object, x: 60, y: 45, w: width - 120, h: height - 90 }
        if (sizes === heights) sizes = measure(spec)
        return place()
      }
      const limit = Math.min(height - object.y, object.h)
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
        if (current.h + blockHeight() > spec.h)
          throw Error(
            'Rows starting at ' +
              (start + 1) +
              ' exceed one slide. Split the text or unmerge cells.',
          )
        for (const [r, c, h, w] of merges)
          if (r >= start && r < end) current.merges.push([current.rows.length + r - start, c, h, w])
        current.rows.push(...object.rows.slice(start, end))
        current.rowHeights.push(...sizes.slice(start, end))
        current.h += blockHeight()
        start = end
      }
    }
  }
  // Reuse renderSlide and pageTotal against the export-only model.
  return Object.assign(Object.create(session), { model: { ...session.model, slides } })
}
