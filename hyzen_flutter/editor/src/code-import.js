import { spanGrid } from './table-spans.js'
import { textBox, shape, newSlide, chart, table, image, coverCrop, fontList, uid } from './model.js'
import { pickImage } from './images.js'
import { native } from './bridge.js'
import { button, el, notice, choose } from './ui.js'

export const prompt = `You are the NotePanda Slide Generator. Ask one missing question at a time. First ask the topic, existing notes, data, images or references (request upload if available), audience, purpose, slide count, language, speaker notes and citations. Then ask for style (academic, medical, scientific, corporate, business, minimal, premium editorial, Apple-style, dark cinematic, modern luxury, educational or clean infographic), palette (light, dark, white/blue, navy/mint, green/cream, black/gold, medical red or custom HEX), font direction, visual preferences and any logo, institution, names, course, teacher or date.
Only then outline each slide with title, purpose, one main message, planned visual and layout. Use a strong introduction, varied layouts and a clear conclusion. Ask “Do you approve this outline, or would you like me to change the slide order, topic, slide count, visual style, color palette, or font direction?” Wait for approval.
Then show exact heading, subtitle, body, visuals, image and diagram needs, color usage, font hierarchy, layout, speaker notes and references for every slide. Ask “Do you approve the final slide content and design direction? Reply with APPROVED or tell me what to change.” Wait for APPROVED.
Only then return one complete JSON object inside one code block without surrounding prose. No comments, trailing commas, scripts, HTML or external links. Structure:
{"format":"notepanda","version":"1.0","type":"presentation","title":"Title","aspectRatio":"16:9","theme":{"background":"#F7F8F1","primary":"#214B38","font":"Arial"},"slides":[{"id":"slide-1","title":"Title","background":"#F7F8F1","notes":"","elements":[]}]}
Use 1 to 100 slides, 1 to 100 objects per slide in back-to-front order. All elements have type,x,y,width,height as appropriate with numeric bounds on a 1280 by 720 canvas. Keep 60px side and 45px vertical margins. Use six-digit hex colors. Only these elements:
text: text,fontSize,fontWeight (400 or 700),color,align (left,center,right,justify). Fonts: ${fontList.join(', ')}. Titles 48–76, headings 38–60, body 22–34, labels 16–22.
rect, ellipse, line: fill. Line is horizontal.
table: rows (rectangular array of strings, first row headers), fontSize, header, fill. Optional widths are positive column weights. Optional merges are arrays [zero-based row,zero-based column,row span,column span]. Leave covered cells empty and keep header separate.
chart: labels (strings), values (finite numbers), fill. Bar charts only.
image: asset (descriptive name the user will supply locally),alt,fit "cover",radius 0. Avoid photos unless the user has the asset.
svg: svg (escaped inline SVG with viewBox="0 0 width height" matching its box and only direct rect x y width height fill, circle cx cy r fill or ellipse cx cy rx ry fill children). Use solid #RRGGBB fills and optional #RRGGBB stroke with numeric stroke-width. No styles, transforms, URLs, scripts or event handlers. Primitives become editable shapes.
Check actual text fit, spacing, contrast and bounds. Avoid accidental overlaps and images covering content. Never invent facts, citations, logos or statistics. Use speaker notes for source details.`

