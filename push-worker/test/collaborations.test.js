import {test} from 'node:test';
import assert from 'node:assert/strict';
import {inspect,previewBooks} from '../src/collaboration-contract.js';
import {folderId,scanFolder,checkFiles} from '../src/drive-metadata.js';
import {collaborations} from '../src/collaborations.js';
import {fixture} from './sqlite.js';

const chapter={number:1,title:'Intro',driveFileId:'sampleFile01',startPage:1,endPage:8,topics:[]};
const book={year:2,subject:'Subject',title:'Title',author:null,edition:null,chapters:[chapter]};
const doc={format:'notepanda-import',version:'1.0',type:'collaboration',collaboration:{name:'Partner',books:[book]},warnings:[]};
function withChapters(...chapters){
  return {...doc,collaboration:{name:'Partner',books:[{...book,chapters}]}};
}
test('strict import schema rejects policy injection, duplicates and page conflicts',()=>{
  assert.equal(inspect(doc).counts.chapters,1);
  for(const bad of [{...doc,version:'2.0'},{...doc,policy:{}},withChapters({...chapter,allowShare:true}),
    withChapters({...chapter,topics:[{}]}),withChapters({...chapter,startPage:9}),
    withChapters({...chapter,driveFileId:'https://example.org'}),withChapters(chapter,chapter),
    withChapters(chapter,{...chapter,number:2,startPage:9,endPage:12}),
    withChapters(chapter,{...chapter,number:2,driveFileId:null,startPage:8,endPage:9}),
    {...doc,collaboration:{name:'X',books:[book,book]}}])assert.throws(()=>inspect(bad));
  assert.match(inspect(withChapters({...chapter,driveFileId:null})).pending[0],/books\[0\].chapters\[0\].driveFileId/);
  assert.equal(previewBooks(doc,1).length,0);
  assert.ok(!JSON.stringify(previewBooks(doc,2)).includes(chapter.driveFileId));
});
const root='rootFolder01',sub='bookFolder01';
const folder={id:sub,mimeType:'application/vnd.google-apps.folder',trashed:false,parents:[root]};
const file={id:chapter.driveFileId,name:'Chapter 10.pdf',mimeType:'application/pdf',parents:[sub],
  trashed:false,capabilities:{canDownload:true},size:'123',version:'4'};
test('Drive metadata scan checks folder boundary, pagination, sorting and inaccessible PDFs',async()=>{
  assert.equal(folderId('https://drive.google.com/drive/u/0/folders/'+sub+'?usp=sharing'),sub);
  assert.throws(()=>folderId('https://drive.google.com.evil.test/drive/folders/'+sub));
  const get=async(id,p)=>id===sub?folder:id===file.id?file:p.pageToken?
    {files:[file,{...file,id:'sampleFile02',name:'Chapter 2.pdf'},{...file,id:'sampleFile03',mimeType:'image/png'}]}:
    {files:[file],nextPageToken:'next'};
  const result=await scanFolder(get,root,sub);
  assert.deepEqual(result.files.map(f=>f.name),['Chapter 2.pdf','Chapter 10.pdf']);
  assert.equal(result.warnings.length,2);
  assert.equal((await checkFiles(get,root,inspect(doc).files))[0].size,123);
  await assert.rejects(scanFolder(get,'outsideRoot',sub));
  await assert.rejects(checkFiles(async()=>({...file,trashed:true}),root,inspect(doc).files));
  await assert.rejects(scanFolder(async id=>id?folder:{files:[],nextPageToken:'same'},root,sub));
});
test('owner revisions are atomic, draft-only, recoverable and fail closed without Drive',async t=>{
  const {sql,db}=fixture();
  t.after(()=>sql.close());
  const call=(body,uid='owner')=>collaborations(new Request('https://worker.invalid/',{method:'POST',body:JSON.stringify(body)}),
    {DB:db,ADMIN_UID:'owner'},{uid},(data,status)=>Response.json(data,{status}));
  const first={operation:'draft',base:0,id:'partner-a',document:doc};
  assert.equal((await call(first,'student')).status,403);
  assert.equal((await call({...first,allowExport:true})).status,422);
  assert.equal((await call({operation:'publish'})).status,422);
  assert.equal((await call({operation:'list',extra:'x'.repeat(131072)})).status,413);
  assert.equal((await (await call(first)).json()).revision,1);
  assert.equal((await (await call({...first,base:1})).json()).revision,1);
  assert.equal((await call(first)).status,409);
  assert.equal((await call({id:first.id,base:1,operation:'verify'})).status,503);
  const archive={id:first.id,base:1,operation:'archive'};
  const race=await Promise.all([call(archive),call(archive)]);
  assert.deepEqual(race.map(r=>r.status).sort(),[200,409]);
  assert.equal((await call({...first,base:2})).status,422);
  assert.equal((await call({...archive,base:2,operation:'restore',source:1})).status,200);
  const saved=await (await call({id:first.id,operation:'read'})).json();
  assert.equal(saved.history.length,3);
  assert.equal(saved.state,'draft');
  assert.deepEqual(saved.document,doc);
  assert.equal((await (await call({operation:'list'})).json()).items.length,1);
});

test('metadata-only OAuth exchange and verification persist no bearer or signer',async t=>{
  const {generateKeyPair,exportPKCS8,decodeJwt}=await import('jose');
  const {privateKey}=await generateKeyPair('RS256',{extractable:true});
  const {sql,db}=fixture();
  t.after(()=>sql.close());
  const env={DB:db,ADMIN_UID:'owner',DRIVE_ROOT_ID:root,
    DRIVE_CLIENT_EMAIL:'reader@example.invalid',DRIVE_PRIVATE_KEY:await exportPKCS8(privateKey)};
  const token='test-metadata-token';
  t.mock.method(globalThis,'fetch',async(url,init)=>{
    assert.equal(init.redirect,'error');
    if(url==='https://oauth2.googleapis.com/token'){
      const claims=decodeJwt(init.body.get('assertion'));
      assert.equal(claims.scope,'https://www.googleapis.com/auth/drive.metadata.readonly');
      assert.equal(claims.iss,env.DRIVE_CLIENT_EMAIL);
      return Response.json({access_token:token});
    }
    assert.equal(url.origin,'https://www.googleapis.com');
    assert.equal(url.searchParams.has('alt'),false);
    assert.equal(init.headers.Authorization,'Bearer '+token);
    return Response.json(url.pathname.endsWith(sub)?folder:url.pathname.endsWith(file.id)?file:{files:[file]});
  });
  const call=async body=>{
    const response=await collaborations(new Request('https://worker.invalid/',{method:'POST',body:JSON.stringify(body)}),
      env,{uid:'owner'},(data,status)=>Response.json(data,{status}));
    assert.equal(response.status,200);
    return response.json();
  };
  assert.equal((await call({operation:'scan',folder:sub})).files[0].id,file.id);
  const id='partner-b';
  await call({operation:'draft',base:0,id,document:doc});
  await call({operation:'verify',base:1,id});
  const saved=await call({operation:'read',id});
  assert.equal(saved.state,'checked');
  assert.equal(saved.metadata[0].version,file.version);
  const rows=JSON.stringify(sql.prepare('SELECT * FROM collaboration_revisions').all());
  for(const secret of [token,env.DRIVE_CLIENT_EMAIL,'PRIVATE KEY'])assert.ok(!rows.includes(secret));
});
