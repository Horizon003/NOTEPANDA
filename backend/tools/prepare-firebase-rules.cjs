// Read-only preparation. Credentials come from ADC; never log access tokens.
const fs = require('node:fs');
const {GoogleAuth} = require('../functions/node_modules/google-auth-library');
const {mergeRules} = require('./merge-firebase-rules.cjs');
const project = 'pharmawhisper-debd2';
(async () => {
  const auth = new GoogleAuth({scopes: ['https://www.googleapis.com/auth/cloud-platform']});
  const client = await auth.getClient();
  const releaseUrl = `https://firebaserules.googleapis.com/v1/projects/${project}/releases/cloud.firestore`;
  const release = (await client.request({url: releaseUrl})).data;
  const ruleset = (await client.request({url: `https://firebaserules.googleapis.com/v1/${release.rulesetName}`})).data;
  const files = ruleset.source?.files || [];
  if (files.length !== 1 || !files[0].content) throw Error('Multi-file rules need an explicit review.');
  fs.mkdirSync('backend/build/firebase-rollout', {recursive: true});
  fs.writeFileSync('backend/build/firebase-rollout/previous.rules', files[0].content);
  fs.writeFileSync('backend/build/firebase-rollout/previous-release.json', JSON.stringify(release, null, 2));
  const fragment = fs.readFileSync('backend/firebase-study.rules.fragment', 'utf8');
  let merged;
  if (process.env.EXPECTED_RULES_SHA256) {
    const source = files[0].content;
    const digest = require('node:crypto').createHash('sha256').update(source).digest('hex');
    if (digest !== process.env.EXPECTED_RULES_SHA256) throw Error('Review the changed production release.');
    const start = source.indexOf('    function projectedRank(uid,b)');
    const end = source.indexOf('    function settledRecords(uid,b)', start);
    const replacement = fragment.slice(fragment.indexOf('    function accountPoints(uid)'),
      fragment.indexOf('    function settledRecords(uid,b)'));
    if (start < 0 || end <= start || !replacement.includes('function projectedRank(uid,b)')) {
      throw Error('Unexpected ranking function layout.');
    }
    merged = source.slice(0, start) + replacement + source.slice(end);
    if (!merged.includes(fragment.trim())) throw Error('Unexpected existing study rules.');
  } else {
    merged = mergeRules(files[0].content, fragment);
  }
  fs.writeFileSync('backend/build/firebase-rollout/merged.rules', merged);
  fs.copyFileSync('backend/firestore.indexes.json', 'backend/build/firebase-rollout/indexes.json');
  fs.writeFileSync('backend/build/firebase-rollout/firebase.json', JSON.stringify({firestore: {
    rules: 'merged.rules', indexes: 'indexes.json'
  }, emulators: {firestore: {port: 8080}, ui: {enabled: false}}}, null, 2));
  console.log('Current production rules backed up; merged candidate prepared. No deployment performed.');
})().catch(error => { console.error(error.message); process.exitCode = 1; });
