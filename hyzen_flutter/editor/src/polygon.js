// The same quadratic segments drive the SVG preview and editable DrawingML path.
export function polygon(o) {
  const n = Math.max(3, Math.min(32, Math.round(o.sides) || 3))
  const points = Array.from({ length: n }, (_, i) => [
    Math.sin((i * 2 * Math.PI) / n),
    -Math.cos((i * 2 * Math.PI) / n),
  ])
  for (const dim of [0, 1]) {
    const axis = points.map((p) => p[dim]),
      low = Math.min(...axis),
      span = Math.max(...axis) - low
    for (const p of points) p[dim] = ((p[dim] - low) * 100) / span
  }
  const t = Math.min(0.5, Math.max(0, (o.radius || 0) / 100))
  const near = (p, q) => p.map((v, d) => v + (q[d] - v) * t)
  return points.map((p, i) => [near(p, points[(i + n - 1) % n]), p, near(p, points[(i + 1) % n])])
}
