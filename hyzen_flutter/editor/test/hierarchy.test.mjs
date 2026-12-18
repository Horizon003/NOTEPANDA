import test from 'node:test'
import assert from 'node:assert/strict'
import {makeGroup,ungroup,normalizeGroups,pathOf,arranged,reorderBlock} from '../src/hierarchy.js'
import {copyObjects} from '../src/model.js'
test('nested sibling movement and ungroup preserve child properties',()=>{
 const [a,b,c,d,e]=[1,2,3,4,5].map(id=>({id,angle:id*45,x:id*100,crop:[.1,.2,.6,.4]}))
 const list=[a,b,c,d,e],original=structuredClone(list)
 makeGroup(list,[a,b])
 makeGroup(list,[c,d])
 makeGroup(list,[a,b,c,d])
 assert.deepEqual(arranged(list,[a,b],'front'),[c,d,a,b,e])
 assert.deepEqual(arranged(list,[a],'front'),[b,a,c,d,e])
 assert.deepEqual(arranged(list,[e],'down'),[e,a,b,c,d])
 const clone=copyObjects(list)
 assert.equal(pathOf(clone[0]).length,2)
 assert.notEqual(pathOf(clone[0])[1],pathOf(a)[1])
 assert.equal(pathOf(clone[0])[1],pathOf(clone[1])[1])
 assert.throws(()=>makeGroup(list,[a,e]))
 ungroup(list,a)
 ungroup(list,a)
 ungroup(list,c)
 assert.deepEqual(list,original)
})
test('dragging cannot split locked groups or leave stale singletons',()=>{
 const list=[{id:1,group:'pair'},{id:2,group:'pair',locked:true},{id:3}]
 assert.equal(reorderBlock(list,list[0],list[2]),false)
 list.splice(1,1)
 normalizeGroups(list)
 assert.equal(list[0].group,undefined)
})
