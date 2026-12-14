const {FieldValue, Timestamp} = require('firebase-admin/firestore');
const {HttpsError} = require('firebase-functions/v2/https');
function fail(code, message) { throw new HttpsError(code, message); }
function id(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(value)) fail('invalid-argument', 'Invalid record ID.');
  return value;
}
function overlaps(a, b) { return a.startAt.toMillis() < b.endAt.toMillis() && b.startAt.toMillis() < a.endAt.toMillis(); }
function localParts(ms, timezone) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat('en-US', {timeZone: timezone,
    weekday: 'short', year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', hourCycle: 'h23'}).formatToParts(new Date(ms)).map(p => [p.type,p.value]));
  return {day: parts.weekday.toLowerCase(), date: `${parts.year}-${parts.month}-${parts.day}`,
    minute: Number(parts.hour) * 60 + Number(parts.minute)};
}
function fitsAvailability(preferences, start, end) {
  if (!preferences || !['America/New_York','UTC'].includes(preferences.timezone)) return false;
  const first = localParts(start, preferences.timezone);
  const last = localParts(end - 1, preferences.timezone);
  const endpoint = localParts(end, preferences.timezone);
  const day = preferences.availability?.[first.day];
  return first.date === last.date && day?.enabled === true &&
    first.minute >= day.startMinute && (endpoint.date === first.date ? endpoint.minute : 1440) <= day.endMinute;
}

function createStudyService(db) {
  async function authorize(auth) {
    if (!auth || auth.token?.email_verified !== true) fail('unauthenticated', 'A verified account is required.');
    const domain = String(auth.token.email || '').toLowerCase().split('@').pop();
    if (!['gsu.edu','student.gsu.edu'].includes(domain)) {
      const access = await db.doc(`campusAccess/${auth.uid}`).get();
      if (access.data()?.approved !== true) fail('permission-denied', 'Campus or approved demo access is required.');
    }
    return auth.uid;
  }
  function interval(data) {
    const start = data.startAtMs, end = data.endAtMs;
    if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || start % 60000 || end % 60000 ||
        start < Date.now() || end - start < 15 * 60000 || end - start > 180 * 60000 ||
        start > Date.now() + 30 * 86400000) {
      fail('invalid-argument', 'Choose a future session within 30 days, lasting 15 to 180 whole minutes.');
    }
    return {startAt: Timestamp.fromMillis(start), endAt: Timestamp.fromMillis(end)};
  }
  async function conflicts(tx, collection, proposed, key) {
    const result = await tx.get(collection.where('endAt','>', proposed.startAt).limit(51));
    if (result.size > 50) fail('resource-exhausted', 'Too many upcoming bookings to check safely.');
    return result.docs.some(doc => doc.id !== key && overlaps(doc.data(), proposed));
  }

  async function proposeSession(auth, data = {}) {
    const uid = await authorize(auth);
    const groupId = id(data.groupId), sessionId = id(data.sessionId), roomId = id(data.roomId);
    if (!Number.isInteger(data.expectedRevision) || data.expectedRevision < 0) fail('invalid-argument','Revision is required.');
    const proposed = interval(data), key = `${groupId}_${sessionId}`;
    const group = db.doc(`groups/${groupId}`), session = group.collection('sessions').doc(sessionId);
    return db.runTransaction(async tx => {
      const [g, member, old, preferences, room, roomStatus] = await tx.getAll(group,
        group.collection('members').doc(uid), session, db.doc(`users/${uid}/private/preferences`),
        db.doc(`rooms/${roomId}`), db.doc(`rooms/${roomId}/status/current`));
      if (!g.exists || !member.exists) fail('permission-denied','Current group membership is required.');
      const previous = old.data();
      if (previous && previous.creatorId !== uid && g.data().ownerId !== uid) fail('permission-denied','Only the proposer or owner can revise this session.');
      const same = previous && previous.roomId === roomId && previous.startAt.toMillis() === data.startAtMs && previous.endAt.toMillis() === data.endAtMs;
      if (same && previous.revision === data.expectedRevision + 1 && previous.updatedBy === uid) return {sessionId, revision: previous.revision};
      if ((previous?.revision || 0) !== data.expectedRevision) fail('aborted','Session changed. Reopen it before editing.');
      if (!room.exists || room.data().capacity < g.data().memberCount || roomStatus.data()?.unavailable === true) {
        fail('failed-precondition','Choose an available room large enough for the group.');
      }
      if (!fitsAvailability(preferences.data(), data.startAtMs, data.endAtMs)) fail('failed-precondition','This time is outside your saved availability.');
      // Read version sentinels so concurrent accepts/revisions serialize.
      const actorSchedule = db.doc(`users/${uid}/private/schedule`);
      await tx.get(actorSchedule);
      await tx.get(db.doc(`rooms/${roomId}/private/schedule`));
      if (await conflicts(tx, db.collection(`users/${uid}/bookings`), proposed, key)) fail('already-exists','You already accepted an overlapping session.');
      if (await conflicts(tx, db.collection(`rooms/${roomId}/bookings`), proposed, key)) fail('already-exists','The room has an overlapping reservation.');
      const accepted = previous?.acceptedUids || [];
      const scheduleRefs = accepted.map(person => db.doc(`users/${person}/private/schedule`));
      const scheduleStates = scheduleRefs.length ? await tx.getAll(...scheduleRefs) : [];
      let oldRoomSchedule;
      if (previous && accepted.length) oldRoomSchedule = await tx.get(db.doc(`rooms/${previous.roomId}/private/schedule`));
      for (let n = 0; n < accepted.length; n++) {
        tx.delete(db.doc(`users/${accepted[n]}/bookings/${key}`));
        tx.set(scheduleRefs[n], {revision: (scheduleStates[n].data()?.revision || 0) + 1});
      }
      if (oldRoomSchedule) {
        tx.delete(db.doc(`rooms/${previous.roomId}/bookings/${key}`));
        tx.set(oldRoomSchedule.ref, {revision: (oldRoomSchedule.data()?.revision || 0) + 1});
      }
      const revision = data.expectedRevision + 1;
      tx.set(session, {...proposed, roomId, creatorId: previous?.creatorId || uid,
        revision, acceptedUids: [], status: 'proposed', updatedBy: uid,
        updatedAt: FieldValue.serverTimestamp()});
      return {sessionId, revision};
    });
  }

  async function acceptSession(auth, data = {}) {
    const uid = await authorize(auth);
    const groupId = id(data.groupId), sessionId = id(data.sessionId), key = `${groupId}_${sessionId}`;
    const group = db.doc(`groups/${groupId}`), session = group.collection('sessions').doc(sessionId);
    return db.runTransaction(async tx => {
      const [g, member, snapshot, preferences, schedule] = await tx.getAll(group,
        group.collection('members').doc(uid), session, db.doc(`users/${uid}/private/preferences`),
        db.doc(`users/${uid}/private/schedule`));
      if (!g.exists || !member.exists || !snapshot.exists) fail('permission-denied','Current membership and a valid session are required.');
      const state = snapshot.data();
      if (state.revision !== data.expectedRevision) fail('aborted','Session changed. Review the new revision before accepting.');
      if (state.acceptedUids.includes(uid)) return {accepted: true, duplicate: true};
      if (state.startAt.toMillis() <= Date.now()) fail('failed-precondition','This session has already started.');
      if (!fitsAvailability(preferences.data(), state.startAt.toMillis(), state.endAt.toMillis())) fail('failed-precondition','This time is outside your saved availability.');
      const [room, status, roomSchedule] = await tx.getAll(db.doc(`rooms/${state.roomId}`),
        db.doc(`rooms/${state.roomId}/status/current`), db.doc(`rooms/${state.roomId}/private/schedule`));
      if (!room.exists || room.data().capacity < g.data().memberCount || status.data()?.unavailable === true) fail('failed-precondition','The room is unavailable or too small.');
      if (await conflicts(tx, db.collection(`users/${uid}/bookings`), state, key)) fail('already-exists','You already accepted an overlapping session.');
      if (await conflicts(tx, db.collection(`rooms/${state.roomId}/bookings`), state, key)) fail('already-exists','The room has an overlapping reservation.');
      const acceptedUids = [...state.acceptedUids, uid];
      const booking = {groupId, sessionId, sessionRevision: state.revision,
        roomId: state.roomId, startAt: state.startAt, endAt: state.endAt};
      tx.set(db.doc(`users/${uid}/bookings/${key}`), booking);
      tx.set(schedule.ref, {revision: (schedule.data()?.revision || 0) + 1});
      tx.set(db.doc(`rooms/${state.roomId}/bookings/${key}`), booking);
      tx.set(roomSchedule.ref, {revision: (roomSchedule.data()?.revision || 0) + 1});
      tx.update(session, {acceptedUids, status: acceptedUids.length >= g.data().memberCount ? 'accepted' : 'partlyAccepted'});
      return {accepted: true, duplicate: false};
    });
  }
  return {proposeSession, acceptSession};
}
async function prepareMemberCleanup(db, tx, uid, groupId, remainingCount) {
  const now = Timestamp.now();
  const bookings = await tx.get(db.collection(`users/${uid}/bookings`)
    .where('groupId','==',groupId).where('endAt','>',now).limit(51));
  const sessions = await tx.get(db.collection(`groups/${groupId}/sessions`).where('endAt','>',now).limit(51));
  if (bookings.size > 50 || sessions.size > 50) fail('resource-exhausted','Too many records to clean up safely.');
  if (bookings.empty && sessions.empty) return () => {};
  const schedule = bookings.empty ? null : await tx.get(db.doc(`users/${uid}/private/schedule`));
  const roomIds = [...new Set(bookings.docs.map(b => b.data().roomId))];
  const roomSchedules = roomIds.length ? await tx.getAll(...roomIds.map(room => db.doc(`rooms/${room}/private/schedule`))) : [];
  const sessionStates = new Map(sessions.docs.map(session => [session.id, session.data()]));
  return () => {
    if (schedule) tx.set(schedule.ref, {revision: (schedule.data()?.revision || 0) + 1});
    for (const session of sessions.docs) {
      const acceptedUids = (session.data().acceptedUids || []).filter(person => person !== uid);
      tx.update(session.ref, {acceptedUids,
        status: acceptedUids.length === 0 ? 'proposed' : acceptedUids.length >= remainingCount ? 'accepted' : 'partlyAccepted'});
    }
    const releasedRooms = new Set();
    for (const booking of bookings.docs) {
      tx.delete(booking.ref);
      const state = sessionStates.get(booking.data().sessionId);
      const acceptedUids = (state?.acceptedUids || []).filter(person => person !== uid);
      if (acceptedUids.length === 0) {
        tx.delete(db.doc(`rooms/${booking.data().roomId}/bookings/${booking.id}`));
        releasedRooms.add(booking.data().roomId);
      }
    }
    for (const state of roomSchedules) {
      if (releasedRooms.has(state.ref.parent.parent.id)) tx.set(state.ref, {revision: (state.data()?.revision || 0) + 1});
    }
  };
}
module.exports = {createStudyService, fitsAvailability, overlaps, prepareMemberCleanup};
