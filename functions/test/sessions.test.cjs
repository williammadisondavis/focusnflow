const {before, after, test} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {createStudyService} = require('../study_service.cjs');
const {createCampusService} = require('../campus_service.cjs');
const {createMemberAlerts} = require('../notifications.cjs');
let app, db, service;
const auth = uid => ({uid, token: {email: `${uid}@student.gsu.edu`, email_verified: true}});
const base = () => { const d = new Date(); return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()+2, 12); };
before(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator required.');
  app = initializeApp({projectId: 'demo-focusnflow'}, 'session-tests');
  db = getFirestore(app); service = createStudyService(db);
});
after(async () => { if (app) await deleteApp(app); });
async function setup(tag, owner = `owner-${tag}`) {
  const other = `other-${tag}`, groupId = `study-${tag}`, roomId = `room-${tag}`;
  const availability = Object.fromEntries(['mon','tue','wed','thu','fri','sat','sun'].map(day =>
    [day, {enabled: true, startMinute: 0, endMinute: 1440}]));
  for (const uid of [owner, other]) {
    await db.doc(`users/${uid}/private/preferences`).set({displayName: uid, courseIds: ['cs101'], timezone: 'UTC', availability});
    await db.doc(`groups/${groupId}/members/${uid}`).set({role: uid === owner ? 'owner' : 'member'});
  }
  await db.doc(`groups/${groupId}`).set({ownerId: owner, memberCount: 2, capacity: 2, courseId: 'cs101', name: tag, createdAt: FieldValue.serverTimestamp()});
  await db.doc(`rooms/${roomId}`).set({capacity: 4});
  return {owner, other, groupId, roomId};
}
function proposal(f, sessionId, minute = 0) {
  return {groupId: f.groupId, sessionId, roomId: f.roomId,
    expectedRevision: 0, startAtMs: base()+minute*60000, endAtMs: base()+(minute+60)*60000};
}
function accept(f, sessionId, revision = 1) { return {groupId: f.groupId, sessionId, expectedRevision: revision}; }

test('Overlaps fail, adjacent sessions pass, duplicate acceptance makes one booking', async () => {
  const f = await setup('overlap');
  await service.proposeSession(auth(f.owner), proposal(f,'first'));
  await service.proposeSession(auth(f.owner), proposal(f,'conflict',30));
  await service.acceptSession(auth(f.owner), accept(f,'first'));
  await service.acceptSession(auth(f.owner), accept(f,'first'));
  await assert.rejects(service.acceptSession(auth(f.owner), accept(f,'conflict')), e => e.code === 'already-exists');
  await service.proposeSession(auth(f.owner), proposal(f,'adjacent',60));
  await service.acceptSession(auth(f.owner), accept(f,'adjacent'));
  assert.equal((await db.collection(`users/${f.owner}/bookings`).get()).size, 2);
});
test('Revision releases old bookings and clears acceptance; stale acceptance is rejected', async () => {
  const f = await setup('revision');
  const data = proposal(f,'session');
  await service.proposeSession(auth(f.owner), data);
  await service.acceptSession(auth(f.owner), accept(f,'session'));
  await service.acceptSession(auth(f.other), accept(f,'session'));
  const revised = {...proposal(f,'session',120), expectedRevision: 1};
  await service.proposeSession(auth(f.owner), revised);
  assert.equal((await db.collection(`users/${f.owner}/bookings`).get()).size, 0);
  assert.deepEqual((await db.doc(`groups/${f.groupId}/sessions/session`).get()).data().acceptedUids, []);
  await assert.rejects(service.acceptSession(auth(f.other), accept(f,'session')), e => e.code === 'aborted');
  await service.acceptSession(auth(f.other), accept(f,'session',2));
});
test('Concurrent acceptance across groups serializes the same user schedule', async () => {
  const first = await setup('race-a','same-owner'), second = await setup('race-b','same-owner');
  await service.proposeSession(auth(first.owner), proposal(first,'session'));
  await service.proposeSession(auth(second.owner), proposal(second,'session'));
  const results = await Promise.allSettled([
    service.acceptSession(auth(first.owner), accept(first,'session')),
    service.acceptSession(auth(second.owner), accept(second,'session')),
  ]);
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 1);
});
test('Unavailable input, nonmember access and room double booking are rejected', async () => {
  const f = await setup('constraints'), other = await setup('room-conflict');
  await service.proposeSession(auth(f.owner), proposal(f,'session'));
  await service.proposeSession(auth(other.owner), {...proposal(other,'session'), roomId: f.roomId});
  await assert.rejects(service.acceptSession(auth('outsider'), accept(f,'session')), e => e.code === 'permission-denied');
  await assert.rejects(service.proposeSession(auth(f.owner), {...proposal(f,'bad'), endAtMs: base()}), e => e.code === 'invalid-argument');
  await service.acceptSession(auth(f.owner), accept(f,'session'));
  await assert.rejects(service.acceptSession(auth(other.owner), accept(other,'session')), e => e.code === 'already-exists');
  await db.doc(`users/${f.other}/private/preferences`).update({availability: {}});
  await assert.rejects(service.acceptSession(auth(f.other), accept(f,'session')), e => e.code === 'failed-precondition');
});
test('Leaving a group releases that member booking; alert event retries do not duplicate records', async () => {
  const f = await setup('cleanup');
  await service.proposeSession(auth(f.owner), proposal(f,'session'));
  await service.acceptSession(auth(f.other), accept(f,'session'));
  await createMemberAlerts(db, 'fixed-event', f.groupId, 'session', 'session', f.owner);
  await createMemberAlerts(db, 'fixed-event', f.groupId, 'session', 'session', f.owner);
  assert.equal((await db.collection('notifications').where('recipientUid','==',f.other).get()).size, 1);
  await createCampusService(db).leaveGroup(auth(f.other), {groupId: f.groupId});
  assert.equal((await db.collection(`users/${f.other}/bookings`).get()).size, 0);
  assert.equal((await db.collection(`rooms/${f.roomId}/bookings`).get()).size, 0);
});
