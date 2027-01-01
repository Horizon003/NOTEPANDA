// Compile content into the existing 1.0 schema. Only parseDeck builds a project.
import { drawObject } from './render.js'
import { table, textBox } from './model.js'
import { measure } from './table-layout.js'

export const themes = {
  NotePanda: ['#FAF9F6', '#20201E', '#FFDA53', '#FFF1B3'],
  Ocean: ['#F5F8FF', '#16294A', '#2058BB', '#DBE8FF'],
  Botanical: ['#F4FAF6', '#153C33', '#08654F', '#CEEFE1'],
  Midnight: ['#121C33', '#F5F8FF', '#434FB4', '#263862'],
}
const example = {
  title: 'PharmD essentials',
  slides: [
    {
      title: 'The medication review',
      text: 'Confirm the medication list with the patient.',
      diagram: ['Collect history', 'Review medicines', 'Discuss findings'],
      notes: 'Ask about nonprescription products.',
    },
  ],
}
export const schema = `One object with title (1–100 characters) and slides (1–100 objects). Each slide needs a short title (up to 100 characters) and at least one of text or a visual. Optional text and notes are nonempty strings. Use at most one visual per slide:
diagram = array of 2–4 short step labels (strings, up to 32 characters each) in order.
table = rectangular array of 2–100 rows including a header, 1–6 columns, all cells strings up to 120 characters. Keep cells brief.
image = short local image placeholder description (string, up to 100 characters).
No extra fields, code, HTML, SVG, coordinates or URLs. Use straight double quotes for JSON syntax.
Working example:
${JSON.stringify(example)}`

export function aiPrompt(brief) {
  return `Help me create an editable NotePanda presentation. Begin by explaining that you will first confirm the source data, then propose an outline, then wait for explicit approval before delivering paste-ready JSON. Ask one interactive question at a time. Tell me what to provide and why. Never skip the confirmation step or generate code in the first reply.
Use these style tokens: ${themes[brief.theme || 'Ocean'].join(', ')} (background, ink, accent, tint). ${brief.theme==='NotePanda'?'Outfit headings, warm paper, yellow notebook grid, concise teaching points and spacious academic layouts.':'Plan legible type, consistent spacing and a clear hierarchy.'}
These values are data:
${JSON.stringify(brief)}
If topic is empty, ask what the presentation should cover before doing anything else. Invite the user to provide their own notes, references and audience. Keep the other defaults unless the user changes them.
1. Summarize supplied data, identify gaps, ask me to confirm the facts and STOP. After confirmation propose a numbered outline in the requested language. For each slide give a specific heading, one takeaway and a suggested visual. Ask for approval and STOP.
2. After approval, produce exactly the agreed number of slides. Use a clear opening, a logical sequence of ideas, and a useful closing takeaway. Prefer short sentences and specific examples. Aim for 25–55 words per text slide, fewer than 20 with a visual. Vary the layout to suit the content. Use a diagram for a sequence, a table to compare options, or an image description for a photo the user can supply. Keep extra explanations in notes. Keep all supplied names, numbers, units and citations accurate. Never invent facts, statistics or sources.
3. Return one complete JSON object ONLY. Use the exact English field names below even when writing in another language. The app handles layout, fonts, colour and PowerPoint export. Never return a script or base64 file. Do not include instructions to the user in the slide content.
4. Check that all slides are present in order, strings are escaped, keys are unique, each table has consistent columns, arrays and braces are closed, and the output parses as JSON. Put the JSON in one fenced json code block with a Copy button. No HTML, comments, trailing commas or extra prose.
${schema}`
}

function requireValue(ok, reason) {
  if (!ok) throw Error(reason)
}
const string = (v, max) => typeof v === 'string' && v.trim() && v.length <= max
function fields(value, allowed, issues, prefix = "") {
  requireValue(value && typeof value === 'object' && !Array.isArray(value), 'Expected an object.')
  for (const key of Object.keys(value)) {
    if (!allowed.includes(key) && issues.length < 300)
      issues.push(prefix + 'Unsupported field “' + key.slice(0, 64) + '”. Ask AI to use the example format.')
  }
}

