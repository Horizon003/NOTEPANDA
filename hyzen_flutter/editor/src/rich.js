import { Editor, Extension, Node, generateHTML } from '@tiptap/core'
import StarterKit from '@tiptap/starter-kit'
import { TextStyleKit } from '@tiptap/extension-text-style'
import { TextAlign } from '@tiptap/extension-text-align'
import { Subscript } from '@tiptap/extension-subscript'
import { Superscript } from '@tiptap/extension-superscript'
import { Highlight } from '@tiptap/extension-highlight'
import { TableKit } from '@tiptap/extension-table'
import { TextSelection } from '@tiptap/pm/state'
import { PaginationPlus } from 'tiptap-pagination-plus'
import { wordMargins, wordSize, GAP, clamp } from './model.js'
import { esc, $, $$ } from './ui.js'

const formatAttr = (attr, property, unit = '', initial = null) => ({
  default: initial,
  parseHTML: (element) => element.dataset[attr] ?? initial,
  renderHTML: (attrs) =>
    attrs[attr] === null
      ? {}
      : {
          ['data-' + attr]: attrs[attr],
          style: property ? property + ':' + attrs[attr] + unit : '',
        },
})
const ParagraphDesign = Extension.create({
  name: 'paragraphDesign',
  addGlobalAttributes() {
    return [
      {
        types: ['paragraph', 'heading'],
        attributes: {
          role: formatAttr('role', null),
          indent: formatAttr('indent', 'padding-left', 'px'),
          spacing: formatAttr('spacing', 'line-height'),
          after: formatAttr('after', 'margin-bottom', 'px'),
          before: formatAttr('before', 'margin-top', 'px'),
          font: formatAttr('font', 'font-family'),
          size: formatAttr('size', 'font-size', 'px'),
          ink: formatAttr('ink', 'color'),
        },
      },
      {
        types: ['tableCell', 'tableHeader'],
        attributes: {
          fill: formatAttr('fill', 'background-color'),
          border: formatAttr('border', 'border-color'),
          align: formatAttr('align', 'text-align'),
          height: formatAttr('height', 'height', 'px'),
        },
      },
    ]
  },
})
const PageBreak = Node.create({
  name: 'pageBreak',
  group: 'block',
  atom: true,
  selectable: true,
  parseHTML() {
    return [{ tag: 'div[data-page-break]' }]
  },
  renderHTML() {
    return ['div', { 'data-page-break': 'true', 'aria-label': 'Page break', class: 'manual-break' }]
  },
})
// Inline and wrapped pictures are nodes in the flowing document. A floating
// picture lives in the separate object layer and can be moved freely.
const FlowImage = Node.create({
  name: 'flowImage',
  group: 'inline',
  inline: true,
  atom: true,
  selectable: true,
  addAttributes() {
    return {
      asset: { default: '' },
      width: { default: 240 },
      height: { default: 160 },
      wrap: { default: 'inline' },
    }
  },
  renderHTML({ node }) {
    const a = node.attrs
    return [
      'img',
      {
        'data-asset': a.asset,
        width: a.width,
        height: a.height,
        alt: 'Document image',
        class: 'flow-image ' + a.wrap,
      },
    ]
  },
})
function base() {
  return [
    StarterKit.configure({
      undoRedo: false,
      link: { openOnClick: false, autolink: false },
      heading: { levels: [1, 2, 3] },
      dropcursor: false,
      trailingNode: false,
    }),
    TextStyleKit.configure({ lineHeight: false }),
    TextAlign.configure({ types: ['heading', 'paragraph'] }),
    Highlight.configure({ multicolor: true }),
    Superscript,
    Subscript,
    ParagraphDesign,
    PageBreak,
    FlowImage,
    TableKit.configure({ table: { resizable: false } }),
  ]
}
let staticExtensions
export function richHTML(doc) {
  staticExtensions ??= base()
  return generateHTML(doc, staticExtensions)
}
export function hydrateImages(root, assets) {
  for (const img of $$('img[data-asset]', root)) {
    const source = assets[img.dataset.asset]
    if (source && img.getAttribute('src') !== source) img.src = source
  }
}

