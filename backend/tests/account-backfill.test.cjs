const assert = require('node:assert/strict');
const test = require('node:test');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const backfill = require('../../tools/backfill-account-points.cjs');

test('reconciliation preserves source data and removes stale public fields and rows', async () => {
  assert.ok(process.env.FIRESTORE_EMULATOR_HOST);
  const app = initializeApp({ projectId: 'demo-account-backfill' });
  try {
    const db = getFirestore(app);
    const members = db.collection('campusMemberships');
    const ranks = db.collection('professionalRanks');
    const state = db.collection('studyUsers').doc('member').collection('state');
    await members.doc('member').set({ alias: 'Panda', firebaseRankConsent: true, optOut: false });
    await members.doc('private').set({ alias: 'Private', firebaseRankConsent: true, optOut: true });
    await state.doc('wallet').set({ points: 100, streak: 3 });
    await state.doc('activity').set({ totalMs: 36000 });
    for (const uid of ['private', 'orphan']) await ranks.doc(uid).set({ uid });
    const dry = await backfill(db);
    assert.equal(dry.changed, 1);
    assert.equal(dry.removed, 2);
    assert.equal((await ranks.get()).size, 2);
    assert.deepEqual(await backfill(db, true), dry);
    await ranks.doc('member').update({ privateField: 'obsolete' });
    assert.equal((await backfill(db, true)).changed, 1);
    const rows = await ranks.get();
    assert.equal(rows.size, 1);
    assert.equal(rows.docs[0].get('totalPoints'), 101);
    assert.equal(rows.docs[0].get('privateField'), undefined);
    assert.deepEqual((await state.doc('wallet').get()).data(), { points: 100, streak: 3 });
    assert.deepEqual((await state.doc('activity').get()).data(), { totalMs: 36000 });
    const repeat = await backfill(db, true);
    assert.equal(repeat.changed + repeat.removed, 0);
  } finally {
    await deleteApp(app);
  }
});
