import { CellSelection, TableMap, cellAround } from '@tiptap/pm/tables'
import { TextSelection } from '@tiptap/pm/state'
import { contentWidth, fontList, clamp, ink, uid } from './model.js'
import { dialog, button, el, choose, ask, colorChoice, fields, notice } from './ui.js'
import { findMatches, replaceMatches, changeCase, setSelection } from './rich.js'
import { native } from './bridge.js'

const styles = [
  { role: 'title', name: 'Document title', level: 1, size: 42, after: 14 },
  { role: 'subtitle', name: 'Subtitle', size: 23, ink: '#505263', after: 14 },
  { role: 'heading1', name: 'Heading 1', level: 1, size: 36, after: 16 },
  { role: 'heading2', name: 'Heading 2', level: 2, size: 25, before: 20, after: 10 },
  { role: 'heading3', name: 'Heading 3', level: 3, size: 20, before: 16, after: 8 },
  { role: 'normal', name: 'Normal text', size: 16, after: 12 },
]
const num = (label, value, min, max, step = 1) => [
  label,
  value,
  'number',
  { required: true, min, max, step },
]
const selectedCell = (editor) => {
  const sel = editor.state.selection
  return sel.$anchorCell || cellAround(sel.$from)
}
const selectionInfo = (editor) => {
  const cell = selectedCell(editor)
  if (!cell) return null
  const start = cell.start(-1),
    table = cell.node(-1),
    map = TableMap.get(table)
  const rect = map.findCell(cell.pos - start)
  return { cell, start, table, map, rect }
}
export class TextTools {
  constructor(toolbar) {
    this.toolbar = toolbar
    this.s = toolbar.s
  }
  get editor() {
    return this.s.activeEditor
  }
  get paragraph() {
    return this.editor?.state.selection.$from.parent.attrs || {}
  }
  get fontSize() {
    const size = this.editor?.getAttributes('textStyle').fontSize
    const block = this.paragraph
    return (
      parseFloat(size) ||
      block.size ||
      this.s.object?.fontSize ||
      [16, 36, 25, 20][block.level || 0]
    )
  }
  run(action, { focus = true } = {}) {
    const ed = this.editor
    if (!ed || ed.isDestroyed || this.s.move) return
    this.s.formatting = true
    try {
      const chain = ed.chain()
      if (focus) chain.focus(undefined, { scrollIntoView: false })
      const ok = action(chain, ed).run()
      if (!ok) notice('Select compatible content to apply this change.')
    } finally {
      this.s.formatting = false
    }
    this.toolbar.sync()
  }
  // A caret inside existing text formats that paragraph. Keep explicit ranges
  // and empty paragraphs as-is so typing and multi-paragraph edits still work.
  applyType(action, options) {
    this.run((chain, ed) => {
      const selection = ed.state.selection
      const { $from } = selection
      if (selection.empty && $from.parent.isTextblock && $from.parent.content.size) {
        chain.setTextSelection({ from: $from.start(), to: $from.end() })
        return action(chain).setTextSelection(selection.from)
      }
      return action(chain)
    }, options)
  }
  block(attrs) {
    this.run((chain) =>
      chain.updateAttributes('paragraph', attrs).updateAttributes('heading', attrs),
    )
  }
  format(add) {
    const e = this.editor
    if (!e) return
    const control = el('label', 'size-control', this.toolbar.controls)
    const reading = el('span', '', control)
    const range = el('input', '', control)
    range.type = 'range'
    range.min = 5
    range.max = 180
    range.step = 0.5
    range.setAttribute('aria-label', 'Text size in points')
    const sync = () => {
      const value = Math.round(this.fontSize * 1.5) / 2
      range.value = value
      reading.textContent = value + ' pt'
    }
    this.toolbar.watch.push(sync)
    let group
    range.oninput = () => {
      const px = Math.round((Number(range.value) * 400) / 3) / 100
      group ??= uid()
      this.s.formatGroup = group
      try {
        this.applyType((c) => c.setFontSize(px + 'px'), { focus: false })
      } finally {
        this.s.formatGroup = null
      }
    }
    range.onchange = range.onpointercancel = () => {
      group = null
    }
    sync()
    const active = (mark) => () => e.isActive(mark)
    const toggle = (name, mark, command, letter) =>
      add(name, () => this.run((c) => c[command]()), '', { active: active(mark), letter })
    if (this.s.word && !this.s.object) add('Styles', () => this.style(), 'style')
    add('Font', () => this.font(), 'typeface')
    add('Font size', () => this.size(), '', {
      letter: () => Math.round(this.fontSize * 0.75 * 2) / 2 + ' pt',
    })
    toggle('Bold', 'bold', 'toggleBold', 'B')
    toggle('Italic', 'italic', 'toggleItalic', 'I')
    toggle('Underline', 'underline', 'toggleUnderline', 'U')
    add('Text color', () => this.color(false), 'palette')
    add('Highlight', () => this.color(true), 'edit')
    add('Larger', () => this.size(1), 'insert')
    add('Smaller', () => this.size(-1), 'minus')
    toggle('Strikethrough', 'strike', 'toggleStrike', 'S')
    add('Superscript', () => this.run((c) => c.unsetSubscript().toggleSuperscript()), '', {
      active: active('superscript'),
      letter: 'x²',
    })
    add('Subscript', () => this.run((c) => c.unsetSuperscript().toggleSubscript()), '', {
      active: active('subscript'),
      letter: 'x₂',
    })
    add('Case', () => this.case(), '', { letter: 'Aa' })
    add('Clear format', () => this.clear(), 'close')
    add('Paragraph', () => this.toolbar.show('paragraph'), 'align')
  }
  paragraphPanel(add) {
    const ed = this.editor
    if (!ed) return
    for (const key of ['left', 'center', 'right', 'justify']) {
      add(
        key === 'justify' ? 'Justify' : 'Align ' + key,
        () => this.run((c) => c.setTextAlign(key)),
        key,
        { active: () => ed.isActive({ textAlign: key }) },
      )
    }
    add('Spacing', () => this.spacing(), 'spacing')
    add('Bullets', () => this.run((c) => c.toggleBulletList()), 'list', {
      active: () => ed.isActive('bulletList'),
    })
    add('Numbers', () => this.run((c) => c.toggleOrderedList()), '', {
      active: () => ed.isActive('orderedList'),
      letter: '1.',
    })
    add('Indent', () => this.indent(1), 'indent')
    add('Outdent', () => this.indent(-1), 'indent', { mirror: true })
    add('Link', () => this.link(), 'link', { active: () => ed.isActive('link') })
    add('Edit text', () => this.toolbar.show('edit'), 'edit')
  }
  edit(add) {
    const ed = this.editor
    if (!ed) return
    add('Select all', () => this.run((c) => c.selectAll()), 'text')
    for (const op of ['Copy', 'Cut', 'Paste']) add(op, () => this.clipboard(op), '', { letter: op })
    add('Find & replace', () => this.find(), 'find')
    add('Link', () => this.link(), 'link')
    add('Symbols', () => this.symbol(), 'symbol')
    add('Format', () => this.toolbar.show('format'), 'format')
  }
  async font() {
    const selected = await dialog('Font family', (body, done) => {
      const search = el('input', '', body)
      search.type = 'search'
      search.placeholder = 'Search fonts'
      search.setAttribute('aria-label', 'Search fonts')
      search.oninput = () => {
        for (const item of body.querySelectorAll('.font-sample')) {
          item.style.display = item.textContent
            .toLowerCase()
            .includes(search.value.toLowerCase().trim())
            ? ''
            : 'none'
        }
      }
      for (const name of fontList) {
        const b = button(name, () => done(name), '', 'choice font-sample')
        b.style.fontFamily = name
        body.append(b)
      }
    })
    if (selected) this.applyType((c) => c.setFontFamily(selected))
  }
  async size(delta) {
    const points = Math.round(this.fontSize * 0.75 * 2) / 2
    const value = delta
      ? clamp(points + delta, 5, 180)
      : await ask('Font size', points, 'Points', { type: 'number', min: 5, max: 180, step: 0.5 })
    if (value) this.applyType((c) => c.setFontSize(Math.round((Number(value) * 400) / 3) / 100 + 'px'))
  }
  async color(highlight) {
    const e = this.editor
    const value = await colorChoice(
      highlight ? 'Highlight' : 'Text color',
      e.getAttributes(highlight ? 'highlight' : 'textStyle').color || this.s.object?.color || ink,
      true,this.s,
    )
    if (value)
      this.applyType((c) =>
        highlight
          ? value === 'clear'
            ? c.unsetHighlight()
            : c.setHighlight({ color: value })
          : value === 'clear'
            ? c.unsetColor()
            : c.setColor(value),
      )
  }
  async case() {
    if (this.editor.state.selection.empty) {
      notice('Select text to change its case.')
      return
    }
    const value = await choose('Change case', [
      ['upper', 'UPPERCASE'],
      ['lower', 'lowercase'],
      ['title', 'Title Case'],
    ])
    if (value) {
      this.s.formatting = true
      try {
        changeCase(this.editor, value)
      } finally {
        this.s.formatting = false
      }
    }
  }
  clear() {
    const attrs = {
      role: null,
      font: null,
      size: null,
      ink: null,
      spacing: null,
      before: null,
      after: null,
      indent: null,
      textAlign: null,
    }
    this.run((c) => c.unsetAllMarks().clearNodes().updateAttributes('paragraph', attrs))
  }
  async style() {
    const model = this.s.model
    let style = await dialog('Paragraph style', (body, done) => {
      for (const item of [...styles, ...model.styles]) {
        const b = button(item.name, () => done(item), '', 'choice')
        Object.assign(b.style, {
          fontFamily: item.font || 'Arial',
          fontWeight: item.level ? 700 : 400,
          fontSize: clamp(item.size, 16, 30) + 'px',
        })
        body.append(b)
      }
      body.append(button('New paragraph style', () => done('new'), 'insert', 'choice', true))
    })
    if (!style) return
    if (style === 'new') {
      const data = await fields('Custom style', {
        name: ['Style name', '', 'text', { required: true, maxLength: 40 }],
        font: ['Font', 'Arial', fontList],
        size: num('Font size in points', 12, 5, 96, 0.5),
        ink: ['Text color', ink, 'color'],
        spacing: num('Line spacing', 1.5, 1, 4, 0.05),
        after: num('Space after in px', 12, 0, 160),
      })
      if (!data) return
      style = { ...data, role: 'custom' + uid().replace('-', ''), size: (data.size * 4) / 3 }
      this.s.edit(() => model.styles.push(style), 'meta')
    }
    const { name, level, ...attrs } = style
    this.run((chain, editor) => {
      const sel = editor.state.selection
      // Apply the named style to the whole paragraph, including text that
      // carried a template's explicit span formatting.
      const trFrom = sel.$from.start(),
        trTo = sel.$to.end()
      chain.setTextSelection({ from: trFrom, to: trTo }).unsetAllMarks()
      if (level) chain.setHeading({ level })
      else chain.setParagraph()
      return chain
        .updateAttributes(level ? 'heading' : 'paragraph', {
          font: null,
          size: null,
          ink: null,
          before: null,
          after: null,
          spacing: null,
          ...attrs,
        })
        .setTextSelection({ from: sel.from, to: sel.to })
    })
  }
  async spacing() {
    const attrs = this.paragraph
    const values = await fields('Paragraph spacing', {
      spacing: num(
        'Line spacing',
        Number(attrs.spacing) || this.s.object?.lineHeight || 1.4,
        0.75,
        5,
        0.01,
      ),
      before: num('Space before in px', attrs.before ?? 0, 0, 240),
      after: num('Space after in px', attrs.after ?? (this.s.object ? 0 : 12), 0, 240),
      indent: num('Left indent in px', attrs.indent || 0, 0, 400),
    })
    if (values) this.block(values)
  }
  indent(direction) {
    if (this.editor.isActive('listItem')) {
      this.run((c) => (direction > 0 ? c.sinkListItem('listItem') : c.liftListItem('listItem')))
    } else
      this.block({ indent: clamp((Number(this.paragraph.indent) || 0) + direction * 24, 0, 400) })
  }
  async link() {
    const e = this.editor,
      attrs = e.getAttributes('link')
    let href = await ask(
      'Hyperlink',
      attrs.href || 'https://',
      attrs.href ? 'Web or email address, clear to unlink' : 'Web or email address',
      { maxLength: 2000, empty: !!attrs.href },
    )
    if (href === null) return
    if (!href) {
      this.run((c) => c.extendMarkRange('link').unsetLink())
      return
    }
    if (!/^(https?:\/\/[^\s/]+|mailto:[^\s]+@[^\s]+)/i.test(href) || /\s/.test(href)) {
      notice('Enter a full https, http or mailto address.', true)
      return
    }
    if (e.state.selection.empty && !attrs.href) {
      const text = await ask('Link text', href, 'Display text', { maxLength: 2000 })
      if (text)
        this.run((c) =>
          c.insertContent({ type: 'text', text, marks: [{ type: 'link', attrs: { href } }] }),
        )
    } else this.run((c) => c.extendMarkRange('link').setLink({ href }))
  }
  async symbol() {
    const symbol = await dialog('Insert symbol', (body, done) => {
      const row = el('div', 'swatches', body)
      for (const s of [
        '©',
        '®',
        '™',
        '§',
        '†',
        '‡',
        '°',
        '×',
        '÷',
        '≤',
        '≥',
        '≈',
        '∑',
        '∞',
        '±',
        'Ω',
        'α',
        'β',
        'γ',
        'μ',
        'π',
        'Δ',
        'λ',
        '•',
        '✓',
        '→',
        '←',
        '—',
        '€',
        '£',
        '₹',
        '…',
      ]) {
        row.append(button(s, () => done(s)))
      }
    })
    if (symbol) this.run((c) => c.insertContent({ type: 'text', text: symbol }))
  }
  async find() {
    const ed = this.editor
    if (!ed) return
    const values = await fields('Find and replace', {
      term: ['Find', this.query || '', 'text', { required: true }],
      value: ['Replace with', this.replacement || ''],
      op: [
        'Action',
        'find',
        [
          ['find', 'Find next'],
          ['one', 'Replace next'],
          ['all', 'Replace all'],
        ],
      ],
    })
    if (!values) return
    this.query = values.term
    this.replacement = values.value
    const matches = findMatches(ed, values.term)
    if (!matches.length) {
      notice('No matches')
      return
    }
    const next = matches.find((m) => m.from >= ed.state.selection.to) || matches[0]
    if (values.op === 'find') {
      setSelection(ed, next.from, next.to)
      ed.commands.focus(undefined, { scrollIntoView: false })
      this.s.followCursor(ed)
      notice(matches.indexOf(next) + 1 + ' of ' + matches.length)
      return
    }
    const targets = values.op === 'all' ? matches : [next]
    this.s.formatting = true
    try {
      replaceMatches(ed, targets, values.value)
    } finally {
      this.s.formatting = false
    }
    notice('Replaced ' + targets.length + ' match' + (targets.length === 1 ? '' : 'es'))
  }
  async clipboard(op) {
    const ed = this.editor
    if (op === 'Paste') {
      const value = await native('paste')
      if (!value) {
        notice('No text on the clipboard.')
        return
      }
      this.run((c) =>
        c.insertContent(
          value
            .split(/\r?\n/)
            .flatMap((line, i) => [
              ...(i ? [{ type: 'hardBreak' }] : []),
              ...(line ? [{ type: 'text', text: line }] : []),
            ]),
        ),
      )
      return
    }
    const { from, to, empty } = ed.state.selection
    if (empty) {
      notice('Select text first.')
      return
    }
    const text = ed.state.doc.textBetween(from, to, '\n')
    if (!text) {
      notice('Select text to copy.')
      return
    }
    await native('copy', { text })
    if (op === 'Cut') this.run((c) => c.deleteSelection())
    notice(op === 'Copy' ? 'Copied' : 'Cut to clipboard')
  }
  async insertTable() {
    const size = await fields(
      'Insert table',
      {
        rows: num('Rows', 3, 1, 100),
        cols: num('Columns', 3, 1, 12),
        heading: [
          'First row',
          'yes',
          [
            ['yes', 'Header'],
            ['no', 'Normal row'],
          ],
        ],
      },
      'Insert',
    )
    if (!size) return
    this.run((c) =>
      c.insertTable({ rows: size.rows, cols: size.cols, withHeaderRow: size.heading === 'yes' }),
    )
    this.toolbar.show('table')
  }
  table(add) {
    const e = this.editor
    if (!e) return
    if (!e.isActive('table')) {
      add('Insert table', () => this.insertTable(), 'table')
      return
    }
    const command = (name, cmd, mark) =>
      add(name, () => this.run((c) => c[cmd]()), mark, { disabled: !e.can()[cmd]() })
    command('Add row', 'addRowAfter', 'insert')
    command('Add column', 'addColumnAfter', 'insert')
    add('Select row', () => this.selectCells('row'), 'align')
    add('Select column', () => this.selectCells('col'), 'layout')
    add('Select cells', () => this.selectCells('range'), 'grid')
    add('Cell style', () => this.cellDesign(), 'palette')
    add('Cell size', () => this.cellSize(), 'resize')
    command('Merge cells', 'mergeCells', 'group')
    command('Split cell', 'splitCell', 'grid')
    command('Header row', 'toggleHeaderRow', 'style')
    command('Delete row', 'deleteRow', 'minus')
    command('Delete column', 'deleteColumn', 'minus')
    add('Delete table', () => this.removeTable(), 'delete')
  }
  async removeTable() {
    if (
      await choose('Delete table?', [
        [true, 'Delete table', 'delete'],
        [false, 'Cancel'],
      ])
    )
      this.run((c) => c.deleteTable())
  }
  async selectCells(mode) {
    const e = this.editor,
      info = selectionInfo(e)
    if (!info) return
    const { start, map, cell, rect } = info
    let selection
    if (mode === 'row') selection = CellSelection.rowSelection(cell)
    else if (mode === 'col') selection = CellSelection.colSelection(cell)
    else {
      const values = await fields(
        'Select from current cell',
        {
          row: num('To row', rect.top + 1, 1, map.height),
          col: num('To column', rect.left + 1, 1, map.width),
        },
        'Select',
      )
      if (!values) return
      const end = start + map.map[(values.row - 1) * map.width + values.col - 1]
      selection = CellSelection.create(e.state.doc, cell.pos, end)
    }
    e.view.dispatch(e.state.tr.setSelection(selection))
    e.view.focus()
    this.toolbar.refresh()
  }
  async cellDesign() {
    const cell = selectedCell(this.editor)?.nodeAfter
    if (!cell) return
    const values = await fields('Cell style', {
      fill: ['Cell background', cell.attrs.fill || '#ffffff', 'color'],
      border: ['Border color', cell.attrs.border || '#b9b7c1', 'color'],
      align: ['Alignment', cell.attrs.align || 'left', ['left', 'center', 'right', 'justify']],
    })
    if (values)
      this.run((c) =>
        c
          .setCellAttribute('fill', values.fill)
          .setCellAttribute('border', values.border)
          .setCellAttribute('align', values.align)
          .setTextAlign(values.align),
      )
  }
  async cellSize() {
    const editor = this.editor,
      info = selectionInfo(editor)
    if (!info) return
    const { map, cell, rect, table, start } = info
    const max = contentWidth(this.s.model.page)
    const values = await fields('Row and column size', {
      width: num(
        'Column width in px',
        Math.round(cell.nodeAfter.attrs.colwidth?.[0] || max / map.width),
        16,
        max,
      ),
      height: num('Minimum row height in px', cell.nodeAfter.attrs.height || 44, 14, 600),
    })
    if (!values) return
    const { tr } = editor.state
    for (const p of new Set(map.map)) {
      const box = map.findCell(p)
      const node = table.nodeAt(p)
      const attrs = { ...node.attrs }
      if (box.top <= rect.top && box.bottom > rect.top) attrs.height = values.height
      if (box.left <= rect.left && box.right > rect.left) {
        attrs.colwidth = [...(attrs.colwidth || Array(box.right - box.left).fill(0))]
        attrs.colwidth[rect.left - box.left] = values.width
      }
      tr.setNodeMarkup(start + p, null, attrs)
    }
    this.s.formatting = true
    try {
      editor.view.dispatch(tr)
    } finally {
      this.s.formatting = false
    }
  }
  pageBreak(end = false) {
    this.run((chain, editor) => {
      if (end) chain.setTextSelection(editor.state.doc.content.size - 1)
      return chain.insertContent([{ type: 'pageBreak' }, { type: 'paragraph' }])
    })
    this.s.paginate()
  }
}
