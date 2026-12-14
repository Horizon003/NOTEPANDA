export const pt = (px) => Math.round(parseFloat(px) * 75) / 100
export const hex = (value, fallback = '242431') => {
  const s = (value || '').toString().trim().replace(/^#/, '')
  if (/^[a-f0-9]{6}$/i.test(s)) return s.toUpperCase()
  if (/^[a-f0-9]{3}$/i.test(s))
    return s
      .split('')
      .map((c) => c + c)
      .join('')
      .toUpperCase()
  const rgb = s.match(/^rgba?\((\d+),\s*(\d+),\s*(\d+)/i)
  if (rgb)
    return rgb
      .slice(1, 4)
      .map((x) => Number(x).toString(16).padStart(2, '0'))
      .join('')
      .toUpperCase()
  return fallback
}
export const clean = (text) =>
  String(text || '').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '')
export function inlineValues(node, base) {
  const marks = Object.fromEntries((node.marks || []).map((m) => [m.type, m.attrs || {}]))
  const style = marks.textStyle || {}
  const a = marks.link?.href
  return {
    color: hex(style.color || base.color),
    font: style.fontFamily || base.family || 'Arial',
    size: pt(style.fontSize || base.fontSize || 16),
    bold: !!(marks.bold || base.bold),
    italic: !!marks.italic,
    underline: !!(marks.underline || marks.link),
    strike: !!marks.strike,
    super: !!marks.superscript,
    sub: !!marks.subscript,
    highlight:
      marks.highlight || style.backgroundColor
        ? hex(marks.highlight?.color || style.backgroundColor, 'FFE977')
        : null,
    href: a && /^(https?:\/\/|mailto:)/i.test(a) ? a : null,
  }
}
export const imageBytes = (source) => Uint8Array.from(atob(source.split(',')[1]), (c) => c.charCodeAt(0))
