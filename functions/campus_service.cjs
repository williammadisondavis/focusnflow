const {prepareMemberCleanup} = require('./study_service.cjs');
const {createHash} = require('node:crypto');
const {FieldValue, Timestamp} = require('firebase-admin/firestore');
const {HttpsError} = require('firebase-functions/v2/https');
const courses = {cs101: 'CS101 · Demo Programming', cs201: 'CS201 · Demo Data Structures', cs301: 'CS301 · Demo Networks'};
const rooms = [
  {id: 'r101', name: 'Demo Library 101', capacity: 4, amenities: ['quiet', 'power'], mapX: 0.15, mapY: 0.2},
  {id: 'r102', name: 'Demo Library 102', capacity: 6, amenities: ['whiteboard', 'power'], mapX: 0.65, mapY: 0.2},
  {id: 'r103', name: 'Demo Library 103', capacity: 8, amenities: ['quiet', 'whiteboard'], mapX: 0.15, mapY: 0.65},
  {id: 'r104', name: 'Demo Library 104', capacity: 4, amenities: ['power'], mapX: 0.65, mapY: 0.65},
  {id: 'r105', name: 'Demo Library 105', capacity: 2, amenities: ['quiet'], mapX: 0.4, mapY: 0.43},
];

function fail(code, message) { throw new HttpsError(code, message); }
function identifier(value, field) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(value)) {
    fail('invalid-argument', `Invalid ${field}.`);
  }
  return value;
}

