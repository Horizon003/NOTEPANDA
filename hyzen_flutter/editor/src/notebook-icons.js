// Original two-tone dock glyphs. Each pair is a yellow fill and a pen stroke.
const glyphs = {
  design: ['M4 5h16v6H4Z','M4 3h16q2 0 2 2v14q0 2-2 2H4q-2 0-2-2V5q0-2 2-2ZM2 11h20M10 11v10'],
  elements: ['M13 7a4.5 4.5 0 1 0 9 0a4.5 4.5 0 1 0-9 0','M4 3h5q1 0 1 1v5q0 1-1 1H4q-1 0-1-1V4q0-1 1-1ZM13 7a4.5 4.5 0 1 0 9 0a4.5 4.5 0 1 0-9 0M6.5 13 11 21H2ZM17 14v7m-3.5-3.5h7'],
  textBox: ['M4 4h16v5H4Z','M4 9V4h16v5M12 5v15M8 20h8'],
  images: ['M3 18l6-7 5 5 3-3 4 5v2H3Z','M6 3h12q3 0 3 3v12q0 3-3 3H6q-3 0-3-3V6q0-3 3-3ZM3 18l6-7 5 5 3-3 4 5M14 8a1.5 1.5 0 1 0 3 0a1.5 1.5 0 1 0-3 0'],
  layout: ['M6 6h12v8H6Z','M3 3h18v14H3ZM2 3h20M12 17v4M8 21h8M7 13l3-4 3 2 4-5'],
  shape: ['M3 13a5 5 0 1 0 10 0a5 5 0 1 0-10 0','M3 13a5 5 0 1 0 10 0a5 5 0 1 0-10 0M8 8V4h13v13h-6'],
  symbol: ['M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1Z','M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1Z'],
  line: ['M2 16h6v6H2ZM16 2h6v6h-6Z','M2 16h6v6H2ZM16 2h6v6h-6ZM8 16l8-8'],
  arrow: ['M9 5h10v10Z','M4 20 19 5M9 5h10v10'],
  table: ['M2 4h20v6H2Z','M2 4h20v16H2ZM2 10h20M2 15h20M9 10v10'],
  chart: ['M9 3h6v18H9Z','M3 21V11h6v10M9 21V3h6v18M15 21V8h6v13M2 21h20'],
  insert: ['M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0','M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 8v8M8 12h8'],
  layers: ['M2 7l10-5 10 5-10 5Z','M2 7l10-5 10 5-10 5ZM2 12l10 5 10-5M2 17l10 5 10-5'],
  format: ['M3 17h18v5H3Z','M5 16 11 3h2l6 13M8 11h8M4 20h16'],
  align: ['M3 4h18v4H3Z','M3 6h18M3 11h12M3 16h18M3 21h11'],
  file: ['M13 2v7h7Z','M5 2h8l7 7v13H5ZM13 2v7h7M9 13h7M9 17h5'],
}
glyphs.text = glyphs.textBox

export function decorateTool(node, key) {
  const paths = glyphs[key]
  const svg = node.querySelector('svg')
  if (!svg || !paths) return
  svg.outerHTML = `<svg class="np-glyph" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path fill="var(--notebook)" d="${paths[0]}"/><path stroke="currentColor" d="${paths[1]}"/></svg>`
}
