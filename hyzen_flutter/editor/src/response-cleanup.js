// Only repair punctuation around data. Never evaluate a model's response.
// Ambiguous decks and incomplete strings must go back to the user.
export function cleanResponse(raw) {
  const text = raw.trim()
  const start = text.indexOf('{')
  if (start < 0 || /[\[\]}]/.test(text.slice(0, start))) return text
  let out = '',
    i = start
  const stack = []
  const closers = new Map([
    ['"', '"'],
    ["'", "'"],
    ['“', '”'],
    ['‘', '’'],
  ])
  while (i < text.length) {
    const c = text[i++]
    if (closers.has(c)) {
      const end = closers.get(c)
      let closed = false
      out += '"'
      while (i < text.length) {
        const ch = text[i++]
        if (ch === '\\') {
          const next = text[i++]
          out += next === "'" && c === "'" ? next : ch + next
        } else if (ch === end) {
          closed = true
          out += '"'
          break
        } else if (ch === '"') out += '\\"'
        else if (ch === '\n') out += '\\n'
        else if (ch === '\r') out += '\\r'
        else if (ch === '\t') out += '\\t'
        else out += ch
      }
      if (!closed) return text
      continue
    }
    if (c === '{' || c === '[') stack.push(c === '{' ? '}' : ']')
    if (c === '}' || c === ']') {
      if (stack.pop() !== c) return text
      if (!stack.length) {
        if (/[{}[\]]/.test(text.slice(i))) throw Error('Paste just one presentation at a time.')
        return out + c
      }
    }
    if (c === ',') {
      while (/\s/.test(text[i] || '')) i++
      if (text[i] === stack.at(-1)) continue
    }
    if (/[a-zA-Z_]/.test(c)) {
      const begin = i - 1
      while (/[\w]/.test(text[i] || '')) i++
      const name = text.slice(begin, i)
      while (/\s/.test(text[i] || '')) i++
      out += text[i] === ':' ? JSON.stringify(name) : name
      continue
    }
    out += c
  }
  // A complete slides array with only the outer brace missing is unambiguous.
  return stack.length === 1 && out.trimEnd().endsWith(']') ? out + '}' : text
}

// Accept common content-only spellings when the mapping is unambiguous.
// Leave conflicting fields in place so schema validation can report them.
export function normaliseSlides(data, repairs) {
  const deck = Array.isArray(data) ? { slides: data } : data
  if (!Array.isArray(deck?.slides) || deck.slides.length > 100) return data
  let changed = deck !== data
  for (const slide of deck.slides) {
    if (!slide || typeof slide !== 'object' || Array.isArray(slide)) continue
    for (const [key, field] of Object.entries({
      heading: 'title',
      content: 'text',
      body: 'text',
      bullets: 'text',
      speakerNotes: 'notes',
    })) {
      if (!(key in slide) || field in slide) continue
      slide[field] = slide[key]
      delete slide[key]
      changed = true
    }
    if (
      Array.isArray(slide.text) &&
      slide.text.length &&
      slide.text.every((t) => typeof t === 'string' && t.trim())
    ) {
      slide.text = slide.text.map((t) => '• ' + t).join('\n')
      changed = true
    }
  }
  if (!('title' in deck) && typeof deck.slides[0]?.title === 'string') {
    deck.title = deck.slides[0].title
    changed = true
  }
  if (changed && !repairs.length) repairs.push('Format adapted')
  return deck
}