function createCampusService(db) {
  async function authorize(auth, publisher = false) {
    if (!auth || auth.token?.email_verified !== true) fail('unauthenticated', 'A verified account is required.');
    const domain = String(auth.token.email || '').toLowerCase().split('@').pop();
    const access = await db.doc(`campusAccess/${auth.uid}`).get();
    const data = access.data() || {};
    if (!['gsu.edu', 'student.gsu.edu'].includes(domain) && data.approved !== true) {
      fail('permission-denied', 'Campus or approved demo access is required.');
    }
    if (publisher && data.publisher !== true) fail('permission-denied', 'Publisher access is required.');
    return auth.uid;
  }

  async function seedCampusDemo(auth) {
    await authorize(auth, true);
    await db.runTransaction(async tx => {
      const refs = [...Object.keys(courses).map(id => db.doc(`courses/${id}`)),
        ...rooms.map(room => db.doc(`rooms/${room.id}`)),
        ...rooms.filter(room => room.id !== 'r104').map(room => db.doc(`rooms/${room.id}/status/current`))];
      const snapshots = await tx.getAll(...refs);
      const existing = new Set(snapshots.filter(s => s.exists).map(s => s.ref.path));
      for (const [id, name] of Object.entries(courses)) {
        const ref = db.doc(`courses/${id}`);
        if (!existing.has(ref.path)) tx.set(ref, {name, synthetic: true});
      }
      for (const room of rooms) {
        const {id, ...metadata} = room;
        const ref = db.doc(`rooms/${id}`);
        if (!existing.has(ref.path)) tx.set(ref, {...metadata, source: 'simulated', synthetic: true});
        const status = db.doc(`rooms/${id}/status/current`);
        if (id !== 'r104' && !existing.has(status.path)) {
          tx.set(status, {source: 'simulated', occupancy: id === 'r102' ? room.capacity : 1,
            unavailable: id === 'r105', reportedAt: Timestamp.fromMillis(Date.now() - (id === 'r103' ? 360000 : 0))});
        }
      }
    });
    return {seeded: true};
  }

  async function publishRoomStatus(auth, data = {}) {
    await authorize(auth, true);
    const roomId = identifier(data.roomId, 'room');
    const allowed = ['fresh', 'full', 'stale', 'unknown', 'unavailable'];
    if (!allowed.includes(data.mode)) fail('invalid-argument', 'Choose a valid occupancy mode.');
    const room = await db.doc(`rooms/${roomId}`).get();
    if (!room.exists) fail('not-found', 'Room does not exist.');
    const ref = room.ref.collection('status').doc('current');
    if (data.mode === 'unknown') { await ref.delete(); return {published: true}; }
    await ref.set({source: 'simulated', occupancy: data.mode === 'full' ? room.data().capacity : 1,
      unavailable: data.mode === 'unavailable',
      reportedAt: Timestamp.fromMillis(Date.now() - (data.mode === 'stale' ? 360000 : 0))});
    return {published: true};
  }

  async function createGroup(auth, data = {}) {
    const uid = await authorize(auth);
    const courseId = identifier(data.courseId, 'course');
    if (typeof data.name !== 'string' || !data.name.trim() || data.name.trim().length > 60) {
      fail('invalid-argument', 'Group name must be 1 to 60 characters.');
    }
    if (!Number.isInteger(data.capacity) || data.capacity < 2 || data.capacity > 12) {
      fail('invalid-argument', 'Capacity must be between 2 and 12.');
    }
    const name = data.name.trim();
    // Repeated creation with the same owner/course/name/capacity returns one group.
    const groupId = createHash('sha256').update(JSON.stringify([uid, courseId, name, data.capacity])).digest('hex').slice(0, 32);
    const group = db.doc(`groups/${groupId}`);
    await db.runTransaction(async tx => {
      const [preferences, course, previous] = await tx.getAll(
        db.doc(`users/${uid}/private/preferences`), db.doc(`courses/${courseId}`), group);
      if (!course.exists) fail('not-found', 'Course does not exist.');
      if (!preferences.data()?.courseIds?.includes(courseId)) fail('failed-precondition', 'Save this course in your study preferences first.');
      if (previous.exists) return;
      tx.set(group, {courseId, name, capacity: data.capacity, ownerId: uid,
        memberCount: 1, createdAt: FieldValue.serverTimestamp()});
      tx.set(group.collection('members').doc(uid), {role: 'owner',
        displayName: preferences.data().displayName || 'Study member', joinedAt: FieldValue.serverTimestamp()});
    });
    return {groupId};
  }

  async function joinGroup(auth, data = {}) {
    const uid = await authorize(auth);
    const group = db.doc(`groups/${identifier(data.groupId, 'group')}`);
    return db.runTransaction(async tx => {
      const [snapshot, member, preferences] = await tx.getAll(group,
        group.collection('members').doc(uid), db.doc(`users/${uid}/private/preferences`));
      if (!snapshot.exists) fail('not-found', 'Group does not exist.');
      if (member.exists) return {joined: true, alreadyMember: true};
      const state = snapshot.data();
      if (!preferences.data()?.courseIds?.includes(state.courseId)) fail('failed-precondition', 'Save this course in your preferences first.');
      if (state.memberCount >= state.capacity) fail('resource-exhausted', 'The group is full.');
      tx.set(group.collection('members').doc(uid), {role: 'member',
        displayName: preferences.data().displayName || 'Study member', joinedAt: FieldValue.serverTimestamp()});
      tx.update(group, {memberCount: state.memberCount + 1});
      return {joined: true, alreadyMember: false};
    });
  }

  async function remove(auth, data, self) {
    const uid = await authorize(auth);
    const group = db.doc(`groups/${identifier(data.groupId, 'group')}`);
    const target = self ? uid : identifier(data.memberUid, 'member');
    return db.runTransaction(async tx => {
      const [snapshot, actor, member] = await tx.getAll(group,
        group.collection('members').doc(uid), group.collection('members').doc(target));
      if (!snapshot.exists) fail('not-found', 'Group does not exist.');
      const state = snapshot.data();
      if (!actor.exists && !self) fail('permission-denied', 'Only the group owner can remove members.');
      if (!self && state.ownerId !== uid) fail('permission-denied', 'Only the group owner can remove members.');
      if (target === state.ownerId) fail('failed-precondition', 'The owner must stay in the group.');
      if (!member.exists) return {removed: false};
      const cleanup = await prepareMemberCleanup(db, tx, target, group.id, Math.max(1, state.memberCount - 1));
      cleanup();
      tx.delete(member.ref);
      tx.update(group, {memberCount: Math.max(1, state.memberCount - 1)});
      return {removed: true};
    });
  }

  return {seedCampusDemo, publishRoomStatus, createGroup, joinGroup,
    leaveGroup: (auth, data = {}) => remove(auth, data, true),
    removeGroupMember: (auth, data = {}) => remove(auth, data, false)};
}
module.exports = {createCampusService};
