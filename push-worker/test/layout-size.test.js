import test from 'node:test';
import assert from 'node:assert/strict';
import {fixture} from './sqlite.js';
import {studyLayout, layoutError} from '../src/study-layout.js';

test('resized Study cards persist for new readers and retain legacy fallback', async t => {
  const {db,sql}=fixture();
  t.after(()=>sql.close());
  const card={id:'notes',type:'card',title:'Notes',subtitle:'',action:'notes',
    tone:'yellow',span:2,year:0,visible:true,start:null,end:null,widthPercent:72,minHeight:213};
  for(const invalid of [{minHeight:95},{minHeight:481},{widthPercent:49},{widthPercent:101},{widthPercent:'72'}]){
    assert.ok(layoutError([{...card,...invalid}],true));
  }
  const call=(path,data,sized=false)=>studyLayout(new Request('https://worker.invalid/v1/'+path,
    {method:'POST',headers:{Accept:sized?'application/json; sizes=1':'application/json'},body:JSON.stringify(data)}),
    {DB:db,ADMIN_UID:'owner'},{uid:path==='study'?'reader':'owner'},(body,status=200)=>({body,status}));
  const saved=await call('admin/study',{operation:'publish',base:0,blocks:[card]});
  assert.equal(saved.status,200);
  const legacy=(await call('study',{})).body;
  assert.equal(legacy.blocks[0].span,2);
  assert.equal('widthPercent' in legacy.blocks[0],false);
  assert.equal('minHeight' in legacy.blocks[0],false);
  const sized=(await call('study',{known:legacy.tag},true)).body;
  assert.deepEqual(sized.blocks,[card]);
  assert.equal((await call('study',{known:sized.tag},true)).body.unchanged,true);
});
