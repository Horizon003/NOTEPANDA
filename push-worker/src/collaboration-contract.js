// The same shape is returned to the editor and its copyable prompt.
const text = maxLength => ({type:'string', minLength:1, maxLength});
const number = maximum => ({type:'integer',minimum:1,maximum});
const nullable = schema => ({anyOf:[schema,{type:'null'}]});
const list = (items,maxItems,minItems=0) => ({type:'array',items,minItems,maxItems});
const record = properties => ({
  type:'object', additionalProperties:false, required:Object.keys(properties),properties
});
const chapter = record({
  number:number(9999),title:text(160),
  driveFileId:nullable({...text(128),pattern:'^[A-Za-z0-9_-]{10,128}$'}),
  startPage:nullable(number(100000)),endPage:nullable(number(100000)),
  topics:list(text(120),32)
});
const book = record({
  year:number(5),subject:text(100),title:text(160),author:nullable(text(120)),
  edition:nullable(text(64)),chapters:list(chapter,100,1)
});
export const schema = record({
  format:{const:'notepanda-import'},version:{const:'1.0'},type:{const:'collaboration'},
  collaboration:record({name:text(100),books:list(book,20,1)}),
  warnings:list(text(240),40)
});

export class ImportProblem extends Error {
  constructor(message,status=422){super(message);this.status=status;}
}
function check(value,rule,path) {
  const issue=reason=>{throw new ImportProblem(path+': '+reason);};
  if ('const' in rule) {
    if(value!==rule.const)issue('expected '+rule.const);
    return;
  }
  if(rule.anyOf) {
    if(value!==null)check(value,rule.anyOf[0],path);
    return;
  }
  switch(rule.type) {
    case 'object':
      if(!value || typeof value!=='object'||Array.isArray(value))issue('expected an object');
      if(Object.keys(value).some(k=>!Object.hasOwn(rule.properties,k)))issue('unsupported property');
      for(const key of rule.required){
        if(!Object.hasOwn(value,key))issue('missing '+key);
        check(value[key],rule.properties[key],path+'.'+key);
      }
      return;
    case 'array':
      if(!Array.isArray(value)||value.length<rule.minItems||value.length>rule.maxItems)
        issue('expected '+rule.minItems+'–'+rule.maxItems+' entries');
      value.forEach((v,i)=>check(v,rule.items,path+'['+i+']'));
      return;
    case 'integer':
      if(!Number.isSafeInteger(value)||value<rule.minimum||value>rule.maximum)
        issue('expected an integer from 1 to '+rule.maximum);
      return;
    case 'string':
      if(typeof value!=='string'||!value.trim()||value.length>rule.maxLength||
         /[\x00-\x1f\x7f]/.test(value))issue('enter 1–'+rule.maxLength+' printable characters');
      if(rule.pattern&&!new RegExp(rule.pattern).test(value))issue('use a Drive file ID or null');
      return;
    default: issue('unsupported schema');
  }
}

export function inspect(document){
  check(document,schema,'$');
  const ids=new Set(),books=new Set(),years=new Set(),subjects=new Set(),pending=[];
  const files=[];
  let chapters=0;
  for(const [index,b] of document.collaboration.books.entries()){
    const root='$.collaboration.books['+index+']';
    const identity=JSON.stringify([b.year,...[b.subject,b.title,b.edition??''].map(v=>v.trim().toLowerCase())]);
    if(books.has(identity))throw new ImportProblem(root+': duplicate book and edition');
    books.add(identity);
    years.add(b.year);
    subjects.add(b.year+'-'+b.subject.trim().toLowerCase());
    let number=0,lastEnd=0;
    for(const [j,c] of b.chapters.entries()){
      const path=root+'.chapters['+j+']';
      if(++chapters>100)throw new ImportProblem(path+': limit each draft to 100 chapters');
      if(c.number<=number)throw new ImportProblem(path+'.number: use increasing unique chapter numbers');
      number=c.number;
      if((c.startPage===null)!==(c.endPage===null))throw new ImportProblem(path+': provide both page numbers or neither');
      if(c.startPage!==null) {
        if(c.endPage<c.startPage||c.startPage<=lastEnd)throw new ImportProblem(path+'.startPage: reversed or overlapping range');
        if(lastEnd && c.startPage!==lastEnd+1)pending.push(path+': review page gap');
        lastEnd=c.endPage;
      }
      if(c.driveFileId===null)pending.push(path+'.driveFileId: file required');
      else {
        if(ids.has(c.driveFileId))throw new ImportProblem(path+'.driveFileId: duplicate file');
        ids.add(c.driveFileId);
        files.push({path,id:c.driveFileId});
      }
    }
  }
  return {counts:{years:years.size,subjects:subjects.size,books:books.size,chapters},
    pending:[...pending,...document.warnings],files};
}

// This projection is for the administrator's preview only. It never grants access.
export function previewBooks(document,year){
  return document.collaboration.books.filter(b=>b.year===year).map(b=>({
    ...b,chapters:b.chapters.map(({driveFileId,...chapter})=>({...chapter,hasFile:!!driveFileId}))
  }));
}
