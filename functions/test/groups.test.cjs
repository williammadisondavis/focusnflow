const {before, after, test} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {createCampusService} = require('../campus_service.cjs');
let app, db, service;
const auth = uid => ({uid, token: {email: `${uid}@student.gsu.edu`, email_verified: true}});
before(async () => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator required.');
  app = initializeApp({projectId: 'demo-focusnflow'}, 'group-tests');
  db = getFirestore(app); service = createCampusService(db);
  for (const uid of ['owner','one','two']) {
    await db.doc(`users/${uid}/private/preferences`).set({displayName: uid, courseIds: ['cs101']});
  }
  await db.doc('courses/cs101').set({name: 'Demo Programming'});
});
after(async () => { if (app) await deleteApp(app); });
test('Two joins racing for the final seat cannot exceed capacity; duplicate join is safe', async () => {
  const {groupId} = await service.createGroup(auth('owner'), {name: 'Race', courseId: 'cs101', capacity: 2});
  const results = await Promise.allSettled(['one','two'].map(uid => service.joinGroup(auth(uid), {groupId})));
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 1);
  const group = await db.doc(`groups/${groupId}`).get();
  assert.equal(group.data().memberCount, 2);
  const members = await db.collection(`groups/${groupId}/members`).get();
  assert.equal(members.size, 2);
  const joined = members.docs.find(d => d.id !== 'owner').id;
  await service.joinGroup(auth(joined), {groupId});
  assert.equal((await group.ref.get()).data().memberCount, 2);
});
test('Only owner removes members; member exit and repeated removal keep counts correct', async () => {
  const {groupId} = await service.createGroup(auth('owner'), {name: 'Permissions', courseId: 'cs101', capacity: 3});
  await service.joinGroup(auth('one'), {groupId});
  await assert.rejects(service.removeGroupMember(auth('one'), {groupId, memberUid: 'owner'}), e => e.code === 'permission-denied');
  await service.removeGroupMember(auth('owner'), {groupId, memberUid: 'one'});
  await service.removeGroupMember(auth('owner'), {groupId, memberUid: 'one'});
  assert.equal((await db.doc(`groups/${groupId}`).get()).data().memberCount, 1);
  await service.joinGroup(auth('two'), {groupId});
  await service.leaveGroup(auth('two'), {groupId});
  assert.equal((await db.doc(`groups/${groupId}`).get()).data().memberCount, 1);
  await assert.rejects(service.leaveGroup(auth('owner'), {groupId}), e => e.code === 'failed-precondition');
});
test('Repeated creation is idempotent; invalid course/capacity and unauthorized publishing fail', async () => {
  const data = {name: 'Repeated', courseId: 'cs101', capacity: 2};
  assert.deepEqual(await service.createGroup(auth('owner'), data), await service.createGroup(auth('owner'), data));
  await assert.rejects(service.createGroup(auth('owner'), {...data, capacity: 1}), e => e.code === 'invalid-argument');
  await assert.rejects(service.createGroup(auth('owner'), {...data, courseId: 'missing'}), e => e.code === 'not-found');
  await assert.rejects(service.publishRoomStatus(auth('one'), {roomId: 'r101', mode: 'full'}), e => e.code === 'permission-denied');
  await assert.rejects(service.createGroup(null, data), e => e.code === 'unauthenticated');
  await assert.rejects(service.createGroup({uid: 'x', token: {email: 'x@gmail.com', email_verified: true}}, data), e => e.code === 'permission-denied');
});
