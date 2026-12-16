// Log aggregate counts and index status only. The runner discards the rules copy.
const fs = require('node:fs');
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
  const previous = fs.readFileSync('backend/build/firebase-rollout/previous.rules', 'utf8');
  const fragment = fs.readFileSync('hyzen_flutter/docs/account-points.rules.fragment', 'utf8');
  console.log('Current rules contain exact account-points fragment:', previous.includes(fragment.trim()));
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
