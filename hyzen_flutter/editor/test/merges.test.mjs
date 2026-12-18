import test from 'node:test'
import assert from 'node:assert/strict'
import { spanGrid, fractions } from '../src/table-spans.js'
test('table spans cannot conceal text, cross headers, overlap or overflow', () => {
  const rows = [
    ['Title', ''],
    ['Data', ''],
    ['', ''],
  ]
  for (const merges of [
    [[0, 0, 2, 1]],
    [[0, 0, 1, 3]],
    [
      [1, 0, 2, 2],
      [2, 0, 1, 2],
    ],
    [[1, 0, 1, 0]],
  ])
    assert.throws(() => spanGrid({ rows, merges }))
  assert.throws(() => spanGrid({ rows: [['A', 'B']], merges: [[0, 0, 1, 2]] }))
  assert.deepEqual(spanGrid({ rows, merges: [[1, 0, 2, 2]] })[2][1], [1, 0, 2, 2])
  assert.deepEqual(fractions({ widths: [1, 3] }), [0.25, 0.75])
})
