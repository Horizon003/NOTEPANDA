import {SignJWT,importPKCS8} from 'jose';
import {ImportProblem} from './collaboration-contract.js';

const idPattern=/^[a-zA-Z0-9_-]{10,128}$/;
const folderMime='application/vnd.google-apps.folder';
const fields='id,name,mimeType,parents,trashed,size,modifiedTime,md5Checksum,version,capabilities(canDownload)';
export function folderId(value){
  if(typeof value==='string' && value.length<=1024){
    if(idPattern.test(value))return value;
    try {
      const u=new URL(value);
      const id=u.pathname.match(/^\/drive\/(?:u\/\d+\/)?folders\/([a-zA-Z0-9_-]{10,128})\/?$/)?.[1];
      if(u.origin==='https://drive.google.com'&&!u.username&&!u.password&&id)return id;
    } catch { /* reported below */ }
  }
  throw new ImportProblem('Enter a Google Drive folder URL or folder ID.');
}

// Scope deliberately excludes file bytes. Only a server-selected folder and
// its immediate chapter folders are allowed, even on a shared service account.
export async function driveClient(env){
  if(!env.DRIVE_CLIENT_EMAIL||!env.DRIVE_PRIVATE_KEY||!idPattern.test(env.DRIVE_ROOT_ID??''))
    throw new ImportProblem('Drive metadata access is not configured on this server.',503);
  const endpoint='https://oauth2.googleapis.com/token';
  const key=await importPKCS8(env.DRIVE_PRIVATE_KEY.replaceAll('\\n','\n'),'RS256');
  const assertion=await new SignJWT({scope:'https://www.googleapis.com/auth/drive.metadata.readonly'})
    .setProtectedHeader({alg:'RS256'}).setIssuer(env.DRIVE_CLIENT_EMAIL)
    .setAudience(endpoint).setIssuedAt().setExpirationTime('5m').sign(key);
  const reply=await fetch(endpoint,{method:'POST',redirect:'error',signal:AbortSignal.timeout(7000),
    body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion})});
  if(!reply.ok)throw new ImportProblem('Drive authorization failed. Check the server connection.',503);
  const token=(await reply.json()).access_token;
  if(typeof token!=='string'||!token)throw new ImportProblem('Drive authorization failed.',503);
  return async (id,params={})=>{
    if(id && !idPattern.test(id))throw new ImportProblem('Invalid Drive ID.');
    const url=new URL('https://www.googleapis.com/drive/v3/files'+(id?'/'+id:''));
    url.search=new URLSearchParams({supportsAllDrives:'true',fields,...params});
    const response=await fetch(url,{headers:{Authorization:'Bearer '+token},redirect:'error',signal:AbortSignal.timeout(7000)});
    if(response.status===429)throw new ImportProblem('Drive rate limit reached. Retry later.',429);
    if(!response.ok)throw new ImportProblem('Drive item unavailable. Check access and try again.',response.status===404?404:503);
    return response.json();
  };
}

function authorizedFolder(data,id,root){
  if(data.id!==id||data.trashed!==false||data.mimeType!==folderMime||
      (id!==root && !data.parents?.includes(root)))
    throw new ImportProblem('Choose the configured folder or one of its direct subfolders.');
}
function pdf(file,parent){
  return file.trashed===false && file.mimeType==='application/pdf' &&
    idPattern.test(file.id) && file.parents?.includes(parent) &&
    file.capabilities?.canDownload===true && Number.isSafeInteger(Number(file.size)) && Number(file.size)>0 &&
    typeof file.name==='string' && !!file.version;
}
function metadata(f){
  return {id:f.id,name:f.name,size:Number(f.size),mimeType:f.mimeType,version:f.version,
    modifiedTime:f.modifiedTime??null,md5Checksum:f.md5Checksum??null};
}

export async function scanFolder(get,root,id){
  const folder=await get(id);
  authorizedFolder(folder,id,root);
  const files=[],warnings=[],seen=new Set(),pages=new Set();
  let pageToken='';
  do {
    if(pages.has(pageToken)||pages.size>=10)throw new ImportProblem('Folder too large or listing incomplete. Choose a smaller folder.');
    pages.add(pageToken);
    const page=await get('',{q:"'"+id+"' in parents and trashed = false",
      includeItemsFromAllDrives:'true',pageSize:'100',fields:'nextPageToken,incompleteSearch,files('+fields+')',
      ...(pageToken?{pageToken}:{})});
    if(page.incompleteSearch||!Array.isArray(page.files))throw new ImportProblem('Incomplete listing. Retry before importing.');
    for(const file of page.files){
      if(seen.has(file.id)){warnings.push('Duplicate reference skipped.');continue;}
      seen.add(file.id);
      if(seen.size>100)throw new ImportProblem('Choose a chapter folder with at most 100 entries.');
      if(!pdf(file,id)){warnings.push('Skipped unsupported or unavailable item: '+String(file.name).slice(0,100));continue;}
      files.push(metadata(file));
    }
    pageToken=page.nextPageToken;
  }while(pageToken);
  files.sort((a,b)=>a.name.localeCompare(b.name,'en',{numeric:true,sensitivity:'base'})||a.id.localeCompare(b.id));
  return {files,warnings};
}

export async function checkFiles(get,root,refs){
  const authorized=new Set(),verified=[];
  if(refs.length>30)throw new ImportProblem('Use at most 30 chapters for a single Drive verification.');
  // Bound outstanding requests and preserve manifest order for error paths.
  for(let i=0;i<refs.length;i+=5){
    const batch=refs.slice(i,i+5);
    const files=await Promise.all(batch.map(({id})=>get(id)));
    for(const [index,{path,id}] of batch.entries()){
      const file=files[index];
      const parent=file.parents?.[0];
      if(file.id!==id||!parent||!pdf(file,parent))throw new ImportProblem(path+'.driveFileId: expected an accessible PDF');
      if(!authorized.has(parent)){
        if(authorized.size>=6)throw new ImportProblem('Use at most six chapter folders per verification.');
        authorizedFolder(await get(parent),parent,root);
        authorized.add(parent);
      }
      verified.push(metadata(file));
    }
  }
  return verified;
}
