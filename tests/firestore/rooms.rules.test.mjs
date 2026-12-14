import {before, beforeEach, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, getDoc, getDocs, collection, setDoc, deleteDoc} from 'firebase/firestore';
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
    const db = context.firestore();
    await setDoc(doc(db, 'rooms/r101'), {name: 'Demo Room', capacity: 4});
    await setDoc(doc(db, 'groups/demo'), {ownerId: 'alice', courseId: 'cs101', memberCount: 1, capacity: 2});
    await setDoc(doc(db, 'groups/demo/members/alice'), {role: 'owner'});
  });
});
after(async () => { if (env) await env.cleanup(); });
const account = uid => env.authenticatedContext(uid, {email: `${uid}@student.gsu.edu`, email_verified: true}).firestore();
test('Campus users discover rooms but cannot publish occupancy or forge a group', async () => {
  const db = account('alice');
  await assertSucceeds(getDoc(doc(db, 'rooms/r101')));
  await assertFails(setDoc(doc(db, 'rooms/r101/status/current'), {occupancy: 0}));
  await assertFails(setDoc(doc(db, 'groups/fake'), {ownerId: 'alice'}));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'rooms/r101')));
});
test('Members read membership; nonmembers cannot list or forge it', async () => {
  const alice = account('alice'), bob = account('bob');
  await assertSucceeds(getDocs(collection(alice, 'groups/demo/members')));
  await assertFails(getDocs(collection(bob, 'groups/demo/members')));
  await assertSucceeds(getDoc(doc(bob, 'groups/demo/members/bob')));
  await assertFails(setDoc(doc(bob, 'groups/demo/members/bob'), {role: 'owner'}));
  await assertFails(deleteDoc(doc(alice, 'groups/demo/members/alice')));
});
