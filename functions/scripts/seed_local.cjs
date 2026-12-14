// Refuse to seed a live project. Passwords below belong only to local demo users.
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {createCampusService} = require('../campus_service.cjs');
initializeApp({projectId: 'demo-focusnflow'});
const db = getFirestore();
async function main() {
  const availability = Object.fromEntries(['mon','tue','wed','thu','fri','sat','sun'].map(day =>
    [day, {enabled: day === 'mon', startMinute: 540, endMinute: 1020}]));
  for (let n = 1; n <= 3; n++) {
    const uid = `demo-student-${n}`;
    const account = {email: `student${n}@example.com`, password: 'FocusDemo123!', emailVerified: true, displayName: `Demo Student ${n}`};
    try { await getAuth().getUser(uid); await getAuth().updateUser(uid, account); }
    catch (error) {
      if (error.code !== 'auth/user-not-found') throw error;
      await getAuth().createUser({uid, ...account});
    }
    await db.doc(`campusAccess/${uid}`).set({approved: true, publisher: n === 1});
    const preferences = db.doc(`users/${uid}/private/preferences`);
    if (!(await preferences.get()).exists) {
      await preferences.set({schemaVersion: 1, displayName: account.displayName,
        courseIds: ['cs101', 'cs201', 'cs301'], availability, timezone: 'America/New_York',
        shareContactWithMembers: false, updatedAt: FieldValue.serverTimestamp()});
    }
  }
  await createCampusService(db).seedCampusDemo({uid: 'demo-student-1',
    token: {email: 'student1@example.com', email_verified: true}});
  const owner = {uid: 'demo-student-1', token: {email: 'student1@example.com', email_verified: true}};
  const service = createCampusService(db);
  const {groupId} = await service.createGroup(owner, {name: 'CS101 Study Group', courseId: 'cs101', capacity: 2});
  await service.joinGroup({uid: 'demo-student-2', token: {email: 'student2@example.com', email_verified: true}}, {groupId});
  const now = new Date();
  for (const uid of ['demo-student-1','demo-student-2']) {
    for (let n=1;n<=3;n++) {
      const ref=db.doc(`users/${uid}/tasks/demo-task-${n}`);
      if (!(await ref.get()).exists) await ref.set({courseId:'cs101',title:['Read chapter','Review notes','Practice problems'][n-1],
        minutes:[30,45,45][n-1],dueAt:require('firebase-admin/firestore').Timestamp.fromMillis(Date.UTC(now.getUTCFullYear(),now.getUTCMonth(),now.getUTCDate()+n,21)),
        completed:false,updatedAt:FieldValue.serverTimestamp()});
    }
  }
  console.log('Local demo ready. Accounts: student1@example.com through student3@example.com.');
  console.log('Local-only password: FocusDemo123! Student 1 can publish simulated occupancy.');
}
main().then(() => process.exit(0)).catch(error => {console.error(error.message); process.exit(1);});
