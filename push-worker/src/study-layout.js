// Only presentation data is allowed here. No resource links or permissions.
const types = ['card','header','text','banner','button','divider','spacer','announcement'];
const actions = ['notes','special','papers','mcqs','lectures','downloads','search'];
const tones = ['surface','mint','lavender','blue','peach','yellow'];
const fields = ['id','type','title','subtitle','action','tone','span','widthPercent','minHeight','visible','year','start','end'];
const bounded = (n, min, max) => Number.isSafeInteger(n) && n >= min && n <= max;
const validTime = n => n === null || bounded(n, 0, 4102444800000);
const object = v => v !== null && typeof v === 'object' && !Array.isArray(v);
const only = (v, keys) => object(v) && Object.keys(v).every(k => keys.includes(k));

export function layoutError(blocks, publishing = false) {
  if (!Array.isArray(blocks) || blocks.length > 48) return 'blocks: expected up to 48 items';
  const ids = new Set();
  for (const [i,b] of blocks.entries()) {
    const p = 'blocks[' + i + ']';
    if (!only(b,fields)) return p + ': unsupported property';
    if (typeof b.id !== 'string' || !/^[a-zA-Z0-9_-]{1,64}$/.test(b.id) || ids.has(b.id))
      return p + '.id: missing or duplicate';
    ids.add(b.id);
    if (!types.includes(b.type)) return p + '.type: unknown component';
    const space = ['divider','spacer'].includes(b.type);
    if (typeof b.title !== 'string' || b.title.length > 96 || (!space && !b.title.trim()))
      return p + '.title: enter 1–96 characters';
    if (typeof b.subtitle !== 'string' || b.subtitle.length > 240)
      return p + '.subtitle: maximum 240 characters';
    if (['card','button'].includes(b.type) ? !actions.includes(b.action) : b.action !== null)
      return p + '.action: unsupported destination';
    if (('widthPercent' in b && !bounded(b.widthPercent,50,100)) ||
        ('minHeight' in b && !bounded(b.minHeight,96,480))) return p + ': invalid size';
    if (!tones.includes(b.tone) || ![1,2].includes(b.span) || typeof b.visible !== 'boolean')
      return p + ': invalid appearance';
    if (!bounded(b.year,0,5)) return p + '.year: expected 0–5';
    if (!validTime(b.start) || !validTime(b.end) ||
        (b.start !== null && b.end !== null && b.start >= b.end))
      return p + ': check start and end dates';
  }
  if (publishing && !blocks.some(b => b.visible && b.action))
    return 'blocks: include at least one visible destination';
  return null;
}

async function profileYear(user, env) {
  const path = 'https://firestore.googleapis.com/v1/projects/' + env.FIREBASE_PROJECT_ID +
    '/databases/(default)/documents/students/' + encodeURIComponent(user.uid) +
    '?mask.fieldPaths=professionalYear';
  const result = await fetch(path,{headers:{Authorization:'Bearer ' + user.token},
    redirect:'error',signal:AbortSignal.timeout(5000)});
  if (result.status === 404) return 0;
  if (!result.ok) throw Error('profile');
  const year = Number((await result.json()).fields?.professionalYear?.integerValue);
  return bounded(year,1,5) ? year : 0;
}

const grants = {
  reviewer: ['view'],
  designer: ['view','draft'],
  publisher: ['view','draft','publish','restore'],
};