export function pagination(page) {
  const [w, h] = wordSize(page)
  const m = wordMargins(page)
  const top = page.header ? Math.max(14, m.top - 36) : m.top
  const bottom = page.footer || page.numbers ? Math.max(14, m.bottom - 36) : m.bottom
  return {
    pageHeight: h,
    pageWidth: w,
    pageGap: GAP,
    pageGapBorderSize: 0,
    pageGapBorderColor: 'transparent',
    pageBreakBackground: getComputedStyle(document.body).getPropertyValue('--workspace').trim(),
    marginTop: top,
    marginBottom: bottom,
    marginLeft: m.left,
    marginRight: m.right,
    contentMarginTop: page.header ? 16 : 0,
    contentMarginBottom: page.footer || page.numbers ? 16 : 0,
    headerLeft: esc(page.header),
    headerRight: '',
    footerLeft: esc(page.footer),
    footerRight: page.numbers ? '{page}' : '',
  }
}
export function makeEditor({ element, doc, page, update, selection, ready, undo, assets }) {
  const extensions = base()
  if (page) extensions.push(PaginationPlus.configure(pagination(page)))
  const instance = new Editor({
    element,
    extensions,
    content: doc,
    autofocus: false,
    injectCSS: false,
    editorProps: {
      attributes: {
        spellcheck: 'true',
        role: 'textbox',
        'aria-multiline': 'true',
        'aria-label': page ? 'Document text' : 'Object text',
      },
      handleKeyDown: (_, event) => {
        if ((event.ctrlKey || event.metaKey) && ['z', 'y'].includes(event.key.toLowerCase())) {
          event.preventDefault()
          undo(event.shiftKey || event.key.toLowerCase() === 'y')
          return true
        }
        return false
      },
      handleDOMEvents: {
        focus: (view) => {
          // Chromium can focus a contenteditable without a DOM range. An
          // IME commit before ProseMirror's delayed sync would then vanish
          // on a blank page or the first edit of a reopened document.
          // Restore only an absent caret. Keep an actual pointer selection.
          queueMicrotask(() => {
            if (
              !view.isDestroyed &&
              view.editable &&
              view.hasFocus() &&
              !view.dom.contains(window.getSelection()?.anchorNode)
            ) {
              view.focus()
            }
          })
          return false
        },
        beforeinput: (_, event) => {
          if (event.inputType !== 'historyUndo' && event.inputType !== 'historyRedo') return false
          event.preventDefault()
          undo(event.inputType === 'historyRedo')
          return true
        },
      },
      handleScrollToSelection: () => true,
    },
    onUpdate: ({ editor, transaction }) => {
      if (transaction.docChanged) {
        if (assets) hydrateImages(editor.view.dom, assets)
        update(editor.getJSON(), editor)
      }
    },
    onSelectionUpdate: ({ editor }) => selection?.(editor),
    onCreate: ({ editor }) => {
      if (editor.isDestroyed) return
      if (assets) hydrateImages(editor.view.dom, assets)
      ready?.(editor)
    },
  })
  return instance
}
export function pagesIn(root) {
  return Math.max(1, $$('.rm-page-break', root).length)
}
export function adjustBreaks(editor, page, zoom) {
  if (!editor || editor.isDestroyed) return
  const root = editor.view.dom
  const origin = root.getBoundingClientRect().top
  const [, h] = wordSize(page)
  const top = $('.rm-first-page-header', root)?.offsetHeight || wordMargins(page).top
  let changed = false
  for (const marker of $$('.manual-break', root)) {
    const y = (marker.getBoundingClientRect().top - origin) / zoom
    const next = (Math.floor(y / (h + GAP)) + 1) * (h + GAP) + top
    const height = Math.max(1, Math.round(next - y))
    if (Math.abs(marker.offsetHeight - height) > 1) {
      marker.style.height = height + 'px'
      changed = true
    }
  }
  if (changed) editor.view.dispatch(editor.state.tr.setMeta('pandaBreak', true))
}
export function setSelection(editor, from, to = from) {
  const { doc, tr } = editor.state
  const max = doc.content.size
  const start = doc.resolve(clamp(from, 0, max)),
    end = doc.resolve(clamp(to, 0, max))
  editor.view.dispatch(tr.setSelection(TextSelection.between(start, end)))
}
export function findMatches(editor, term) {
  const query = term.toLowerCase(),
    matches = []
  if (!query) return []
  editor.state.doc.descendants((node, pos) => {
    if (!node.isTextblock) return
    const text = node.textBetween(0, node.content.size, '', '\uFFFC').toLowerCase()
    for (let i = text.indexOf(query); i >= 0; i = text.indexOf(query, i + query.length)) {
      matches.push({ from: pos + 1 + i, to: pos + 1 + i + query.length })
    }
    return false
  })
  return matches
}
export function replaceMatches(editor, matches, value) {
  const tr = editor.state.tr
  for (const { from, to } of [...matches].reverse()) {
    if (value) tr.insertText(value, from, to)
    else tr.delete(from, to)
  }
  editor.view.dispatch(tr)
}
export function changeCase(editor, action) {
  const {
    selection: { from, to },
    tr,
    doc,
  } = editor.state
  const replacements = []
  doc.nodesBetween(from, to, (node, pos) => {
    if (!node.isText) return
    const a = Math.max(pos, from),
      b = Math.min(pos + node.text.length, to)
    const text = node.text.slice(a - pos, b - pos)
    const result =
      action === 'upper'
        ? text.toLocaleUpperCase()
        : action === 'lower'
          ? text.toLocaleLowerCase()
          : text.toLocaleLowerCase().replace(/(^|\s)\p{L}/gu, (m) => m.toLocaleUpperCase())
    replacements.push([a, b, result, node.marks])
  })
  for (const [a, b, text, marks] of replacements.reverse()) {
    if (text) tr.replaceWith(a, b, editor.schema.text(text, marks))
  }
  editor.view.dispatch(tr)
}