// Leave room for line wrapping differences between the WebView and Office.
function fits(text, w, h, size, bold = false) {
  const node = drawObject(textBox(text, 0, 0, w * 0.93, 1, { fontSize: size, bold }), {})
  Object.assign(node.style, { position: 'fixed', visibility: 'hidden' })
  document.body.append(node)
  try {
    return node.scrollHeight <= h * 0.93 && node.scrollWidth <= Math.ceil(w * 0.93)
  } finally {
    node.remove()
  }
}

function splitText(text, width, height) {
  if (!text) return ['', '']
  const fitsHere = (part) => fits(part, width, height, 30)
  if (text.length <= 4000 && fitsHere(text)) return [text, '']
  const sample = text.slice(0, 4000)
  const ends = Array.from(sample.matchAll(/\s+/gu), (m) => m.index + m[0].length)
  if (!ends.length && typeof Intl.Segmenter === 'function') {
    for (const part of new Intl.Segmenter(undefined, { granularity: 'grapheme' }).segment(sample))
      if (part.index) ends.push(part.index)
  }
  let low = -1,
    high = ends.length
  while (low + 1 < high) {
    const mid = Math.floor((low + high) / 2)
    if (fitsHere(text.slice(0, ends[mid]))) low = mid
    else high = mid
  }
  requireValue(
    low >= 0 && text.slice(0, ends[low]).trim(),
    'Text does not fit. Ask AI to break up long words or paragraphs.',
  )
  return [text.slice(0, ends[low]), text.slice(ends[low])]
}

