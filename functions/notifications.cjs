const {createHash} = require('node:crypto');
const {FieldValue} = require('firebase-admin/firestore');

async function createMemberAlerts(db, eventId, groupId, type, targetId, excludeUid) {
  const members = await db.collection(`groups/${groupId}/members`).get();
  for (const member of members.docs) {
    if (member.id === excludeUid) continue;
    const key = createHash('sha256').update(`${eventId}_${member.id}`).digest('hex');
    const alert = db.doc(`notifications/${key}`);
    await db.runTransaction(async tx => {
      const [existing, currentMember] = await tx.getAll(alert, member.ref);
      if (existing.exists || !currentMember.exists) return;
      tx.create(alert, {recipientUid: member.id, groupId, type, targetId,
        createdAt: FieldValue.serverTimestamp()});
    });
  }
}
module.exports = {createMemberAlerts};
