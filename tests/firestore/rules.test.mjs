import {before, beforeEach, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, getDoc, setDoc, serverTimestamp} from 'firebase/firestore';

let env;
const projectId = 'demo-focusnflow';
const path = 'users/alice/private/preferences';
const preferences = () => ({
  schemaVersion: 1, displayName: 'Demo Student', courseIds: ['cs101'],
  availability: Object.fromEntries(['mon','tue','wed','thu','fri','sat','sun'].map(day =>
    [day, {enabled: false, startMinute: 540, endMinute: 1020}])),
  timezone: 'America/New_York', shareContactWithMembers: false, updatedAt: serverTimestamp(),
});
const db = (uid = 'alice', email = 'alice@student.gsu.edu', verified = true) =>
  env.authenticatedContext(uid, {email, email_verified: verified}).firestore();

before(async () => {
  const address = process.env.FIRESTORE_EMULATOR_HOST;
  if (!address) throw new Error('Run with firebase emulators:exec; never target production.');
  const [host, port] = address.split(':');
  env = await initializeTestEnvironment({projectId,
    firestore: {host, port: Number(port), rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8')}});
});
beforeEach(async () => { await env.clearFirestore(); });
after(async () => { if (env) await env.cleanup(); });

test('Verified campus owner can save/read preferences', async () => {
  const ref = doc(db(), path);
  await assertSucceeds(setDoc(ref, preferences()));
  await assertSucceeds(getDoc(ref));
});
test('Anonymous, unverified and non-campus accounts cannot write', async () => {
  await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(), path), preferences()));
  await assertFails(setDoc(doc(db('alice', 'alice@student.gsu.edu', false), path), preferences()));
  await assertFails(setDoc(doc(db('alice', 'alice@gmail.com'), path), preferences()));
});
test('Another campus user cannot read or write private preferences', async () => {
  await assertSucceeds(setDoc(doc(db(), path), preferences()));
  await assertFails(getDoc(doc(db('bob'), path)));
  await assertFails(setDoc(doc(db('bob'), path), preferences()));
});
test('Client cannot self-approve; admin-approved verified demo account works', async () => {
  const demo = db('alice', 'alice@gmail.com');
  await assertFails(setDoc(doc(demo, 'campusAccess/alice'), {approved: true}));
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'campusAccess/alice'), {approved: true});
  });
  await assertSucceeds(setDoc(doc(demo, path), preferences()));
});
test('Exact availability/name boundary passes; reversed times and extra role fail', async () => {
  const ref = doc(db(), path);
  const exact = preferences();
  exact.displayName = 'a'.repeat(60);
  exact.availability.mon = {enabled: true, startMinute: 0, endMinute: 1440};
  await assertSucceeds(setDoc(ref, exact));
  const reversed = preferences();
  reversed.availability.mon.endMinute = 500;
  await assertFails(setDoc(ref, reversed));
  await assertFails(setDoc(ref, {...preferences(), role: 'admin'}));
  await assertFails(setDoc(ref, {...preferences(), displayName: 'a'.repeat(61)}));
  await assertFails(setDoc(ref, {...preferences(), courseIds: ['unknown']}));
});
test('Campus-lookalike domain and revoked demo access fail', async () => {
  await assertFails(setDoc(doc(db('alice', 'alice@student.gsu.edu.evil.com'), path), preferences()));
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'campusAccess/alice'), {approved: false});
  });
  await assertFails(setDoc(doc(db('alice', 'alice@gmail.com'), path), preferences()));
});