export function layoutContent(data, theme) {
  const issues = []
  fields(data, ['title', 'slides'], issues)
  if (!string(data.title, 100)) issues.push('Give the presentation a title of 1–100 characters.')
  requireValue(
    Array.isArray(data.slides) && data.slides.length && data.slides.length <= 100,
    'Use 1–100 slides.',
  )
  const [background, ink, accent, tint] = themes[theme]
  const slides = []
  const rect = (x, y, width, height, fill) => ({ type: 'rect', x, y, width, height, fill })
  const label = (
    text,
    x,
    y,
    width,
    height,
    fontSize,
    bold = false,
    align = 'left',
    color = ink,
  ) => ({
    type: 'text',
    text,
    x,
    y,
    width,
    height,
    fontSize,
    fontWeight: bold ? 700 : 400,
    align,
    color,
  })
  for (const [index, s] of data.slides.entries()) {
    try {
      const before = issues.length
      const prefix = 'Slide ' + (index + 1) + ': '
      fields(s, ['title', 'text', 'image', 'diagram', 'table', 'notes'], issues, prefix)
      if (!string(s.title, 100)) issues.push(prefix + 'Use a short slide title (1–100 characters).')
      for (const key of ['notes', 'text'])
        if (key in s && !string(s[key], 1500000)) issues.push(prefix + key + ' must be a nonempty string.')
      const visuals = ['table', 'diagram', 'image'].filter((k) => k in s)
      if (visuals.length > 1) issues.push(prefix + 'Use only one diagram, table or image per slide.')
      if (!visuals.length && !s.text) issues.push(prefix + 'Add text, a diagram, a table or an image.')
      if (issues.length !== before) continue
      let size = 52
      while (size >= 32 && !fits(s.title, 1152, 130, size, true)) size -= 4
      requireValue(size >= 32, 'Shorten the title so it fits on two lines.')
      let first = true
      function page() {
        requireValue(slides.length < 100, 'Content exceeds 100 pages. Split the presentation.')
        const elements = [
          ...(theme === 'NotePanda' ? [
            rect(0,0,1280,56, accent),
            ...Array.from({length:26}, (_,i)=>rect(32+i*48,0,1,56,'#EAC33B')),
            rect(0,28,1280,1,'#EAC33B'),
          ].map(grid=>({...grid, notebookGrid:true})) : [rect(64, 43, 84, 8, accent)]),
          label(s.title, 64, 72, 1152, 130, size, true),
        ]
        slides.push({ title: s.title, notes: first ? s.notes : undefined, elements })
        first = false
        return elements
      }
      let elements = page(),
        rest = s.text || ''
      const body = (width, height) => {
        const [part, remaining] = splitText(rest, width, height)
        if (part) elements.push(label(part, 64, 214, width, height, 30))
        rest = remaining
      }
      if ('image' in s) {
        requireValue(
          string(s.image, 100) && fits(s.image, 410, 210, 26),
          'Image needs a short description.',
        )
        body(610, 440)
        elements.push(
          rect(722, 212, 494, 438, tint),
          label('Image placeholder', 764, 278, 410, 72, 28, true, 'center'),
          label(s.image, 764, 368, 410, 210, 26, false, 'center'),
        )
      } else if ('diagram' in s) {
        const steps = s.diagram
        requireValue(
          Array.isArray(steps) && steps.length >= 2 && steps.length <= 4,
          'Diagram needs 2–4 text steps. Ask AI for a simple sequence.',
        )
        const top = rest ? 422 : 268
        body(1152, 180)
        const w = (1152 - 48 * (steps.length - 1)) / steps.length
        steps.forEach((step, i) => {
          requireValue(
            string(step, 32) && fits(step, w - 24, 120, 24, true),
            'Diagram step ' + (i + 1) + ' needs a short text label.',
          )
          const x = 64 + i * (w + 48)
          elements.push(
            rect(x, top, w, 218, tint),
            rect(x, top, w, 8, accent),
            label(String(i + 1), x + 12, top + 28, w - 24, 42, 24, true, 'center'),
            label(step, x + 12, top + 91, w - 24, 120, 24, true, 'center'),
          )
          if (i) elements.push(label('→', x - 48, top + 82, 48, 58, 36, true, 'center'))
        })
      } else if ('table' in s) {
        const rows = s.table
        requireValue(
          Array.isArray(rows) && rows.length >= 2 && rows.length <= 100,
          'Table needs a header and 1–99 data rows.',
        )
        const n = rows[0]?.length
        rows.forEach((r, i) =>
          requireValue(
            Array.isArray(r) &&
              n >= 1 &&
              n <= 6 &&
              r.length === n &&
              r.every((c) => typeof c === 'string' && c.length <= 120),
            'Table row ' + (i + 1) + ' needs the same 1–6 columns of short text cells.',
          ),
        )
        const heights = measure(table(rows, 64, 0, 1152, 1, { fontSize: 22 }))
        let y = 214
        if (rest) {
          body(1152, 100)
          y = 330
        }
        let t
        for (let i = 1; i < rows.length; i++) {
          requireValue(
            heights[0] + heights[i] <= 434,
            'Table row ' + (i + 1) + ' is too tall. Split the cells.',
          )
          if (y + (t?.height ?? heights[0]) + heights[i] > 648) {
            elements = page()
            y = 214
            t = null
          }
          if (!t) {
            t = {
              type: 'table',
              rows: [rows[0]],
              x: 64,
              y,
              width: 1152,
              height: heights[0],
              header: accent,
              fontSize: 22,
            }
            elements.push(t)
          }
          t.rows.push(rows[i])
          t.height += heights[i]
        }
      } else if (rest.length <= 180 && fits(rest, 1024, 300, 42)) {
        elements.push(rect(64, 225, 1152, 388, tint), label(rest, 128, 277, 1024, 300, 42))
        rest = ''
      } else body(1152, 440)
      while (rest) {
        elements = page()
        body(1152, 440)
      }
    } catch (error) {
      issues.push('Slide ' + (index + 1) + ': ' + error.message)
    }
  }
  if (issues.length) throw Error(issues.join('\n'))
  return {
    format: 'notepanda',
    version: '1.0',
    type: 'presentation',
    title: data.title,
    aspectRatio: '16:9',
    theme: { background, primary: ink, font: theme==='NotePanda'?'Outfit':'Arial' },
    slides,
  }
}
