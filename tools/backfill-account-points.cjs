// Run from an operator environment with firebase-admin 13 and Application
// Default Credentials. Dry run unless --apply is explicitly supplied.
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldPath } = require('firebase-admin/firestore');

async function backfill(db, apply = false) {
  const stats = { inspected: 0, privateOrInvalid: 0, changed: 0, removed: 0 };
  const members = db.collection('campusMemberships');
  const ranks = db.collection('professionalRanks');
  let cursor;
  do {
    let query = members.orderBy(FieldPath.documentId()).limit(100);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    for (const member of page.docs) {
      stats.inspected++;
      const outcome = await db.runTransaction(async tx => {
        const m = (await tx.get(member.ref)).data();
        const uid = member.id;
        const target = ranks.doc(uid);
        if (!m || m.firebaseRankConsent !== true || m.optOut !== false ||
            typeof m.alias !== 'string' || !m.alias.trim() || m.alias.length > 40) {
          if (!(await tx.get(target)).exists) return 'privateOrInvalid';
          if (apply) tx.delete(target);
          return 'removed';
        }
        const state = db.collection('studyUsers').doc(uid).collection('state');
        const [wallet, activity, ledger, current] = await tx.getAll(
          state.doc('wallet'), state.doc('activity'), state.doc('rank_overall'), target
        );
        const balance = wallet.get('points') ?? 0;
        const ms = activity.get('totalMs') ?? 0;
        if (![balance, ms].every(v => Number.isSafeInteger(v) && v >= 0)) {
          return 'privateOrInvalid';
        }
        const totalPoints = balance + Math.floor(ms / 36000);
        if (!Number.isSafeInteger(totalPoints)) return 'privateOrInvalid';
        const row = { uid, alias: m.alias, rankScope: 'overall', academicYear: 0,
          optOut: false, totalPoints };
        for (const name of ['weekKey', 'weekPoints', 'weekMinutes', 'monthKey',
          'monthPoints', 'monthMinutes', 'totalMinutes', 'sourceVersion']) {
          const value = ledger.get(name) ?? 0;
          if (!Number.isSafeInteger(value) || value < 0) return 'privateOrInvalid';
          row[name] = value;
        }
        const existing = current.data() ?? {};
        if (Object.keys(existing).length === Object.keys(row).length &&
            Object.keys(row).every(k => existing[k] === row[k])) return;
        if (apply) tx.set(target, row);
        return 'changed';
      });
      if (outcome) stats[outcome]++;
    }
    cursor = page.docs.length === 100 && page.docs.at(-1);
  } while (cursor);
  // Membership enumeration alone misses public rows whose membership was deleted.
  cursor = null;
  do {
    let query = ranks.orderBy(FieldPath.documentId()).limit(100);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    for (const rank of page.docs) {
      const removed = await db.runTransaction(async tx => {
        const [member, current] = await tx.getAll(members.doc(rank.id), rank.ref);
        if (member.exists || !current.exists) return false;
        if (apply) tx.delete(rank.ref);
        return true;
      });
      if (removed) stats.removed++;
    }
    cursor = page.docs.length === 100 && page.docs.at(-1);
  } while (cursor);
  return stats;
}

module.exports = backfill;
if (require.main === module) {
  const projectId = process.argv[2];
  if (!projectId) throw Error('Specify the Firebase project ID');
  const apply = process.argv.includes('--apply');
  const db = getFirestore(initializeApp({ projectId }));
  backfill(db, apply).then(stats => {
    console.log({ projectId, apply, ...stats });
    if (process.argv.includes('--verify') && (stats.changed || stats.removed)) {
      throw Error('Public ranking changes remain after reconciliation.');
    }
  })
    .catch(e => { console.error(e.message); process.exitCode = 1; });
}
