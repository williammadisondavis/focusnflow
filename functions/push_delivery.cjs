const {getMessaging} = require('firebase-admin/messaging');
const {FieldValue, Timestamp} = require('firebase-admin/firestore');
async function deliverPush(db, notificationId) {
  const ref=db.doc(`notifications/${notificationId}`);
  if(process.env.FIREBASE_AUTH_EMULATOR_HOST||process.env.FIRESTORE_EMULATOR_HOST){
    await ref.set({deliveryState:'local-only'}, {merge:true}); return;
  }
  const claim=await db.runTransaction(async tx=>{
    const snapshot=await tx.get(ref), data=snapshot.data();
    if(!data||data.deliveryState==='sent'||data.deliveryState==='skipped')return null;
    if(data.leaseUntil?.toMillis()>Date.now())throw new Error('Delivery lease is active; retry later.');
    tx.update(ref,{deliveryState:'sending',leaseUntil:Timestamp.fromMillis(Date.now()+60000)});
    return data;
  });
  if(!claim)return;
  const member=await db.doc(`groups/${claim.groupId}/members/${claim.recipientUid}`).get();
  if(!member.exists){await ref.update({deliveryState:'skipped',reason:'membership-ended'});return;}
  const devices=await db.collection(`users/${claim.recipientUid}/devices`).limit(20).get();
  const tokens=[...new Set(devices.docs.map(doc=>doc.data().token).filter(token=>typeof token==='string'))];
  if(tokens.length===0){await ref.update({deliveryState:'skipped',reason:'no-devices'});return;}
  const result=await getMessaging().sendEachForMulticast({tokens,
    notification:{title:'FocusNFlow',body:'Your study group has an update.'},
    data:{groupId:claim.groupId,type:claim.type,targetId:claim.targetId,notificationId}});
  await ref.update({deliveryState:'sent',successCount:result.successCount,failureCount:result.failureCount,
    deliveredAt:FieldValue.serverTimestamp()});
}
module.exports={deliverPush};
