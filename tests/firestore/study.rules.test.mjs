import {before, beforeEach, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp} from 'firebase/firestore';
let env;
before(async () => {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator required.');
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  env = await initializeTestEnvironment({projectId: 'demo-focusnflow',
    firestore: {host, port: Number(port), rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8')}});
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    for (const uid of ['alice','bob']) await setDoc(doc(context.firestore(), `groups/study/members/${uid}`), {role: 'member'});
    await setDoc(doc(context.firestore(), 'notifications/one'), {recipientUid: 'alice', type: 'message', groupId: 'study'});
  });
});
after(async () => { if (env) await env.cleanup(); });
const db = uid => env.authenticatedContext(uid, {email: `${uid}@student.gsu.edu`, email_verified: true}).firestore();
const message = (id, text) => ({senderId: 'alice', text, createdAt: serverTimestamp(), deletedAt: null, clientRequestId: id});
test('Message boundary allows 1000 characters, rejects blank/1001/forged sender', async () => {
  const alice = db('alice');
  await assertSucceeds(setDoc(doc(alice, 'groups/study/messages/exact'), message('exact','a'.repeat(1000))));
  await assertFails(setDoc(doc(alice, 'groups/study/messages/blank'), message('blank',' \n\t')));
  await assertFails(setDoc(doc(alice, 'groups/study/messages/long'), message('long','a'.repeat(1001))));
  await assertFails(setDoc(doc(alice, 'groups/study/messages/forged'), {...message('forged','Hi'),senderId:'bob'}));
});
test('Member reads, sender tombstones; outsiders, physical deletes and removed users fail', async () => {
  const ref = doc(db('alice'), 'groups/study/messages/normal');
  await assertSucceeds(setDoc(ref, message('normal','Line one\nLine two')));
  await assertSucceeds(getDoc(doc(db('bob'), ref.path)));
  await assertFails(getDoc(doc(db('outsider'), ref.path)));
  await assertFails(updateDoc(doc(db('bob'), ref.path), {text:'',deletedAt:serverTimestamp()}));
  await assertFails(deleteDoc(ref));
  await assertSucceeds(updateDoc(ref, {text:'',deletedAt:serverTimestamp()}));
  await env.withSecurityRulesDisabled(context => deleteDoc(doc(context.firestore(),'groups/study/members/alice')));
  await assertFails(getDoc(ref));
});
test('Clients cannot create sessions or booking authority records', async () => {
  await assertFails(setDoc(doc(db('alice'),'groups/study/sessions/fake'), {revision:1}));
  await assertFails(setDoc(doc(db('alice'),'users/alice/bookings/fake'), {groupId:'study'}));
  await assertFails(setDoc(doc(db('alice'),'users/alice/private/schedule'), {revision:1}));
});
test('Only alert recipient reads; no client can forge alerts', async () => {
  await assertSucceeds(getDoc(doc(db('alice'),'notifications/one')));
  await assertFails(getDoc(doc(db('bob'),'notifications/one')));
  await assertFails(setDoc(doc(db('alice'),'notifications/fake'), {recipientUid:'bob'}));
});
