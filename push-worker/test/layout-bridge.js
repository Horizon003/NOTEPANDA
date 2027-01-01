import {collaborations} from '../src/collaborations.js';
// Local test adapter only. HTTP/JWT verification is exercised by integration.test.js.
import {fixture} from './sqlite.js';
import {studyLayout} from '../src/study-layout.js';
const [, , database, uid, path, json] = process.argv;
const {sql,db} = fixture(database);

const request = new Request('https://worker.invalid'+path,
  json === 'null' ? {} : {method:'POST',body:json});
const handle = path==='/v1/admin/collaborations' ? collaborations : studyLayout;
const response = await handle(request,{DB:db,ADMIN_UID:'owner'},
  {uid},(data,status)=>Response.json(data,{status}));
sql.close();
console.log(await response.text());
if (!response.ok) process.exitCode=1;
