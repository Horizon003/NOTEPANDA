import test from 'node:test'
import assert from 'node:assert/strict'
import {gaps,spacingTargets,nearest,snapSize} from '../src/guides.js'
test('equal gaps, matching sizes, opposite anchor and snapping disabled',()=>{
 assert.deepEqual(gaps([[100,30],[10,40]],20),[65,-60,180])
 assert.equal(nearest(65.2,[65],0),null)
 assert.equal(nearest(65.2,[65],1),65)
 const box={original:60,live:72}
 assert.deepEqual(snapSize(40,box,-1,[30],[],'smart',4,20),[70,30])
 assert.deepEqual(snapSize(40,box,1,[],[74],'smart',4,20),[74,114])
 assert.deepEqual(snapSize(40,box,-1,[30],[],'grid',4,20),[80,20])
 assert.deepEqual(snapSize(40,box,-1,[30],[],'free',4,20),[72,null])
})

test('spacing ignores objects in other rows or columns', () => {
  const group = {x: 0, y: 0, w: 20, h: 20}
  const items = [10, 100].map(x => ({x, y: 1, w: 30, h: 12}))
  items.push({x: 65, y: 300, w: 25, h: 12})
  assert.deepEqual(spacingTargets(items, group, true), gaps([[10,30],[100,30]],20))
  assert.deepEqual(spacingTargets(items, group, false), [])
})

test('grid does not match a neighbour when its nearest line collapses the object', () => {
  assert.deepEqual(snapSize(20,{original:20,live:9},1,[],[10],'grid',3,20),[9,null])
})
