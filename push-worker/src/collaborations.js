import {ImportProblem,inspect,previewBooks,schema} from './collaboration-contract.js';
import {driveClient,folderId,scanFolder,checkFiles} from './drive-metadata.js';

async function bodyOf(request){
  const reader=request.body?.getReader();
  const limit=131072;
  if(!reader)throw new ImportProblem('Missing request.',400);
  const bytes=new Uint8Array(limit);
  let size=0;
  while(true){
    const {done,value}=await reader.read();
    if(done)break;
    if(size+value.length>limit){
      await reader.cancel();
      throw new ImportProblem('Import exceeds 128 KiB.',413);
    }
    bytes.set(value,size);
    size+=value.length;
  }
  try {
    const data=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes.subarray(0,size)));
    if(data && typeof data==='object'&&!Array.isArray(data))return data;
  } catch { /* no exception details in API responses */ }
  throw new ImportProblem('Expected a JSON object.',400);
}

export async function collaborations(request,env,user,reply){
  const requestId=crypto.randomUUID();
  const send=(body,status=200)=>reply({requestId,...body},status);
  if(!user.uid||user.uid!==env.ADMIN_UID)return send({error:'Owner access required.'},403);
  try {
    if(request.method!=='POST')return send({error:'Use POST.'},405);
    const data=await bodyOf(request);
    const {operation,id,base,year}=data;
    const db=env.DB;
    function fields(...allowed){
      if(Object.keys(data).some(k=>k!=='operation'&&!allowed.includes(k)))
        throw new ImportProblem('Unexpected request field.');
    }
    if(operation==='list'){
      fields('offset');
      const offset=data.offset??0;
      if(!Number.isSafeInteger(offset)||offset<0)throw new ImportProblem('Invalid offset.');
      const rows=await db.prepare(`SELECT c.id,c.name,c.state,c.revision,c.created_at FROM collaboration_revisions c
        WHERE c.revision=(SELECT MAX(revision) FROM collaboration_revisions WHERE id=c.id)
        ORDER BY c.created_at DESC,c.id LIMIT 21 OFFSET ?`).bind(offset).all();
      return send({items:rows.results.slice(0,20),more:rows.results.length>20});
    }
    if(operation==='schema'){fields();return send({schema});}
    if(operation==='scan'){
      fields('folder');
      const folder=folderId(data.folder);
      return send(await scanFolder(await driveClient(env),env.DRIVE_ROOT_ID,folder));
    }
    if(operation==='preview'){
      fields('document','year');
      if(!Number.isInteger(year)||year<1||year>5)throw new ImportProblem('Choose year 1–5.');
      const {counts,pending}=inspect(data.document);
      return send({counts,pending,books:previewBooks(data.document,year)});
    }
    if(!['read','draft','verify','archive','restore'].includes(operation))throw new ImportProblem('Unsupported operation.');
    if(typeof id!=='string'||!/^[a-z0-9][a-z0-9-]{2,63}$/.test(id))throw new ImportProblem('Use a 3–64 character lowercase ID with letters, digits and hyphens.');
    const head=await db.prepare('SELECT * FROM collaboration_revisions WHERE id=? ORDER BY revision DESC LIMIT 1').bind(id).first();
    if(operation==='read'){
      fields('id');
      if(!head)return send({error:'Draft not found.'},404);
      const versions=await db.prepare('SELECT revision,state,created_at FROM collaboration_revisions WHERE id=? AND revision<=? ORDER BY revision DESC LIMIT 30').bind(id,head.revision).all();
      return send({id,revision:head.revision,state:head.state,document:JSON.parse(head.manifest),
        metadata:JSON.parse(head.verified_metadata),history:versions.results});
    }
    fields('id','base',...(operation==='draft'?['document']:operation==='restore'?['source']:[]));
    if(base!==(head?.revision??0))return send({error:'Revision changed. Reopen the saved draft before retrying.'},409);
    if(!head && operation!=='draft')throw new ImportProblem('Save a draft first.');
    if(head?.state==='archived' && operation!=='restore')throw new ImportProblem('Restore this archive before editing.');
    let document=operation==='draft'?data.document:JSON.parse(head.manifest);
    if(operation==='restore'){
      if(!Number.isInteger(data.source)||data.source<1||data.source>base)throw new ImportProblem('Invalid version.');
      const previous=await db.prepare('SELECT manifest FROM collaboration_revisions WHERE id=? AND revision=?').bind(id,data.source).first();
      if(!previous)throw new ImportProblem('Version unavailable.');
      document=JSON.parse(previous.manifest);
    }
    const {counts,pending,files}=inspect(document);
    const manifest=JSON.stringify(document);
    if(operation==='draft'&&head?.manifest===manifest)return send({id,revision:base,state:head.state,counts,pending});
    let state=operation==='archive'?'archived':'draft',metadata=[];
    if(operation==='verify'){
      if(pending.length)throw new ImportProblem(pending[0]);
      metadata=await checkFiles(await driveClient(env),env.DRIVE_ROOT_ID,files);
      state='checked';
    }
    const inserted=await db.prepare(`INSERT INTO collaboration_revisions
      (id,revision,state,name,manifest,verified_metadata,actor,request_id,created_at)
      SELECT ?,?,?,?,?,?,?,?,? WHERE COALESCE((SELECT MAX(revision) FROM collaboration_revisions WHERE id=?),0)=?`)
      .bind(id,base+1,state,document.collaboration.name,manifest,JSON.stringify(metadata),user.uid,requestId,Date.now(),id,base).run();
    if(!inserted.meta.changes)return send({error:'Concurrent change. Reload the current draft.'},409);
    return send({id,revision:base+1,state,counts,pending,metadata});
  }catch(e){
    if(e instanceof ImportProblem)return send({error:e.message},e.status);
    return send({error:'Could not complete the operation. Check server storage and Drive settings.'},503);
  }
}
