const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {onCall} = require('firebase-functions/v2/https');
const {setGlobalOptions} = require('firebase-functions/v2');
const {createCampusService} = require('./campus_service.cjs');
initializeApp();
setGlobalOptions({region: 'us-east1', maxInstances: 2, minInstances: 0,
  memory: '256MiB', timeoutSeconds: 30});
const service = createCampusService(getFirestore());
for (const name of Object.keys(service)) {
  exports[name] = onCall(request => service[name](request.auth, request.data));
}
