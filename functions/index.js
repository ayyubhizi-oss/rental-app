const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { defineSecret } = require('firebase-functions/params');
const { HttpsError, onCall } = require('firebase-functions/v2/https');

initializeApp();
const db = getFirestore();
const oneSignalApiKey = defineSecret('ONESIGNAL_REST_API_KEY');
const oneSignalAppId = 'YOUR_ONESIGNAL_APP_ID';
const listingTypes = new Set(['houses', 'cars', 'garages']);

function overlaps(start, end, otherStart, otherEnd) {
  return start < otherEnd && end > otherStart;
}

function validRange(range) {
  return range && range.start instanceof Timestamp && range.end instanceof Timestamp &&
      range.start.toMillis() < range.end.toMillis();
}

function rangesFrom(value) {
  return Array.isArray(value) ? value.filter(validRange) : [];
}

exports.confirmBooking = onCall(async (request) => {
  const uid = request.auth?.uid;
  const bookingId = request.data?.bookingId;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in to confirm bookings.');
  if (typeof bookingId !== 'string' || !bookingId) {
    throw new HttpsError('invalid-argument', 'A booking ID is required.');
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  await db.runTransaction(async (tx) => {
    const bookingSnap = await tx.get(bookingRef);
    if (!bookingSnap.exists) throw new HttpsError('not-found', 'Booking not found.');
    const booking = bookingSnap.data();
    const type = booking.listingType;
    const listingId = booking.listingId;
    if (booking.ownerId !== uid || !listingTypes.has(type) || !listingId) {
      throw new HttpsError('permission-denied', 'Only the listing owner can confirm this booking.');
    }
    if (booking.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'This booking has already been handled.');
    }
    if (!validRange({ start: booking.startDate, end: booking.endDate })) {
      throw new HttpsError('failed-precondition', 'The booking dates are invalid.');
    }

    const listingRef = db.collection(type).doc(listingId);
    const lockRef = db.collection('listing_reservations').doc(`${type}_${listingId}`);
    const legacyLockRef = db.collection('listing_reservations').doc(listingId);
    const blockedQuery = db.collection('listings_blocked').where('listingId', '==', listingId);
    const bookingsQuery = db.collection('bookings').where('listingId', '==', listingId);
    const [listingSnap, lockSnap, legacyLockSnap, blockedSnap, bookingsSnap] = await Promise.all([
      tx.get(listingRef),
      tx.get(lockRef),
      lockRef.path === legacyLockRef.path ? Promise.resolve(null) : tx.get(legacyLockRef),
      tx.get(blockedQuery),
      tx.get(bookingsQuery),
    ]);
    if (!listingSnap.exists || listingSnap.data().userId !== uid) {
      throw new HttpsError('permission-denied', 'You do not own this listing.');
    }

    const start = booking.startDate.toMillis();
    const end = booking.endDate.toMillis();
    const lock = lockSnap.data() || {};
    const legacyLock = legacyLockSnap?.data() || {};
    const reservations = [...rangesFrom(lock.reservations)];
    for (const legacy of rangesFrom(legacyLock.reservations)) {
      if (!reservations.some((range) => range.start.isEqual(legacy.start) && range.end.isEqual(legacy.end))) {
        reservations.push(legacy);
      }
    }
    const blockedRanges = [...rangesFrom(lock.blockedRanges)];
    for (const legacy of rangesFrom(legacyLock.blockedRanges)) {
      if (!blockedRanges.some((range) => range.id === legacy.id ||
          (range.start.isEqual(legacy.start) && range.end.isEqual(legacy.end)))) {
        blockedRanges.push(legacy);
      }
    }
    for (const existing of reservations) {
      if (overlaps(start, end, existing.start.toMillis(), existing.end.toMillis())) {
        throw new HttpsError('failed-precondition', 'Those dates were just booked by someone else.');
      }
    }
    for (const blocked of blockedRanges) {
      if (overlaps(start, end, blocked.start.toMillis(), blocked.end.toMillis())) {
        throw new HttpsError('failed-precondition', 'Those dates are blocked by the owner.');
      }
    }

    for (const doc of bookingsSnap.docs) {
      const other = doc.data();
      if (doc.id === bookingId || other.listingType !== type || other.ownerId !== uid ||
          other.status !== 'confirmed' || !validRange({ start: other.startDate, end: other.endDate })) continue;
      if (overlaps(start, end, other.startDate.toMillis(), other.endDate.toMillis())) {
        throw new HttpsError('failed-precondition', 'Those dates were just booked by someone else.');
      }
      if (!reservations.some((range) => range.start.isEqual(other.startDate) && range.end.isEqual(other.endDate))) {
        reservations.push({ start: other.startDate, end: other.endDate });
      }
    }
    for (const doc of blockedSnap.docs) {
      const block = doc.data();
      if ((block.listingType && block.listingType !== type) ||
          (block.ownerId && block.ownerId !== uid) || !validRange(block) ||
          block.kind === 'confirmed_booking') continue;
      if (overlaps(start, end, block.start.toMillis(), block.end.toMillis())) {
        throw new HttpsError('failed-precondition', 'Those dates are blocked by the owner.');
      }
    }

    const mirrorRef = listingRef.collection('bookings').doc(bookingId);
    const publicBlockRef = db.collection('listings_blocked').doc(`confirmed_${bookingId}`);
    reservations.push({ start: booking.startDate, end: booking.endDate });
    tx.set(lockRef, {
      listingId,
      listingType: type,
      reservations,
      blockedRanges,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    tx.set(publicBlockRef, {
      listingId, listingType: type, ownerId: uid, kind: 'confirmed_booking',
      start: booking.startDate, end: booking.endDate,
    });
    tx.update(bookingRef, { status: 'confirmed', updatedAt: FieldValue.serverTimestamp() });
    tx.update(mirrorRef, { status: 'confirmed', updatedAt: FieldValue.serverTimestamp() });
  });
  return { confirmed: true };
});

exports.sendNotification = onCall({ secrets: [oneSignalApiKey] }, async (request) => {
  const uid = request.auth?.uid;
  const { toUserId, title, body, data = {} } = request.data || {};
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in to send notifications.');
  if (typeof toUserId !== 'string' || !toUserId || typeof title !== 'string' ||
      !title.trim() || title.length > 120 || typeof body !== 'string' || body.length > 1000 ||
      !data || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'The notification is invalid.');
  }

  let related = uid === toUserId;
  if (!related && typeof data.bookingId === 'string') {
    const booking = (await db.collection('bookings').doc(data.bookingId).get()).data();
    related = !!booking && [booking.ownerId, booking.renterId].includes(uid) &&
        [booking.ownerId, booking.renterId].includes(toUserId);
  }
  if (!related && typeof data.paymentId === 'string') {
    const payment = (await db.collection('payments').doc(data.paymentId).get()).data();
    related = !!payment && [payment.payerId, payment.receiverId].includes(uid) &&
        [payment.payerId, payment.receiverId].includes(toUserId);
  }
  if (!related && typeof data.chatId === 'string') {
    const chat = (await db.collection('chats').doc(data.chatId).get()).data();
    const participants = chat?.participants || [];
    related = participants.includes(uid) && participants.includes(toUserId);
  }
  if (!related) throw new HttpsError('permission-denied', 'You are not allowed to notify this user.');

  const safeData = Object.fromEntries(Object.entries(data)
      .filter(([, value]) => ['string', 'number', 'boolean'].includes(typeof value)));
  await db.collection('users').doc(toUserId).collection('notifications').add({
    title: title.trim(), body: body.trim(), data: safeData,
    read: false, createdAt: FieldValue.serverTimestamp(),
  });
  const apiKey = oneSignalApiKey.value();
  if (apiKey) {
    try {
      const response = await fetch('https://api.onesignal.com/notifications', {
        method: 'POST',
        headers: { Authorization: `Key ${apiKey}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          app_id: oneSignalAppId,
          target_channel: 'push',
          include_aliases: { external_id: [toUserId] },
          headings: { en: title.trim() }, contents: { en: body.trim() }, data: safeData,
        }),
      });
      if (!response.ok) console.error('OneSignal rejected notification', response.status);
    } catch (error) {
      console.error('OneSignal request failed', error);
    }
  }
  return { queued: true };
});

exports.getUnavailableDates = onCall(async (request) => {
  if (!request.auth?.uid) throw new HttpsError('unauthenticated', 'Sign in to view availability.');
  const { listingType, listingId } = request.data || {};
  if (!listingTypes.has(listingType) || typeof listingId !== 'string' || !listingId) {
    throw new HttpsError('invalid-argument', 'The listing is invalid.');
  }
  const lockRef = db.collection('listing_reservations').doc(`${listingType}_${listingId}`);
  const legacyLockRef = db.collection('listing_reservations').doc(listingId);
  const [lockSnap, legacyLockSnap, blockedSnap, bookingsSnap] = await Promise.all([
    lockRef.get(),
    lockRef.path === legacyLockRef.path ? Promise.resolve(null) : legacyLockRef.get(),
    db.collection('listings_blocked').where('listingId', '==', listingId).get(),
    db.collection('bookings').where('listingId', '==', listingId).get(),
  ]);
  const ranges = [];
  const add = (range, id = null) => {
    if (validRange(range)) ranges.push({ id, start: range.start.toMillis(), end: range.end.toMillis() });
  };
  for (const snap of [lockSnap, legacyLockSnap].filter(Boolean)) {
    const record = snap.data() || {};
    for (const range of rangesFrom(record.reservations).concat(rangesFrom(record.blockedRanges))) add(range, range.id);
  }
  for (const doc of bookingsSnap.docs) {
    const booking = doc.data();
    if (booking.listingType === listingType && booking.status === 'confirmed') {
      add({ start: booking.startDate, end: booking.endDate }, `confirmed_${doc.id}`);
    }
  }
  for (const doc of blockedSnap.docs) {
    const block = doc.data();
    if (!block.listingType || block.listingType === listingType) add(block, doc.id);
  }
  return { ranges: [...new Map(ranges.map((range) => [`${range.start}:${range.end}`, range])).values()] };
});