export async function studyLayout(request,env,user,reply) {
  const id = crypto.randomUUID();
  const send = (body,status) => reply({requestId:id,schema:1,...body},status);
  const fail = (error,status=400) => send({error},status);
  try {
    const db = env.DB;
    const student = new URL(request.url).pathname === '/v1/study';
    const role = user.uid === env.ADMIN_UID ? 'publisher' :
      (await db.prepare('SELECT role FROM study_layout_roles WHERE uid=?').bind(user.uid).first())?.role;
    const permissions = user.uid===env.ADMIN_UID ? [...grants.publisher,'roles'] : grants[role] ?? [];
    if (!student && !permissions.includes('view')) return fail('Layout access required.',403);
    if (!student && request.method === 'GET') {
      const head = await db.prepare('SELECT revision,document FROM study_layout_versions ORDER BY revision DESC LIMIT 1').first();
      const history = await db.prepare('SELECT revision,operation,created_at FROM study_layout_versions WHERE revision<=? ORDER BY revision DESC LIMIT 30').bind(head?.revision ?? 0).all();
      return send({revision:head?.revision ?? 0,blocks:head ? JSON.parse(head.document) : null,
        permissions,history:history.results});
    }
    if (request.method !== 'POST') return fail('Method unavailable.',405);
    const limit = student ? 256 : 65536;
    if (Number(request.headers.get('content-length')) > limit) return fail('Request too large.',413);
    const reader = request.body?.getReader();
    if (!reader) return fail('Missing request.');
    const bytes = new Uint8Array(limit);
    let length = 0;
    while (true) {
      const {value,done} = await reader.read();
      if (done) break;
      if (length + value.length > limit) {
        await reader.cancel();
        return fail('Request too large.',413);
      }
      bytes.set(value,length);
      length += value.length;
    }
    let data;
    try { data = JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes.subarray(0,length))); }
    catch { return fail('Invalid JSON.'); }
    if (student) {
      if (!only(data,['known'])) return fail('Unexpected field.');
      const live = await db.prepare("SELECT revision,document FROM study_layout_versions WHERE operation IN ('publish','restore') ORDER BY revision DESC LIMIT 1").first();
      if (!live) return send({revision:0,blocks:null,canReview:!!role});
      const all = JSON.parse(live.document);
      if (layoutError(all,true)) throw Error('invalid layout');
      const year = all.some(b => b.visible && b.year) ? await profileYear(user,env) : 0;
      const now = Date.now();
      const active = all.filter(b => b.visible && (!b.year || b.year === year));
      let blocks = active.filter(b => (b.start === null || b.start <= now) && (b.end === null || b.end > now));
      const next = active.flatMap(b => [b.start,b.end]).filter(t => t > now).sort((a,b)=>a-b)[0] ?? 0;
      // Older builds strictly reject unknown properties. Keep their existing layout contract.
      const sizes = request.headers.get('Accept')?.includes('sizes=1');
      if (!sizes) blocks = blocks.map(({widthPercent,minHeight,...legacy})=>legacy);
      const tag = [live.revision,year,next].join('-') + (sizes ? '-s' : '');
      return send({revision:live.revision,tag,next,year,canReview:!!role,
        ...(data.known === tag ? {unchanged:true} : {blocks})});
    }
    if (data?.operation === 'lookup' || data?.operation === 'assign') {
      if (user.uid !== env.ADMIN_UID) return fail('Only the owner can assign layout roles.',403);
      const {uid,base,role:assignment} = data;
      if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid) || uid === user.uid)
        return fail('Enter a different Firebase UID.');
      if (data.operation === 'lookup' && only(data,['operation','uid'])) {
        const latest = await db.prepare('SELECT role,version FROM study_layout_grants WHERE uid=? ORDER BY version DESC LIMIT 1').bind(uid).first();
        return send(latest ?? {role:'revoked',version:0});
      }
      if (data.operation !== 'assign' || !only(data,['operation','uid','role','base']) ||
          !bounded(base,0,2147483646) || !['reviewer','designer','publisher','revoked'].includes(assignment))
        return fail('Invalid role assignment.');
      if (assignment !== 'revoked' && !await profileYear({uid,token:user.token},env))
        return fail('No active student profile found.',404);
      const result = await db.prepare(`INSERT INTO study_layout_grants
        (uid,version,role,actor,created_at,request_id)
        SELECT ?,?,?,?,?,? WHERE COALESCE((SELECT MAX(version) FROM study_layout_grants WHERE uid=?),0)=?`)
        .bind(uid,base+1,assignment,user.uid,Date.now(),id,uid,base).run();
      if (!result.meta.changes) return fail('Access changed. Reload the role.',409);
      return send({role:assignment,version:base+1});
    }
    if (!object(data) || !['draft','publish','restore'].includes(data.operation)) return fail('Unknown operation.');
    const {operation,base,source} = data;
    if (!permissions.includes(operation)) return fail('Insufficient layout permissions.',403);
    const restoring = operation === 'restore';
    if (!only(data,['base','operation',restoring?'source':'blocks']) || !bounded(base,0,2147483646))
      return fail('Invalid revision or unexpected field.');
    let blocks = data.blocks;
    if (restoring) {
      if (!bounded(source,1,base)) return fail('Invalid source revision.');
      const previous = await db.prepare("SELECT document FROM study_layout_versions WHERE revision=? AND operation IN ('publish','restore')").bind(source).first();
      if (!previous) return fail('Published revision unavailable.',404);
      blocks = JSON.parse(previous.document);
    }
    const error = layoutError(blocks,operation !== 'draft');
    if (error) return fail(error,422);
    // Compare-and-append in one statement. Recheck the delegated grant at write time.
    const result = await db.prepare(`INSERT INTO study_layout_versions
      (revision,operation,source_revision,document,actor,created_at,request_id)
      SELECT ?,?,?,?,?,?,? WHERE COALESCE((SELECT MAX(revision) FROM study_layout_versions),0)=?
      AND (?=1 OR EXISTS(SELECT 1 FROM study_layout_roles WHERE uid=? AND role=?))`)
      .bind(base+1,operation,restoring?source:null,JSON.stringify(blocks),user.uid,Date.now(),id,
        base,Number(user.uid===env.ADMIN_UID),user.uid,role).run();
    if (!result.meta.changes) return fail('Layout or access changed. Reload before editing.',409);
    return send({revision:base+1,operation,blocks});
  } catch {
    return fail('Study layout unavailable. Try again later.',503);
  }
}
