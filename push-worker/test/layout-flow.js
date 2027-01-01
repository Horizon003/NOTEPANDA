import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';

export async function layoutFlow(call,sql) {
  const admin='/v1/admin/study', study='/v1/study';
  const block={id:'notes',type:'card',title:'Notes',subtitle:'',action:'notes',
    tone:'mint',span:1,year:0,visible:true,start:null,end:null};
  const blocks=[block,{...block,id:'second',year:2},{...block,id:'first',year:1},
    {...block,id:'hidden',visible:false},{...block,id:'later',start:Date.now()+3600000},
    {...block,id:'expired',end:1}];
  const draft={base:0,operation:'draft',blocks};
  const grant={operation:'assign',base:0,uid:'reader',role:'reviewer'};
  assert.equal((await call(admin,'admin',grant)).status,200);
  assert.equal((await call(admin,'admin',grant)).status,409);
  assert.equal((await call(admin,'reader',{...grant,base:1,role:'publisher'})).status,403);
  assert.equal((await call(admin,'admin',{...grant,uid:'artist',role:'designer'})).status,200);
  assert.equal((await call(admin,'admin',{...grant,uid:'missing'})).status,404);
  const lookup=await (await call(admin,'admin',{operation:'lookup',uid:'reader'})).json();
  assert.equal(lookup.role,'reviewer');
  assert.equal((await call(admin,'student')).status,403);
  assert.equal((await call(admin,'student',draft)).status,403);
  assert.equal((await call(admin,'reader')).status,200);
  assert.equal((await call(admin,'reader',draft)).status,403);
  assert.equal((await call(admin,'artist',{...draft,operation:'publish'})).status,403);
  assert.equal((await call(admin,'artist',draft)).status,200);
  assert.equal((await (await call(study,'student',{})).json()).blocks,null);
  const publish={...draft,operation:'publish',base:1};
  const conflict=await Promise.all([call(admin,'admin',publish),call(admin,'admin',publish)]);
  assert.deepEqual(conflict.map(r=>r.status).sort(),[200,409]);
  assert.equal((await call(study,'student',{year:2})).status,400);
  const live=await (await call(study,'student',{})).json();
  assert.deepEqual(live.blocks.map(b=>b.id),['notes','first']);
  assert.equal(live.year,1);
  const same=await (await call(study,'student',{known:live.tag})).json();
  assert.equal(same.unchanged,true);
  assert.equal(same.blocks,undefined);
  for (const invalid of [[],[block,block],[{...block,year:6}],[{...block,start:2,end:1}],
      [{...block,action:'https://example.org'}],[{...block,allowShare:true}],
      [{...block,title:''}],[{...block,type:'script'}],[{...block,span:9}]]) {
    assert.equal((await call(admin,'admin',{...publish,base:2,blocks:invalid})).status,422);
  }
  assert.equal((await call(admin,'admin',{...publish,base:2,blocks:[block]})).status,200);
  assert.equal((await call(admin,'admin',{base:3,operation:'restore',source:1})).status,404);
  assert.equal((await call(admin,'admin',{base:3,operation:'restore',source:2})).status,200);
  sql.exec(readFileSync(new URL('../schema.sql',import.meta.url),'utf8'));
  const restored=await (await call(admin,'reader')).json();
  assert.deepEqual(restored.blocks,blocks);
  assert.deepEqual(restored.history.map(r=>r.operation),['restore','publish','publish','draft']);
  assert.equal((await call(admin,'admin',{...grant,base:1,role:'revoked'})).status,200);
  assert.equal((await call(admin,'reader')).status,403);
  assert.equal(sql.prepare('SELECT COUNT(*) AS n FROM study_layout_grants').get().n,3);
  assert.equal(sql.prepare('SELECT actor FROM study_layout_versions WHERE revision=1').get().actor,'artist');
}
