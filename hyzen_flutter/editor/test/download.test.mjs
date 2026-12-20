import test from 'node:test'
import assert from 'node:assert/strict'
import { pageNumbers } from '../src/download.js'
test('Slide ranges preserve order and reject partial or out-of-bounds input', () => {
  assert.deepEqual(pageNumbers('3, 1-3, 6', 6), [2, 0, 1, 5])
  for (const text of ['', '1,', '2-1', '0', '1,5', '1-99999999999', '2x'])
    assert.equal(pageNumbers(text, 4), null)
})
