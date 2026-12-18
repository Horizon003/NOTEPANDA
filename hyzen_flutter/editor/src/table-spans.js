// Each covered cell remains present but empty in the editable grid. An
// occupied cell must be explicitly moved before a merge can cover it.
export function spanGrid({ rows, merges = [], widths }) {
  const n = rows[0].length
  if (
    widths &&
    (!Array.isArray(widths) ||
      widths.length !== n ||
      !widths.every((v) => Number.isFinite(v) && v > 0 && v <= 1280))
  )
    throw Error('Provide one positive width per table column.')
  if (!Array.isArray(merges)) throw Error('Expected a list of table merges.')
  const result = rows.map(() => Array(n))
  for (const m of merges) {
    if (!Array.isArray(m) || m.length !== 4 || !m.every(Number.isInteger))
      throw Error('Provide row, column, row span and column span for each merge.')
    const [r, c, h, w] = m
    if (r < 0 || c < 0 || w < 1 || h < 1 || r + h > rows.length || c + w > n || (!r && h > 1))
      throw Error('Merge within the table and keep its header separate.')
    for (let y = r; y < r + h; y++)
      for (let x = c; x < c + w; x++) {
        if (result[y][x] || ((r !== y || c !== x) && rows[y][x] !== ''))
          throw Error('Merge would hide content or overlap another merge. Move that text first.')
        result[y][x] = m
      }
  }
  return result
}
export function fractions(o) {
  const weights = o.widths || o.rows[0].map(() => 1)
  const total = weights.reduce((a, b) => a + b, 0)
  return weights.map((n) => n / total)
}
