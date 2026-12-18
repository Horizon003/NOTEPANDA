import test from 'node:test'
import assert from 'node:assert/strict'
import {gaps,nearest,snapSize} from '../src/guides.js'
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