const check = (condition, message) => {
  if (!condition) throw Error(message)
}
function color(v) {
  check(typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v), 'Use #RRGGBB colors.')
  return v
}
const str = (v) => typeof v === 'string' && v.trim().length > 0
function vector(e) {
  check(str(e.svg) && !/[&!?]/.test(e.svg), 'Use simple SVG primitives only.')
  const root = new DOMParser().parseFromString(e.svg, 'image/svg+xml').documentElement
  check(
    root.tagName === 'svg' &&
      root.getAttribute('viewBox') === `0 0 ${e.width} ${e.height}` &&
      [...root.attributes].every(
        (a) =>
          a.name === 'viewBox' || (a.name === 'xmlns' && a.value === 'http://www.w3.org/2000/svg'),
      ) &&
      root.children.length > 0 &&
      root.children.length <= 100 &&
      !root.textContent.trim(),
    'Check SVG viewBox and contents.',
  )
  const group = uid()
  return [...root.children].map((node) => {
    const kind = node.tagName
    const allowed = {
      rect: ['x', 'y', 'width', 'height'],
      circle: ['cx', 'cy', 'r'],
      ellipse: ['cx', 'cy', 'rx', 'ry'],
    }[kind]
    check(
      Array.isArray(allowed) &&
        !node.children.length &&
        [...node.attributes].every((a) => ['fill', 'stroke', 'stroke-width'].includes(a.name) || allowed.includes(a.name)),
      'Unsupported SVG attribute or shape.',
    )
    const stroke = node.getAttribute('stroke')
    const strokeWidth = Number(node.getAttribute('stroke-width') ?? (stroke ? 1 : 0))
    check(Number.isFinite(strokeWidth) && strokeWidth >= 0 && strokeWidth <= 96 &&
      (!strokeWidth || stroke), 'Check the SVG stroke width and color.')
    const [x, y, w, h = w] = allowed.map((a) => Number(node.getAttribute(a) ?? NaN))
    const box = kind === 'rect' ? [x, y, w, h] : [x - w, y - h, 2 * w, 2 * h]
    check(
      box[0] >= 0 &&
        box[1] >= 0 &&
        box[2] > 0 &&
        box[3] > 0 &&
        box[0] + box[2] <= e.width &&
        box[1] + box[3] <= e.height,
      'SVG outside frame.',
    )
    return shape(
      kind === 'rect' ? 'rect' : 'ellipse',
      e.x + box[0],
      e.y + box[1],
      box[2],
      box[3],
      color(node.getAttribute('fill')),
      { group, ...(stroke ? {stroke: color(stroke), strokeWidth} : {}) },
    )
  })
}
export async function parseDeck(raw, resolve) {
  check(raw.length <= 1500000, 'Paste a smaller presentation.')
  const d = JSON.parse(raw.trim().replace(/^```(?:json)?\s*|\s*```$/gi, ''))
  check(
    d?.format === 'notepanda' &&
      d.version === '1.0' &&
      d.type === 'presentation' &&
      d.aspectRatio === '16:9' &&
      str(d.title) &&
      d.title.length <= 100,
    'Expected a NotePanda 1.0 presentation in 16:9.',
  )
  check(Array.isArray(d.slides) && d.slides.length && d.slides.length <= 100, 'Use 1–100 slides.')
  const theme = d.theme ?? {},
    assets = {},
    slides = [],
    pictures = new Map()
  const font = fontList.includes(theme.font) ? theme.font : 'Arial'
  const ink = color(theme.primary ?? '#242431')
  let budget = 0
  for (const s of d.slides) {
    check(
      str(s?.title) && Array.isArray(s.elements) && s.elements.length && s.elements.length <= 100,
      'Each slide needs a title and 1–100 elements.',
    )
    const slide = newSlide(color(s.background ?? theme.background ?? '#FFFFFF'), [], s.title)
    if (typeof s.notes === 'string') slide.notes = s.notes
    for (const e of s.elements) {
      const box = [e.x, e.y, e.width, e.height]
      check(
        box.every(Number.isFinite) &&
          e.x >= 0 &&
          e.y >= 0 &&
          e.width > 0 &&
          e.height > 0 &&
          e.x + e.width <= 1280 &&
          e.y + e.height <= 720,
        'Check bounds on ' + s.title,
      )
      const fill = color(e.fill ?? ink)
      const size = e.fontSize ?? 24
      check(Number.isFinite(size) && size >= 6 && size <= 250, 'Check font size.')
      let item
      switch (e.type) {
        case 'text':
          check(
            str(e.text) && ['left', 'right', 'center', 'justify'].includes(e.align),
            'Check text and alignment.',
          )
          item = textBox(e.text, ...box, {
            family: font,
            fontSize: size,
            bold: e.fontWeight >= 600,
            color: color(e.color ?? ink),
            align: e.align,
          })
          break
        case 'line':
        case 'ellipse':
        case 'rect':
          item = shape(
            e.type,
            ...box,
            fill,
            e.type === 'line' ? { strokeWidth: Math.min(12, e.height) } : {},
          )
          break
        case 'table':
          check(
            Array.isArray(e.rows) &&
              e.rows.length &&
              e.rows.length <= 100 &&
              e.rows[0].length <= 30 &&
              e.rows.every(
                (row) =>
                  Array.isArray(row) &&
                  row.length &&
                  row.length === e.rows[0].length &&
                  row.every((c) => typeof c === 'string'),
              ),
            'Use a rectangular table of strings.',
          )
          spanGrid(e)
          item = table(e.rows, ...box, {
            merges: e.merges,
            widths: e.widths,
            fontSize: size,
            header: color(e.header ?? ink),
            fill: color(e.fill ?? '#FFFFFF'),
          })
          break
        case 'chart':
          check(
            Array.isArray(e.labels) &&
              e.labels.length &&
              e.labels.length <= 100 &&
              e.labels.every(str) &&
              Array.isArray(e.values) &&
              e.values.length === e.labels.length &&
              e.values.every(Number.isFinite),
            'Check chart values and labels.',
          )
          item = chart(...box, { labels: e.labels, values: e.values, fill })
          break
        case 'svg':
          slide.objects.push(...vector(e))
          continue
        case 'image': {
          check(
            str(e.asset) && str(e.alt) && e.fit === 'cover' && !e.radius,
            'Use named cover images with alt text and radius 0.',
          )
          if (!pictures.has(e.asset)) {
            const pic = await resolve(e.asset)
            check(pic, 'Image required for ' + e.asset)
            budget += pic.data.length
            check(budget < 64000000, 'Use smaller images.')
            pictures.set(e.asset, pic)
            assets[pic.asset] = pic.data
          }
          const pic = pictures.get(e.asset)
          item = image(pic.asset, ...box, {
            alt: e.alt,
            crop: coverCrop(pic.w, pic.h, e.width, e.height),
          })
          break
        }
        default:
          throw Error('Unsupported element on ' + s.title)
      }
      slide.objects.push(item)
    }
    check(slide.objects.length <= 300, 'Too many objects on ' + s.title)
    slides.push(slide)
  }
  return {
    title: d.title.trim(),
    model: { version: 1, kind: 'slides', ratio: '16:9', theme: 0, assets, slides },
  }
}
export function openCode(gallery) {
  gallery.reset()
  gallery.previewing = true
  gallery.header('Create with Code', () => gallery.list())
  const body = el('section', 'gallery code-import', document.querySelector('#app'))
  el('h2', '', body, 'ChatGPT Slide Generator Prompt')
  body.append(
    button(
      'Copy Prompt',
      async () => {
        await native('copy', { text: prompt })
        notice('Prompt copied')
      },
      'duplicate',
      'choice',
      true,
    ),
  )
  const input = el('textarea', '', body)
  input.placeholder = 'Paste generated NotePanda JSON'
  input.setAttribute('aria-label', input.placeholder)
  input.spellcheck = false
  const error = el('p', '', body)
  error.setAttribute('role', 'alert')
  const make = button(
    'Make Slides',
    async () => {
      make.disabled = true
      error.textContent = ''
      try {
        const { model, title } = await parseDeck(input.value, async (name) => {
          const next = await choose('Choose image for ' + name, [
            ['select', 'Select image', 'images'],
          ])
          if (next) return pickImage()
        })
        if (!body.isConnected) return
        gallery.reset()
        await gallery.start(model, title)
      } catch (e) {
        if (!body.isConnected) throw e
        error.textContent =
          e instanceof SyntaxError ? 'Invalid JSON. Check the pasted code.' : e.message
      } finally {
        make.disabled = false
      }
    },
    'insert',
    'primary',
    true,
  )
  body.append(make)
}
