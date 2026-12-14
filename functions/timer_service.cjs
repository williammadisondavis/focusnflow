const {Timestamp, FieldValue} = require('firebase-admin/firestore');
const {HttpsError} = require('firebase-functions/v2/https');
function fail(code, message) { throw new HttpsError(code, message); }
function createTimerService(db) {
  async function access(auth, groupId) {
    if (!auth || auth.token?.email_verified !== true) fail('unauthenticated','Sign in with a verified account.');
    if (typeof groupId !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(groupId)) fail('invalid-argument','Invalid group.');
    const domain = String(auth.token.email || '').toLowerCase().split('@').pop();
    if (!['gsu.edu','student.gsu.edu'].includes(domain)) {
      if ((await db.doc(`campusAccess/${auth.uid}`).get()).data()?.approved !== true) fail('permission-denied','Campus access required.');
    }
    if (!(await db.doc(`groups/${groupId}/members/${auth.uid}`).get()).exists) fail('permission-denied','Current membership required.');
  }
  async function getTimerClock(auth, data = {}) {
    await access(auth, data.groupId);
    return {serverNowMs: Date.now()};
  }
  async function controlTimer(auth, data = {}) {
    await access(auth, data.groupId);
    if (!['start','pause','resume'].includes(data.action) || !Number.isInteger(data.expectedRevision) || data.expectedRevision < 0) fail('invalid-argument','Invalid timer command.');
    if (data.action === 'start' && (!Number.isInteger(data.durationSeconds) || data.durationSeconds < 1 || data.durationSeconds > 7200)) fail('invalid-argument','Duration must be 1 to 7200 seconds.');
    const group = db.doc(`groups/${data.groupId}`), ref = group.collection('timer').doc('current');
    return db.runTransaction(async tx => {
      const [g, member, snapshot] = await tx.getAll(group, group.collection('members').doc(auth.uid), ref);
      if (!g.exists || g.data().ownerId !== auth.uid || !member.exists) fail('permission-denied','Only the group owner controls the timer.');
      const state = snapshot.data() || {state:'idle', revision:0, remainingAtPause:0};
      if (state.revision !== data.expectedRevision) fail('aborted','Timer changed. Review its current state and retry.');
      const now = Date.now();
      let remaining = state.state === 'running' ? Math.max(0, Math.ceil((state.endsAt.toMillis()-now)/1000)) : state.remainingAtPause;
      let nextState, endsAt = null;
      if (data.action === 'start') {
        if (state.state === 'running' && remaining > 0) fail('failed-precondition','Pause the active timer first.');
        remaining = data.durationSeconds; nextState = 'running'; endsAt = Timestamp.fromMillis(now+remaining*1000);
      } else if (data.action === 'pause') {
        if (state.state !== 'running') fail('failed-precondition','The timer is not running.');
        nextState = remaining === 0 ? 'completed' : 'paused';
      } else {
        if (state.state !== 'paused' || remaining <= 0) fail('failed-precondition','Only a paused timer with time left can resume.');
        nextState = 'running'; endsAt = Timestamp.fromMillis(now+remaining*1000);
      }
      const revision = state.revision+1;
      tx.set(ref, {state:nextState, remainingAtPause:remaining, endsAt, revision, updatedAt:FieldValue.serverTimestamp()});
      return {revision, state:nextState};
    });
  }
  return {getTimerClock, controlTimer};
}
module.exports = {createTimerService};
