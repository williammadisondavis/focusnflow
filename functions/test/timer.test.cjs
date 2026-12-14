const {before, after, test} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore, Timestamp} = require('firebase-admin/firestore');
const {createTimerService} = require('../timer_service.cjs');
let app, db, service;
const auth = uid => ({uid,token:{email:`${uid}@student.gsu.edu`,email_verified:true}});
before(async () => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator required.');
  app=initializeApp({projectId:'demo-focusnflow'},'timer-tests'); db=getFirestore(app); service=createTimerService(db);
  await db.doc('groups/timer-test').set({ownerId:'timer-owner'});
  for (const uid of ['timer-owner','timer-member']) await db.doc(`groups/timer-test/members/${uid}`).set({role:'member'});
});
after(async () => { if(app) await deleteApp(app); });
test('Owner starts, pauses and resumes; members and stale commands are denied', async () => {
  const data={groupId:'timer-test',action:'start',durationSeconds:60,expectedRevision:0};
  await assert.rejects(service.controlTimer(auth('timer-member'),data),e=>e.code==='permission-denied');
  await service.controlTimer(auth('timer-owner'),data);
  const started=(await db.doc('groups/timer-test/timer/current').get()).data();
  assert.equal(started.revision,1); assert.equal(started.state,'running');
  await assert.rejects(service.controlTimer(auth('timer-owner'),data),e=>e.code==='aborted');
  await service.controlTimer(auth('timer-owner'),{...data,action:'pause',expectedRevision:1});
  assert.equal((await db.doc('groups/timer-test/timer/current').get()).data().state,'paused');
  await service.controlTimer(auth('timer-owner'),{...data,action:'resume',expectedRevision:2});
  assert.equal((await db.doc('groups/timer-test/timer/current').get()).data().state,'running');
});
test('Expired timer has zero remaining and outsider cannot obtain group clock', async () => {
  await db.doc('groups/timer-test/timer/current').update({endsAt:Timestamp.fromMillis(Date.now()-1000)});
  await service.controlTimer(auth('timer-owner'),{groupId:'timer-test',action:'pause',expectedRevision:3});
  const state=(await db.doc('groups/timer-test/timer/current').get()).data();
  assert.equal(state.remainingAtPause,0); assert.equal(state.state,'completed');
  await assert.rejects(service.getTimerClock(auth('outsider'),{groupId:'timer-test'}),e=>e.code==='permission-denied');
});
