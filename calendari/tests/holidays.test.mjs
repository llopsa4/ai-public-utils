import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { CITIES, HOLIDAY_DATA, PUBLIC_NAMES, OFFICIAL_YEARS, findCity, cityById, cityYearAvailable, generalYearAvailable, localYearAvailable, localDatesFor, holidayDetails, isOfficialHoliday, isGeneralHoliday } from '../holidays.mjs';
import { HOLIDAY_DATA_2027 } from '../holiday-data-2027.mjs';
import { emptyState, newMonth, holiday, slotsForDate, ruleIssues, structuralIssues, serialize, parseBackup, emptyPactLimits } from '../core.mjs';

test('official snapshot has known Catalan municipal and general dates', () => {
  assert.ok(CITIES.length > 900);
  assert.equal(HOLIDAY_DATA.year, '2026');
  assert.equal(findCity('girona').id, '17079000');
  assert.equal(findCity('Quart').id, '17142000');
  assert.ok(isOfficialHoliday(findCity('Girona').id, '2026-10-29'));
  assert.ok(isOfficialHoliday(findCity('Barcelona').id, '2026-09-24'));
  assert.ok(!isOfficialHoliday(findCity('Barcelona').id, '2026-10-29'));
  assert.ok(isGeneralHoliday(findCity('Girona').id, '2026-10-12'));
});
test('city matching accepts accents without persisting unrecognized free text', () => {
  assert.equal(findCity('Bossost').name, 'Bossòst');
  assert.equal(findCity('PRIVATE_TEST_SENTINEL'), null);
  const s = emptyState(); s.cityId = 'PRIVATE_TEST_SENTINEL';
  assert.throws(() => serialize(s));
});
test('local holidays change scheduling rules but do not pollute manual holiday dates', () => {
  const config = { ...newMonth(), cityId: findCity('Girona').id };
  assert.ok(holiday('2026-10-29', config));
  config.assignments = [{ date: '2026-10-29', seat: 0, kind: 'day' }];
  assert.equal(slotsForDate('2026-10-29', config).length, 3);
  assert.equal(holidayDetails('2026-10-29', config).label, 'Festa local');
  assert.equal(holidayDetails('2026-10-12', config).label, 'Festa oficial');
  assert.equal(holidayDetails('2026-10-03', config).label, 'Cap de setmana');
  config.cityId = findCity('Barcelona').id;
  assert.equal(holiday('2026-10-29', config), false);
  assert.deepEqual(config.holidays, []);
});
test('Aran uses June 17 instead of December 26 as its general holiday', () => {
  const id = findCity('Vielha').id;
  assert.ok(isGeneralHoliday(id, '2026-06-17'));
  assert.ok(!isGeneralHoliday(id, '2026-12-26'));
  assert.ok(isGeneralHoliday(findCity('Girona').id, '2026-12-26'));
});
test('official local/public dates count toward a custom pact holiday cap and permit 12-hour shifts', () => {
  const s = emptyState(), id = randomUUID(), pact = { id: randomUUID(), ...emptyPactLimits(), holidayHours: 24 };
  s.pacts = [pact];
  s.participants = [{ id, code: 1, allowedKinds: ['24', 'day', 'night'], blockedWeekdays: [], blockedDates: [], linia: 'A', agreement: pact.id }];
  s.nextCode = 2; s.cityId = findCity('Girona').id;
  s.months['2026-10'] = { ...newMonth(), cityId: s.cityId };
  // Girona: 12 Oct (Monday) and 29 Oct (Thursday) are weekday holidays.
  const first = { date: '2026-10-12', kind: '24', seat: 0, participantId: id, fixed: true, override: false };
  const next = { ...first, date: '2026-10-29', kind: 'day' };
  assert.ok(ruleIssues(s, '2026-10', next, [first]).includes('Límit mensual de festius superat'));
  // For the built-in agreements the same dates are weekday dates, still with holiday shift structure.
  s.participants[0].agreement = 'tercer';
  assert.ok(!ruleIssues(s, '2026-10', next, [first]).includes('Límit mensual de festius superat'));
  s.participants[0].agreement = pact.id;
  assert.deepEqual(structuralIssues(s, '2026-10', next, []), []);
  s.participants[0].allowedKinds = ['day', 'night'];
  const shortFirst = { ...first, kind: 'night' }; // Day and night alternate for this participant.
  assert.deepEqual(ruleIssues(s, '2026-10', next, [shortFirst]), []);
  assert(ruleIssues(s, '2026-10', { ...next, date: '2026-10-31' }, [shortFirst, next]).includes('Límit mensual de festius superat'));
});
test('missing years never reuse or predict the available municipal dates', () => {
  const id = findCity('Girona').id;
  assert.deepEqual(OFFICIAL_YEARS, ['2026', '2027']);
  assert.ok(!generalYearAvailable(id, '2028'));
  assert.ok(!isOfficialHoliday(id, '2028-10-29'));
  assert.ok(!isOfficialHoliday(id, '2025-10-29'));
  assert.equal(cityById('not-a-city'), null);
});
test('2027 has the published general dates for everyone and local dates only where published', () => {
  const girona = findCity('Girona').id, barcelona = findCity('Barcelona').id;
  assert.equal(HOLIDAY_DATA_2027.general.length, 12);
  assert.ok(cityYearAvailable(girona, '2027'));
  assert.deepEqual(localDatesFor(girona, '2027'), ['2027-07-26', '2027-10-29']);
  assert.ok(isOfficialHoliday(girona, '2027-07-26') && isOfficialHoliday(girona, '2027-10-29'));
  assert.equal(holidayDetails('2027-10-29', { ...newMonth(), cityId: girona }).label, 'Festa local');
  // Barcelona: general dates yes, local dates not published, and 2026 dates never reused.
  assert.ok(generalYearAvailable(barcelona, '2027') && !localYearAvailable(barcelona, '2027'));
  assert.ok(!cityYearAvailable(barcelona, '2027'));
  assert.ok(isGeneralHoliday(barcelona, '2027-11-01') && isGeneralHoliday(barcelona, '2027-12-06'));
  assert.ok(!isGeneralHoliday(barcelona, '2027-08-15') && !isGeneralHoliday(barcelona, '2027-12-26'));
  assert.ok(!isOfficialHoliday(barcelona, '2027-09-24'));
  assert.equal(holidayDetails('2027-11-01', { ...newMonth(), cityId: barcelona }).name, 'Tots Sants');
  // Aran 2027: Easter Monday is replaced by Aran Day; Sant Esteve is not a 2027 holiday anywhere.
  const vielha = findCity('Vielha').id;
  assert.ok(!isGeneralHoliday(vielha, '2027-03-29') && isGeneralHoliday(vielha, '2027-06-17'));
  assert.ok(isGeneralHoliday(girona, '2027-03-29') && !isGeneralHoliday(girona, '2027-06-17'));
});
test('city codes round-trip through anonymous backups; no city free text survives', () => {
  const s = emptyState(); s.cityId = findCity('Girona').id;
  s.months['2026-10'] = { ...newMonth(), cityId: s.cityId };
  s.cityInput = 'PRIVATE_TEST_SENTINEL'; s.cityName = 'PRIVATE_TEST_SENTINEL';
  const text = serialize(s, '2026-10'); // the app always keeps the displayed month
  assert.ok(!text.includes('PRIVATE_TEST_SENTINEL'));
  const restored = parseBackup(text);
  assert.equal(restored.cityId, s.cityId);
  assert.equal(restored.months['2026-10'].cityId, s.cityId);
});

// Audit A6: the name map is year-specific (Easter moves), so a refreshed snapshot must update it.
test('every general holiday of every bundled year has a Catalan name', () => {
  for (const date of [...HOLIDAY_DATA.general, ...HOLIDAY_DATA_2027.general]) assert.ok(PUBLIC_NAMES[date], `missing name for ${date}`);
  assert.equal(PUBLIC_NAMES['2026-06-17'], 'Festa d’Aran');
  assert.equal(PUBLIC_NAMES['2027-06-17'], 'Festa d’Aran');
});
