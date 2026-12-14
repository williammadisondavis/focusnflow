const {test} = require('node:test');
const assert = require('node:assert/strict');
const {fitsAvailability} = require('../study_service.cjs');
const availability = Object.fromEntries(['mon','tue','wed','thu','fri','sat','sun'].map(day =>
  [day, {enabled: true, startMinute: 540, endMinute: 1020}]));
test('Availability accepts exact endpoints and rejects outside/overnight intervals', () => {
  const preferences = {timezone: 'UTC', availability};
  const start = Date.UTC(2026,11,14,9), end = Date.UTC(2026,11,14,17);
  assert.equal(fitsAvailability(preferences,start,end), true);
  assert.equal(fitsAvailability(preferences,start-60000,end), false);
  assert.equal(fitsAvailability(preferences,start,end+60000), false);
  assert.equal(fitsAvailability(preferences,start,Date.UTC(2026,11,15,10)), false);
  assert.equal(fitsAvailability({timezone:'UTC',availability:{}},start,end), false);
});
test('Saved timezone determines the day/time including the daylight-saving offset', () => {
  assert.equal(fitsAvailability({timezone:'America/New_York',availability},
    Date.UTC(2026,10,1,14),Date.UTC(2026,10,1,15)), true);
  assert.equal(fitsAvailability({timezone:'America/New_York',availability},
    Date.UTC(2026,10,1,10),Date.UTC(2026,10,1,11)), false);
});
