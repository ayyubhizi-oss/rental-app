const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { onCall,HttpsError } = require('firebase-functions/v2/https');
const { types,price,fee,overlaps } = require('./domain');
const db=getFirestore(), now=()=>FieldValue.serverTimestamp();
const time=ms=>Timestamp.fromMillis(ms);
function check(ok,message='Action not allowed',code='failed-precondition'){
  if(!ok) throw new HttpsError(code,message);
}
function id(value){
  check(typeof value==='string' && /^[a-zA-Z0-9_-]{1,160}$/.test(value),'Invalid identifier','invalid-argument');
  return value;
}
function call(handler,options={}) {
  return onCall({enforceAppCheck:process.env.ENFORCE_APP_CHECK==='true',...options},async req=>{
    check(req.auth,'Sign in first','unauthenticated');
    return handler(req.auth.uid,req.data||{},req.auth.token);
  });
}
function listingRef(d){
  check(types.includes(d.listingType));
  return db.collection(d.listingType).doc(id(d.listingId));
}
const bookingRef=d=>db.collection('bookings').doc(id(d.bookingId));
const paymentRef=ref=>db.collection('payments').doc(ref.id);
const blockRef=ref=>db.collection('listings_blocked').doc('confirmed_'+ref.id);
const lockRef=b=>db.collection('listing_reservations').doc(b.listingType+'_'+b.listingId);
const mirror=(b,ref)=>listingRef(b).collection('bookings').doc(ref.id);
function status(tx,ref,b,newStatus,extra={}){
  tx.update(ref,{status:newStatus,updatedAt:now(),...extra});
  tx.set(mirror(b,ref),{status:newStatus,ownerId:b.ownerId,renterId:b.renterId,updatedAt:now()},{merge:true});
}
async function available(tx,b,ignore){
  const key=lockRef(b);
  const [lock,old,blocks,bookings]=await Promise.all([
    tx.get(key),tx.get(db.collection('listing_reservations').doc(b.listingId)),
    tx.get(db.collection('listings_blocked').where('listingId','==',b.listingId)),
    tx.get(db.collection('bookings').where('listingId','==',b.listingId))
  ]);
  const ranges=[];
  for(const s of [lock,old]) ranges.push(...(s.data()?.reservations||[]),...(s.data()?.blockedRanges||[]));
  for(const doc of blocks.docs) {
    const row=doc.data();
    if(!row.listingType||row.listingType===b.listingType) ranges.push(row);
  }
  for(const doc of bookings.docs){
    const row=doc.data();
    if(doc.id!==ignore && row.listingType===b.listingType && ['confirmed','awaitingPayment'].includes(row.status))
      ranges.push({start:row.startDate,end:row.endDate});
  }
  for(const r of ranges) check(!overlaps(b.startDate.toMillis(),b.endDate.toMillis(),r.start.toMillis(),r.end.toMillis()),'Dates unavailable');
  return lock.data()?.reservations||[];
}
const createBooking=call(async(uid,d,token)=>{
  const listing=listingRef(d);
  const ref=db.collection('bookings').doc(id(d.requestId));
  return db.runTransaction(async tx=>{
    const existing=await tx.get(ref);
    if(existing.exists){check(existing.data().renterId===uid);return {bookingId:ref.id};}
    const l=(await tx.get(listing)).data();
    check(l && l.userId!==uid && l.isActive!==false && !l.deleted,'Listing unavailable');
    const online=d.paymentMethod==='card';
    check(online || d.paymentMethod==='cash','Unsupported payment method');
    if(online) check(await eligible(l,tx),'Online payment unavailable');
    let quote;
    try{quote=price(l,d.start,d.end);}catch(e){check(false,e.message);}
    check(d.currency===quote.currency && Math.abs(quote.totalPrice-d.totalPrice)<0.000001,'Price changed. Refresh listing.');
    const {start,end,...amounts}=quote;
    check(typeof d.renterPhone==='string' && /^\+\d{1,4}[\d ()-]{6,24}$/.test(d.renterPhone),'Invalid phone');
    const b={...amounts,listingType:d.listingType,listingId:d.listingId,listingTitle:l.title,
      listingImage:l.images?.[0]||null,rentalPeriod:l.rentalPeriod||'day',ownerId:l.userId,
      ownerName:l.userName||'Owner',renterId:uid,renterName:token.name||'Renter',renterEmail:token.email||'',
      renterPhone:d.renterPhone,renterMessage:String(d.renterMessage||'').slice(0,1000),
      startDate:time(start),endDate:time(end),startDay:d.start,endDay:d.end,timeZone:l.timeZone||'UTC',
      paymentMethod:d.paymentMethod,status:'pending',createdAt:now(),updatedAt:now(),schemaVersion:2};
    await available(tx,b);
    const quota=db.collection('bookingLimits').doc(uid);
    const last=(await tx.get(quota)).data();
    check(!last || Date.now()-last.at.toMillis()>=3000,'Wait before sending another request');
    tx.set(quota,{at:now()});
    tx.create(ref,b);
    tx.create(mirror(b,ref),{bookingId:ref.id,ownerId:l.userId,renterId:uid,status:'pending',createdAt:now()});
    return {bookingId:ref.id};
  });
});
async function eligible(l,tx){
  if(process.env.ONLINE_PAYMENTS!=='true'|| !['EUR','USD','GBP','CAD','AUD','CHF'].includes(l.currency))return false;
  const r=db.collection('merchantAccounts').doc(l.userId);
  return (await (tx?tx.get(r):r.get())).data()?.enabled===true;
}
const paymentOptions=call(async(_,d)=>{
  const l=(await listingRef(d).get()).data();
  return {online:!!l && await eligible(l)};
});
const confirmBooking=call(async(uid,d)=>db.runTransaction(async tx=>{
  const ref=bookingRef(d), b=(await tx.get(ref)).data();
  check(b?.ownerId===uid && b.status==='pending');
  const listing=listingRef(b),l=(await tx.get(listing)).data();
  check(l?.userId===uid && l.isActive!==false && !l.deleted,'Listing unavailable');
  check(b.schemaVersion===2 && b.endDate.toMillis()>Date.now(),'Expired or unverified request');
  const online=b.paymentMethod==='card';
  if(online)check(await eligible(l,tx) && l.currency===b.currency,'Online payment unavailable');
  const privateData=(await tx.get(listing.collection('private').doc('contact'))).data()||{};
  const reservations=await available(tx,b,ref.id);
  const range={start:b.startDate,end:b.endDate,bookingId:ref.id};
  tx.set(lockRef(b),{listingId:b.listingId,listingType:b.listingType,reservations:[...reservations,range],updatedAt:now()},{merge:true});
  tx.set(blockRef(ref),{...range,listingId:b.listingId,listingType:b.listingType,ownerId:uid,kind:'confirmed_booking'});
  const commissionMinor=online?fee(b.amountMinor):0;
  tx.create(paymentRef(ref),{bookingId:ref.id,payerId:b.renterId,receiverId:uid,listingId:b.listingId,
    listingTitle:b.listingTitle,method:b.paymentMethod,amount:b.totalPrice,amountMinor:b.amountMinor,
    commissionMinor,currency:b.currency,status:'pending',createdAt:now()});
  tx.set(ref.collection('private').doc('contact'),privateData);
  status(tx,ref,b,online?'awaitingPayment':'confirmed',{paymentId:ref.id,paymentStatus:'pending',commissionMinor,
    ...(online?{expiresAt:time(Date.now()+1800000)}:{contractStatus:'queued',ownerPhone:privateData.phone||null})});
}));
const confirmCashPayment=call(async(uid,d)=>db.runTransaction(async tx=>{
  const ref=bookingRef(d),b=(await tx.get(ref)).data();
  check(b?.ownerId===uid && b.status==='confirmed' && b.paymentMethod==='cash' && b.paymentStatus==='pending');
  tx.update(db.collection('payments').doc(id(b.paymentId)),{status:'completed',completedAt:now()});
  tx.update(ref,{paymentStatus:'completed',updatedAt:now()});
}));
async function release(tx,ref,b,expired=false){
  const lock=lockRef(b),snap=await tx.get(lock);
  const old=lock.parent.doc(b.listingId),legacy=await tx.get(old);
  for(const s of [snap,legacy])if(s.exists){
    const reservations=(s.data().reservations||[]).filter(r=>r.bookingId?r.bookingId!==ref.id:
      !(r.start.isEqual(b.startDate)&&r.end.isEqual(b.endDate)));
    tx.update(s.ref,{reservations,updatedAt:now()});
  }
  tx.delete(blockRef(ref));
  const paid=b.paymentStatus==='completed';
  const paymentStatus=paid?(b.paymentMethod==='cash'?'manualRefund':'refundPending'):'cancelled';
  if(b.paymentId)tx.set(db.collection('payments').doc(id(b.paymentId)),{status:paymentStatus},{merge:true});
  status(tx,ref,b,expired?'expired':'cancelled',{paymentStatus,cancelRequestedBy:null});
}
function cancellation(respond){
  return call(async(uid,d)=>db.runTransaction(async tx=>{
    const ref=bookingRef(d),b=(await tx.get(ref)).data();
    check(b && [b.ownerId,b.renterId].includes(uid));
    if(b.status==='pending'&&!respond)return status(tx,ref,b,'cancelled');
    check(b.status==='confirmed' && b.startDate.toMillis()>Date.now(),'Rental has started');
    if(!respond){
      check(!b.cancelRequestedBy);
      tx.update(ref,{cancelRequestedBy:uid,updatedAt:now()});
    }else{
      check(b.cancelRequestedBy && uid!==b.cancelRequestedBy && typeof d.accept==='boolean');
      if(d.accept) await release(tx,ref,b);
      else tx.update(ref,{cancelRequestedBy:null,updatedAt:now()});
    }
  }));
}
module.exports={api:{createBooking,confirmBooking,confirmCashPayment,paymentOptions,
  requestCancellation:cancellation(false),respondToCancellation:cancellation(true)},
  db,call,check,id,bookingRef,paymentRef,listingRef,release,status,now};
