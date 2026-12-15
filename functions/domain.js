const { DateTime } = require('luxon');
const lookup = require('tz-lookup');
const types = ['houses', 'cars', 'garages'];
const privateKeys = ['userEmail','phone','street','streetName','address','pickupAddress','latitude','longitude'];
function splitListing(data) {
  const update = {...data}, details = {};
  for (const key of privateKeys) {
    if (key in update) details[key] = update[key];
    delete update[key];
  }
  if (Number.isFinite(details.latitude) && Number.isFinite(details.longitude)) {
    update.timeZone = lookup(details.latitude, details.longitude);
    for (const key of ['latitude','longitude']) update['approx'+key] = Math.round(details[key]*100)/100;
  }
  return {update,details};
}
function price(listing, start, end, now=DateTime.utc()) {
  const zone = listing.timeZone || 'UTC';
  const a = DateTime.fromISO(start,{zone}), b = DateTime.fromISO(end,{zone});
  const monthly = listing.rentalPeriod === 'month';
  if (!a.isValid || !b.isValid || start!==a.toISODate() || end!==b.toISODate() ||
      b<=a || a<now.setZone(zone).startOf('day') ||
      (monthly && (a.day!==1 || !a.plus({months:1}).equals(b)))) throw Error('Invalid rental dates');
  const units = monthly?1:b.diff(a,'days').days;
  const currency = listing.currency;
  if (!Intl.supportedValuesOf('currency').includes(currency)) throw Error('Invalid listing currency');
  const scale = 10 ** new Intl.NumberFormat('en',{style:'currency',currency}).resolvedOptions().maximumFractionDigits;
  const rate = Math.round(listing.price*scale);
  const amountMinor = rate*units;
  if (!Number.isSafeInteger(amountMinor) || rate<=0 || !Number.isFinite(listing.price) ||
      Math.abs(rate-listing.price*scale)>1e-6) throw Error('Invalid listing price');
  return {start:a.toMillis(),end:b.toMillis(),amountMinor,units,currency,totalPrice:amountMinor/scale,pricePerUnit:rate/scale};
}
function fee(amount) {return Math.round(amount/20);}
function overlaps(a,b,c,d){ return a<d && b>c; }
module.exports = {types,privateKeys,splitListing,price,fee,overlaps};
