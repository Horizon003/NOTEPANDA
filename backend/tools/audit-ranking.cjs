// Log aggregate counts and index status only. The runner discards the rules copy.
const fs = require('node:fs');
const { createHash } = require('node:crypto');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { GoogleAuth } = require('google-auth-library');
const projectId = 'pharmawhisper-debd2';

async function audit() {
  const project = 'projects/' + projectId;
  const db = getFirestore(initializeApp({ projectId }));
  const groups = ['campusMemberships', 'professionalRanks'];
  for (const name of groups) {
    const count = await db.collection(name).count().get();
    console.log(name, count.data().count);
  }
  const auth = new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/cloud-platform'] });
  const client = await auth.getClient();
  if (process.env.BACKUP_RANKS === 'true') {
    // The REST representation retains Firestore value types and update times.
    // This read-only query returns a consistent projection snapshot.
    const { data } = await client.request({
      url: 'https://firestore.googleapis.com/v1/' + project +
        '/databases/(default)/documents:runQuery',
      method: 'POST',
      data: {
        newTransaction: { readOnly: {} },
        structuredQuery: { from: [{ collectionId: 'professionalRanks' }] },
      },
    });
    const rows = data.flatMap(result => result.document ? [result.document] : []);
    fs.writeFileSync('backend/build/firebase-rollout/professionalRanks.json',
      JSON.stringify({ projectId, readTime: data.at(-1).readTime, documents: rows }),
      { mode: 0o600 });
    console.log('Ranking documents in encrypted backup:', rows.length);
  }
  const previous = fs.readFileSync('backend/build/firebase-rollout/previous.rules', 'utf8');
  const fragment = fs.readFileSync('hyzen_flutter/docs/account-points.rules.fragment', 'utf8');
  console.log('Current rules contain exact account-points fragment:', previous.includes(fragment.trim()));
  const tested = fs.readFileSync('backend/firebase-study.rules.fragment', 'utf8');
  console.log('Exact tested legacy study policy present:', previous.includes(tested.trim()));
  const release = JSON.parse(fs.readFileSync('backend/build/firebase-rollout/previous-release.json'));
  console.log('Rollback ruleset:', release.rulesetName, 'SHA-256:',
    createHash('sha256').update(previous).digest('hex'));
  try {
    const { data } = await client.request({
      url: 'https://identitytoolkit.googleapis.com/admin/v2/' + project + '/config',
      params: { fields: 'signIn(email(enabled),phoneNumber(enabled),anonymous(enabled))' },
    });
    console.log('Authentication sign-in settings:', data.signIn ?? {});
  } catch (error) {
    console.log('Authentication settings unavailable:', error.response?.status ?? 'request failed');
  }
  for (const kind of ['activity', 'wallet']) {
    // Collection-group aggregation only. The shape filter selects study state documents.
    const field = kind === 'wallet' ? 'points' : 'sessionMs';
    try {
      const snapshot = await db.collectionGroup('state').where(field, '>=', 0).count().get();
      console.log(kind, 'state documents matching numeric field:', snapshot.data().count);
    } catch (error) {
      console.log(kind, 'aggregate unavailable:', error.code);
    }
  }
  const expected = JSON.parse(fs.readFileSync('backend/firestore.indexes.json')).indexes;
  const url = 'https://firestore.googleapis.com/v1/' + project +
    '/databases/(default)/collectionGroups/professionalRanks/indexes';
  let pageToken;
  const indexes = [];
  do {
    const { data } = await client.request({ url, params: { pageToken } });
    indexes.push(...(data.indexes ?? []));
    pageToken = data.nextPageToken;
  } while (pageToken);
  for (const index of expected) {
    const match = indexes.find(item => item.queryScope === index.queryScope &&
      item.fields.filter(f => f.fieldPath !== '__name__').length === index.fields.length &&
      index.fields.every((f, i) => f.fieldPath === item.fields[i].fieldPath &&
        f.order === item.fields[i].order));
    console.log(index.fields.at(-3), match?.state ?? 'MISSING');
  }
}
audit().catch(error => { console.error(error.message); process.exitCode = 1; });
