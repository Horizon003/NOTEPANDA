import html2canvas from 'html2canvas'
import { PDFDocument, StandardFonts, PDFString } from 'pdf-lib'
import { base64 } from './blob.js'
import { TextIndex } from './search-layer.js'
import { GAP } from './model.js'

function canvasBlob(canvas, type = 'image/png', quality = 1) {
  return new Promise((resolve, reject) =>
    canvas.toBlob(
      (blob) => {
        if (blob) resolve(blob)
        else reject(Error('Not enough memory to render this page.'))
      },
      type,
      quality,
    ),
  )
}
async function proof(session, index, scale, searchable = false, clear = false) {
  const [w, h] = session.size
  const holder = document.createElement('div')
  holder.setAttribute('aria-hidden', 'true')
  Object.assign(holder.style, {
    position: 'fixed',
    left: 0,
    top: 0,
    zIndex: -10,
    pointerEvents: 'none',
    width: w + 'px',
    height: h + 'px',
    overflow: 'hidden',
    background: session.word ? session.model.page.background : clear ? 'transparent' : 'white',
  })
  const root = session.word
    ? session.scene.firstElementChild.cloneNode(true)
    : session.renderSlide(index)
  if(clear&&!session.word)root.style.background='transparent'
  if (session.word) {
    // Page separators belong to the editor and must never be printed, even
    // when a browser rounds fractional text metrics at a page boundary.
    // ProseMirror inserts transparent <img> separators without a src to
    // support caret movement after inline images. They cannot be decoded
    // and carry no document content.
    for (const separator of root.querySelectorAll('img.ProseMirror-separator')) separator.remove()
    for (const gap of root.querySelectorAll('.rm-pagination-gap')) gap.style.visibility = 'hidden'
    for (const [i, f] of root.querySelectorAll('.rm-page-footer').entries()) {
      for (const number of f.querySelectorAll('.rm-page-number')) {
        number.classList.remove('rm-page-number')
        number.textContent = String(i + 1)
      }
    }
    root.style.top = -index * (h + GAP) + 'px'
    root.style.height = session.pageTotal * (h + GAP) - GAP + 'px'
  }
  for (const n of root.querySelectorAll('.selectedCell,.ProseMirror-selectednode,.typing')) {
    n.classList.remove('ProseMirror-selectednode', 'selectedCell', 'typing')
  }
  for (const n of root.querySelectorAll('[contenteditable]')) n.setAttribute('contenteditable', 'false')
  holder.append(root)
  document.body.append(holder)
  try {
    await document.fonts.ready
    await Promise.all([...root.querySelectorAll('img')].map((img) => img.decode()))
    const text = searchable ? textOnPage(holder, w, h) : []
    // Measure and draw at document scale. The live selection, zoom layer and
    // editor controls are siblings and never enter the output.
    const canvas = await html2canvas(holder, {
      width: w,
      height: h,
      scale,
      logging: false,
      backgroundColor: null,
      removeContainer: true,
      windowWidth: Math.max(w, innerWidth),
      windowHeight: Math.max(h, innerHeight),
      ignoreElements: (n) =>
        n.id === 'app' ||
        n.id === 'busy' ||
        n.id === 'sheet' ||
        n.id === 'notice' ||
        n.tagName === 'SCRIPT',
    })
    return { canvas, text }
  } finally {
    holder.remove()
  }
}
// The page artwork is rendered once at high resolution. Add a searchable
// text layer from actual line rectangles, not from an OCR approximation.
function textOnPage(root, w, h) {
  const result = [],
    walk = document.createTreeWalker(root, NodeFilter.SHOW_TEXT)
  const area = root.getBoundingClientRect(),
    range = document.createRange()
  let node
  while ((node = walk.nextNode())) {
    if (!node.data.trim()) continue
    const parent = node.parentElement,
      style = getComputedStyle(parent)
    if (
      parent.closest('style,script,.manual-break') ||
      style.visibility === 'hidden' ||
      style.display === 'none'
    )
      continue
    const fontSize = parseFloat(style.fontSize) || 16
    const href = parent.closest('a')?.getAttribute('href')
    const add = (from, to, rect) => {
      const x = rect.x - area.x,
        y = rect.y - area.y
      if (
        y + rect.height / 2 < 0 ||
        y + rect.height / 2 > h ||
        x > w ||
        x + rect.width < 0 ||
        !rect.height
      )
        return
      const text = node.data.slice(from, to).replace(/\s+/g, ' ')
      if (text.trim())
        result.push({ text, x, y, width: rect.width, height: rect.height, fontSize, href })
    }
    range.selectNodeContents(node)
    const box = range.getBoundingClientRect()
    if (box.bottom < area.top || box.top > area.bottom) continue
    const lines = range.getClientRects()
    if (lines.length <= 1) {
      add(0, node.length, box)
      continue
    }
    // Binary search the last character of each line in a long paragraph.
    let start = 0
    while (start < node.length) {
      const startIndex = start
      range.setStart(node, start)
      range.setEnd(node, start + 1)
      const top = range.getBoundingClientRect().top
      let lo = start + 1,
        hi = node.length
      while (lo < hi) {
        const mid = Math.ceil((lo + hi) / 2)
        range.setStart(node, mid - 1)
        range.setEnd(node, mid)
        if (Math.abs(range.getBoundingClientRect().top - top) < 1.5) lo = mid
        else hi = mid - 1
      }
      range.setStart(node, startIndex)
      range.setEnd(node, lo)
      add(startIndex, lo, range.getBoundingClientRect())
      start = lo
    }
  }
  return result
}
function addSearchLayer(pdf, page, lines, font, chars, index) {
  const h = page.getHeight(),
    k = 0.75
  for (const item of lines) {
    const text = item.text
    const x = item.x * k,
      y = h - (item.y + item.height * 0.83) * k
    if (Array.from(text).some((ch) => !chars.has(ch.codePointAt(0)))) {
      index.add(page, text, x, y, item.width * k, item.fontSize * k)
    } else if (text.trim()) {
      const size = Math.min(item.fontSize * k, (item.width * k) / font.widthOfTextAtSize(text, 1))
      if (size > 0) page.drawText(text, { font, size, x, y, opacity: 0 })
    }
    if (item.href && /^(https?:\/\/|mailto:)/i.test(item.href)) {
      const link = pdf.context.obj({
        Type: 'Annot',
        Subtype: 'Link',
        Rect: [x, h - (item.y + item.height) * k, x + item.width * k, h - item.y * k],
        Border: [0, 0, 0],
        A: { Type: 'Action', S: 'URI', URI: PDFString.of(encodeURI(item.href)) },
      })
      page.node.addAnnot(pdf.context.register(link))
    }
  }
}
async function preview(session) {
  const { canvas } = await proof(session, 0, 320 / session.size[0])
  try {
    return await base64(await canvasBlob(canvas))
  } finally {
    canvas.width = canvas.height = 1
  }
}
async function picture(session,{format,scale,quality,clear}){
  const mime=format==='jpg'?'image/jpeg':'image/'+format
  const {canvas}=await proof(session,0,scale,false,clear)
  try{
    const blob=await canvasBlob(canvas,mime,quality)
    if(blob.type!==mime)throw Error('This device cannot encode '+format.toUpperCase()+'. Try PNG.')
    return blob
  }finally{canvas.width=canvas.height=1}
}
async function write(session, progress, {preset}={}) {
  const pdf = await PDFDocument.create()
  pdf.setTitle(session.title)
  pdf.setCreator('Note Panda')
  const font = await pdf.embedFont(StandardFonts.Helvetica)
  const chars = new Set(font.getCharacterSet())
  const index = new TextIndex(pdf)
  const [w, h] = session.size,
    count = session.pageTotal
  for (let i = 0; i < count; i++) {
    progress('Rendering page ' + (i + 1) + ' of ' + count + '…')
    await new Promise((resolve) => requestAnimationFrame(resolve))
    const { canvas, text } = await proof(session, i, (preset==='print'?3:preset==='digital'?1:Math.min(2,2400/Math.max(w,h))), true)
    try {
      const jpeg = await canvasBlob(canvas, 'image/jpeg', preset==='digital'?.75:preset==='print'?.99:.96)
      const picture = await pdf.embedJpg(await jpeg.arrayBuffer())
      const page = pdf.addPage([w * 0.75, h * 0.75])
      page.drawImage(picture, { x: 0, y: 0, width: w * 0.75, height: h * 0.75 })
      addSearchLayer(pdf, page, text, font, chars, index)
    } finally {
      canvas.width = canvas.height = 1
    }
  }
  index.finish()
  return new Blob([await pdf.save()], { type: 'application/pdf' })
}
window.pandaWriters ??= {}
window.pandaWriters.pdf = { write, preview, proof, picture }
