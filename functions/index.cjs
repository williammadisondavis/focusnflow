const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {onCall} = require('firebase-functions/v2/https');
const {setGlobalOptions} = require('firebase-functions/v2');
const {createCampusService} = require('./campus_service.cjs');
const {createStudyService} = require('./study_service.cjs');
const {createTimerService} = require('./timer_service.cjs');
const {createMemberAlerts} = require('./notifications.cjs');
const {onDocumentCreated, onDocumentWritten} = require('firebase-functions/v2/firestore');
initializeApp();
setGlobalOptions({region: 'us-east1', maxInstances: 2, minInstances: 0,
  memory: '256MiB', timeoutSeconds: 30});
const db = getFirestore();
const service = {...createCampusService(db), ...createStudyService(db), ...createTimerService(db)};
for (const name of Object.keys(service)) {
  exports[name] = onCall(request => service[name](request.auth, request.data));
}

exports.onMessageCreated = onDocumentCreated('groups/{groupId}/messages/{messageId}', async event => {
  const message = event.data?.data();
  if (!message || message.deletedAt) return;
  await createMemberAlerts(db, event.id, event.params.groupId, 'message', event.params.messageId, message.senderId);
});
exports.onSessionChanged = onDocumentWritten('groups/{groupId}/sessions/{sessionId}', async event => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!after || before?.revision === after.revision) return;
  await createMemberAlerts(db, event.id, event.params.groupId, 'session', event.params.sessionId, after.updatedBy);
});

const {deliverPush} = require('./push_delivery.cjs');
exports.deliverNotification = onDocumentCreated({document:'notifications/{notificationId}',retry:true}, event => deliverPush(db,event.params.notificationId));
