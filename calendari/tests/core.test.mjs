import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { pad, emptyState, newMonth, monthDates, shiftDate, shiftMonth, slotsForDate, slotsForMonth, holiday, ruleIssues, structuralIssues, audit, totals, serialize, parseBackup, serializeBackup, parseBackupFile, NAME_MAX, poolUsed, poolRemaining, poolSuggestions, nthOfMonth, monthlyExcess, generate, exclusiveKinds, holidayDutyLimit, nearbyAssignments, allAssignments, emptyPactLimits, agreementLimits, weekday, holidayEve, fridayLike, FRIDAY_MESSAGE, quarterMonths, quarterTotals, agreementGroups, groupSpread } from '../core.mjs';
import { findCity } from '../holidays.mjs';

const month = '2026-10';
function fixture(count = 20) {
  const state = emptyState();
  state.months[month] = newMonth();
  for (let i = 0; i < count; i++) state.participants.push({ id: randomUUID(), code: state.nextCode++, allowedKinds: ['24'], blockedWeekdays: [], blockedDates: [], linia: 'A', agreement: 'tercer' });
  return state;
}
const assignment = (state, date = '2026-10-01', kind = '24', seat = 0, index = 0) => ({ date, kind, seat, participantId: state.participants[index].id, fixed: false, override: false });
function seeded(seed = 12345) { return () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; }; }
// A simulated deadline makes correctness tests independent of machine speed.
// The browser suite separately exercises the real 10-second worker deadline.
function searchOptions() { let ticks = 0; return { timeMs: 1, random: seeded(), now: () => ticks++ < 100 ? 0 : 1000 }; }

test('calendar handles leap years, year boundaries, and all month lengths', () => {
  assert.equal(monthDates('2028-02').length, 29);
  assert.equal(monthDates('2027-02').length, 28);
  assert.equal(monthDates('2026-04').length, 30);
  assert.equal(shiftDate('2026-12-31', 1), '2027-01-01');
  assert.equal(shiftMonth('2026-01', -1), '2025-12');
});
test('each date requires 48 hours with each possible holiday combination', () => {
  const config = newMonth();
  for (const pattern of ['12', '24', 'mixed']) {
    config.assignments = monthDates(month).filter(d => holiday(d, config)).flatMap(date => {
      const splitSeats = pattern === '12' ? [0, 1] : pattern === 'mixed' ? [1] : [];
      return splitSeats.map(seat => ({ date, seat, kind: 'day' }));
    });
    for (const date of monthDates(month)) {
      const slots = slotsForDate(date, config);
      assert.equal(slots.reduce((sum, s) => sum + (s.kind === '24' ? 24 : 12), 0), 48);
      assert.equal(slots.length, holiday(date, config) ? { '12': 4, '24': 2, mixed: 3 }[pattern] : 2);
    }
  }
});
test('marked weekday holiday can have split coverage', () => {
  const config = newMonth(); config.holidays = ['2026-10-01'];
  config.assignments = [0, 1].map(seat => ({ date: '2026-10-01', kind: 'day', seat }));
  assert.equal(slotsForDate('2026-10-01', config).length, 4);
  assert.equal(slotsForDate('2026-10-02', config).length, 2);
});
test('mixed holidays have one 24-hour duty plus separate day and night duties', () => {
  const config = { ...newMonth(), assignments: [{ date: '2026-10-03', kind: 'day', seat: 1 }] };
  const expected = [
    { date: '2026-10-03', kind: '24', seat: 0 },
    { date: '2026-10-03', kind: 'day', seat: 1 },
    { date: '2026-10-03', kind: 'night', seat: 1 },
  ];
  assert.deepEqual(slotsForDate('2026-10-03', config), expected);
  assert.equal(slotsForDate('2026-10-01', config).length, 2);
  config.holidays.push('2026-10-01');
  config.assignments.push({ date: '2026-10-01', kind: 'day', seat: 1 });
  assert.deepEqual(slotsForDate('2026-10-01', config).map(s => s.kind), ['24', 'day', 'night']);
});
test('legacy mixed holiday assignments remain readable but generation starts fresh', () => {
  const s = fixture(30);
  s.participants[1].allowedKinds = ['day']; s.participants[2].allowedKinds = ['night'];
  const old = [assignment(s, '2026-10-03'), assignment(s, '2026-10-03', 'day', 1, 1), assignment(s, '2026-10-03', 'night', 1, 2)].map(a => ({ ...a, fixed: true }));
  s.months[month].assignments = old;
  assert.deepEqual(parseBackup(serialize(s)), s);
  const snapshots = [];
  const result = generate(s, month, { ...searchOptions(), onProgress: p => snapshots.push(p.assignments.length) });
  assert.equal(snapshots[0], 0);
  assert(result.assignments.every(a => !old.includes(a) && !a.fixed && !a.override));
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});

test('individual shift permissions and blocked weekdays/dates are enforced', () => {
  const s = fixture(1), p = s.participants[0];
  p.allowedKinds = ['night']; p.blockedWeekdays = [4]; p.blockedDates = ['2026-10-01'];
  assert.deepEqual(ruleIssues(s, month, assignment(s), []), ['Dia de la setmana bloquejat', 'Data bloquejada']);
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-03'), []), ['Tipus de torn no permès']);
  assert.equal(ruleIssues(s, month, assignment(s, '2026-10-03', 'night'), []).length, 0);
});
test('12-hour permissions apply only to holidays: 12-hour people take 24-hour weekday duties', () => {
  const s = fixture(2), [short, full] = s.participants;
  short.allowedKinds = ['day', 'night'];
  const on = (p, date, kind) => ({ ...assignment(s, date, kind), participantId: p.id });
  assert.deepEqual(ruleIssues(s, month, on(short, '2026-10-05', '24'), []), [], 'Weekday 24 h');
  assert.ok(ruleIssues(s, month, on(short, '2026-10-10', '24'), []).includes('Tipus de torn no permès'), 'Holiday 24 h');
  assert.deepEqual(ruleIssues(s, month, on(short, '2026-10-10', 'day'), []), [], 'Holiday 12 h');
  s.months[month].holidays = ['2026-10-14'];
  assert.ok(ruleIssues(s, month, on(short, '2026-10-14', '24'), []).includes('Tipus de torn no permès'), 'Added weekday holiday');
  assert.ok(ruleIssues(s, month, on(full, '2026-10-10', 'day'), []).includes('Tipus de torn no permès'), '24-hour people never take 12 h');
  // Weekday duties still count against the agreement's weekday limit.
  const weekdays = ['2026-10-01', '2026-10-05', '2026-10-08'].map(d => on(short, d, '24'));
  assert.ok(ruleIssues(s, month, on(short, '2026-10-12', '24'), weekdays).includes('Límit mensual de dies laborables superat'));
  // The generator gives a 12-hour-only team weekday 24-hour duties and only 12-hour holiday duties.
  const team = fixture(20); team.participants.forEach(p => { p.allowedKinds = ['day', 'night']; });
  const result = generate(team, month, searchOptions());
  const config = team.months[month];
  assert.ok(result.assignments.some(a => !holiday(a.date, config)), 'Weekdays are staffed');
  assert.ok(result.assignments.every(a => holiday(a.date, config) ? a.kind !== '24' : a.kind === '24'));
  team.months[month].assignments = result.assignments;
  assert.deepEqual(audit(team, month), []);
});
test('date blocking does not recur the next month', () => {
  const s = fixture(1); s.participants[0].blockedDates = ['2026-10-01']; s.months['2026-11'] = newMonth();
  assert.equal(ruleIssues(s, '2026-11', assignment(s, '2026-11-01'), []).length, 0);
});
test('two free days are required on each side, including month and year boundaries', () => {
  const s = fixture(1), gap = 'Cal deixar almenys dos dies lliures entre guàrdies';
  for (const other of ['2026-09-29', '2026-09-30', '2026-10-02', '2026-10-03']) assert.ok(ruleIssues(s, month, assignment(s), [assignment(s, other)]).includes(gap), other);
  for (const other of ['2026-09-28', '2026-10-04']) assert.ok(!ruleIssues(s, month, assignment(s), [assignment(s, other)]).includes(gap), other);
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-31'), [assignment(s, '2026-11-02')]).includes(gap));
  assert.ok(ruleIssues(s, '2027-01', assignment(s, '2027-01-02'), [assignment(s, '2026-12-31')]).includes(gap));
  assert.ok(!ruleIssues(s, month, assignment(s), [{ ...assignment(s, '2026-10-02'), participantId: randomUUID() }]).includes(gap), 'Only the same person counts');
});
test('holiday and non-holiday monthly caps are independent and reset each month', () => {
  const s = fixture(1);
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-10'), [assignment(s, '2026-10-03')]).includes('Límit mensual de festius superat'));
  const ordinary = ['2026-10-01', '2026-10-05', '2026-10-07'].map(d => assignment(s, d));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-09'), ordinary).includes('Límit mensual de dies laborables superat'));
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-10'), ordinary).includes('Límit mensual de festius superat'));
  assert.ok(!ruleIssues(s, '2026-11', assignment(s, '2026-11-07'), [assignment(s, '2026-10-03')]).includes('Límit mensual de festius superat'));
});
test('cannot double a seat or work day and night on the same date', () => {
  const s = fixture(2);
  const day = assignment(s, '2026-10-03', 'day');
  assert.ok(structuralIssues(s, month, assignment(s, '2026-10-03', 'night'), [day]).includes('Una persona no pot fer dos torns el mateix dia'));
  assert.ok(structuralIssues(s, month, assignment(s, '2026-10-03', 'day', 0, 1), [day]).includes('Plaça ja ocupada'));
  assert.ok(structuralIssues(s, month, assignment(s, '2026-10-03', '24', 0, 1), [day]).includes('Plaça ja ocupada'));
  assert.ok(structuralIssues(s, month, assignment(s, '2026-10-01', 'day'), []).includes('Els dies laborables requereixen guàrdies de 24 hores'));
});

test('short-shift holiday allowance is two duties on separate dates, bounded by 24 hours', () => {
  const s = fixture(1), p = s.participants[0]; p.allowedKinds = ['day', 'night'];
  const first = assignment(s, '2026-10-03', 'day'), second = assignment(s, '2026-10-10', 'night'), third = assignment(s, '2026-10-17', 'day');
  assert.equal(holidayDutyLimit(p), 2);
  assert.deepEqual(ruleIssues(s, month, second, [first]), []);
  assert(ruleIssues(s, month, third, [first, second]).includes('Límit mensual de festius superat'));
  assert(structuralIssues(s, month, { ...first, kind: 'night' }, [first]).includes('Una persona no pot fer dos torns el mateix dia'));
  assert(ruleIssues(s, month, { ...second, date: '2026-10-04' }, [first]).includes('Cal deixar almenys dos dies lliures entre guàrdies'));
  assert(!ruleIssues(s, '2026-11', { ...third, date: '2026-11-07' }, [first, second]).includes('Límit mensual de festius superat'));
  // A retained old 24-hour duty already consumes the full holiday allowance.
  assert(ruleIssues(s, month, second, [{ ...first, kind: '24' }]).includes('Límit mensual de festius superat'));
  s.months[month].assignments = [first, second];
  assert.equal(totals(s, month)[p.id].holidayHours, 24);
  assert.equal(totals(s, month)[p.id].holidays, 2);
  assert.deepEqual(parseBackup(serialize(s)), s);
});

test('mixed permissions migrate to 24 hours while saved assignments remain intact', () => {
  const s = fixture(1); s.participants[0].allowedKinds = ['24', 'day', 'night'];
  s.months[month].assignments = [{ ...assignment(s, '2026-10-03', 'day'), fixed: true }];
  const migrated = parseBackup(JSON.stringify(s));
  assert.deepEqual(migrated.participants[0].allowedKinds, ['24']);
  assert.deepEqual(migrated.months[month].assignments, s.months[month].assignments);
  assert(audit(migrated, month).some(i => i.message === 'Tipus de torn no permès'));
  assert.deepEqual(exclusiveKinds(['night', 'day', 'day']), ['day', 'night']);
  assert.deepEqual(exclusiveKinds([]), []);
  assert.equal(holidayDutyLimit(migrated.participants[0]), 1);
  assert(ruleIssues(s, month, assignment(s, '2026-10-10', 'day'), []).includes('Tipus de torn no permès'));
});

test('generation can assign two short holiday duties to each participant without exceptions', () => {
  const s = fixture(4), dates = ['2026-10-03', '2026-10-10'];
  for (const p of s.participants) {
    p.allowedKinds = ['day', 'night'];
    p.blockedDates = monthDates(month).filter(d => !dates.includes(d));
  }
  const result = generate(s, month, searchOptions());
  s.months[month].assignments = result.assignments;
  assert.equal(result.assignments.length, 8);
  assert(result.assignments.every(a => a.kind !== '24' && !a.override));
  assert.deepEqual(audit(s, month), []);
  for (const t of Object.values(totals(s, month))) { assert.equal(t.holidays, 2); assert.equal(t.holidayHours, 24); }
});
test('audit exposes manual exceptions and stale shift structures', () => {
  const s = fixture(1), a = assignment(s); a.fixed = true; a.override = true;
  s.participants[0].blockedDates = [a.date]; s.months[month].assignments = [a];
  assert.equal(audit(s, month)[0].message, 'Data bloquejada');
  a.kind = 'day';
  assert.ok(audit(s, month).some(i => i.message === 'Els dies laborables requereixen guàrdies de 24 hores'));
});
test('unset linia or agreement is a rule warning', () => {
  const s = fixture(1), message = 'Falta triar la línia o l’acord del participant';
  assert.ok(!ruleIssues(s, month, assignment(s), []).includes(message));
  delete s.participants[0].linia;
  assert.ok(ruleIssues(s, month, assignment(s), []).includes(message));
  s.participants[0].linia = 'A'; s.participants[0].agreement = null;
  assert.ok(ruleIssues(s, month, assignment(s), []).includes(message));
});
test('acord 50 allows two non-holiday dates and weekend holidays only on Sundays', () => {
  const s = fixture(1), p = s.participants[0]; p.agreement = 'acord50';
  const ordinary = ['2026-10-01', '2026-10-05'].map(d => assignment(s, d));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-08'), ordinary).includes('Límit mensual de dies laborables superat'));
  const sundayOnly = 'L’acord 50 només permet festius en diumenge';
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-17'), []).includes(sundayOnly), 'Saturday');
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-18'), []).includes(sundayOnly), 'Sunday');
  // A weekday holiday is a weekday date for Acord 50: allowed, and counted toward its 2 dates.
  s.months[month].holidays = ['2026-10-14'];
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-14'), []), [], 'Added weekday holiday');
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-14'), ordinary).includes('Límit mensual de dies laborables superat'), 'Weekday holiday is a 3rd weekday date');
  s.months[month].holidays = ['2026-10-18'];
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-18'), []).includes(sundayOnly), 'A Sunday that is also a holiday');
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-25'), [assignment(s, '2026-10-18')]).includes('Límit mensual de festius superat'));
});
test('pacte intern may exceed the monthly holiday hours from a 48-hour yearly pool, never in generation', () => {
  const s = fixture(1), p = s.participants[0]; p.agreement = 'pacte';
  const extra = assignment(s, '2026-10-10');
  assert.deepEqual(ruleIssues(s, month, extra, [assignment(s, '2026-10-03')]), [], 'Pool covers 24 extra hours');
  assert.ok(ruleIssues(s, month, extra, [assignment(s, '2026-10-03')], { usePool: false }).includes('Límit mensual de festius superat'), 'Generator keeps the monthly limit');
  s.months['2026-03'] = { ...newMonth(), assignments: [assignment(s, '2026-03-07'), assignment(s, '2026-03-14')] };
  assert.equal(poolUsed(s, p.id, '2026'), 24);
  assert.equal(poolRemaining(s, p.id, '2026'), 24);
  assert.deepEqual(ruleIssues(s, month, extra, [assignment(s, '2026-10-03')]), [], 'Still 24 hours left');
  s.months['2026-05'] = { ...newMonth(), assignments: [assignment(s, '2026-05-02'), assignment(s, '2026-05-09')] };
  assert.equal(poolRemaining(s, p.id, '2026'), 0);
  assert.ok(ruleIssues(s, month, extra, [assignment(s, '2026-10-03')]).includes('Hores extra anuals del pacte intern esgotades'));
  assert.deepEqual(ruleIssues(s, '2027-01', assignment(s, '2027-01-09'), [assignment(s, '2027-01-02')]), [], 'The pool resets each calendar year');
  p.agreement = 'tercer';
  assert.ok(ruleIssues(s, month, extra, [assignment(s, '2026-10-03')]).includes('Límit mensual de festius superat'));
});
test('built-in agreements count a weekday holiday as a weekday date; custom pacts as a holiday', () => {
  const s = fixture(1), p = s.participants[0];
  s.months[month].holidays = ['2026-10-14'];
  const weekdayHoliday = assignment(s, '2026-10-14');
  const threeWeekdays = ['2026-10-01', '2026-10-05', '2026-10-08'].map(d => assignment(s, d));
  for (const agreement of ['tercer', 'pacte']) {
    p.agreement = agreement;
    assert.ok(ruleIssues(s, month, weekdayHoliday, threeWeekdays).includes('Límit mensual de dies laborables superat'), `${agreement}: 4th weekday date`);
    assert.deepEqual(ruleIssues(s, month, weekdayHoliday, [assignment(s, '2026-10-18')]), [], `${agreement}: no holiday hours used`);
  }
  // A 12-hour duty on a weekday holiday uses one whole weekday date.
  p.agreement = 'tercer'; p.allowedKinds = ['day'];
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-14', 'day'), threeWeekdays).includes('Límit mensual de dies laborables superat'));
  p.allowedKinds = ['24'];
  s.months[month].assignments = [weekdayHoliday, assignment(s, '2026-10-18')];
  assert.deepEqual(totals(s, month)[p.id], { hours: 48, holidayHours: 24, holidays: 1, ordinary: 1, weekends: 1 });
  // Pacte intern's yearly pool counts weekend hours only.
  p.agreement = 'pacte';
  s.months[month].assignments = [assignment(s, '2026-10-03'), weekdayHoliday];
  assert.equal(poolUsed(s, p.id, '2026'), 0);
  // Custom pacts keep counting every holiday.
  p.agreement = customPact(s, { holidayHours: 24 }).id;
  assert.ok(ruleIssues(s, month, weekdayHoliday, [assignment(s, '2026-10-18')]).includes('Límit mensual de festius superat'));
  s.months[month].assignments = [weekdayHoliday];
  assert.equal(totals(s, month)[p.id].holidays, 1);
});
test('people allowed both day and night alternate them within a month', () => {
  const s = fixture(2), [p, q] = s.participants;
  p.allowedKinds = ['day', 'night']; q.allowedKinds = ['day'];
  const balance = 'Cal alternar les guàrdies de 12 hores entre dia i nit';
  const day = (person, date) => ({ date, kind: 'day', seat: 0, participantId: person.id, fixed: false, override: false });
  const night = (person, date) => ({ ...day(person, date), kind: 'night' });
  assert.ok(ruleIssues(s, month, day(p, '2026-10-10'), [day(p, '2026-10-03')]).includes(balance), 'Two days');
  assert.ok(!ruleIssues(s, month, night(p, '2026-10-10'), [day(p, '2026-10-03')]).includes(balance), 'Day and night');
  assert.ok(!ruleIssues(s, month, day(p, '2026-10-17'), [day(p, '2026-10-03'), night(p, '2026-10-10')]).includes(balance), '2 + 1');
  assert.ok(!ruleIssues(s, month, day(q, '2026-10-10'), [day(q, '2026-10-03')]).includes(balance), 'Day-only person is exempt');
  assert.ok(!ruleIssues(s, '2026-11', day(p, '2026-11-01'), [day(p, '2026-10-31')]).includes(balance), 'Counted per month');
  s.months[month].assignments = [day(p, '2026-10-03'), day(p, '2026-10-10')];
  assert.equal(audit(s, month).filter(i => i.message === balance).length, 2, 'Both surplus duties are flagged');
});
test('generation keeps day and night duties balanced', () => {
  const s = fixture(20);
  s.participants.slice(0, 10).forEach(p => { p.allowedKinds = ['day', 'night']; });
  const result = generate(s, month, searchOptions());
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
  for (const p of s.participants.slice(0, 10)) {
    const count = kind => result.assignments.filter(a => a.participantId === p.id && a.kind === kind).length;
    assert.ok(Math.abs(count('day') - count('night')) <= 1);
  }
  assert.ok(result.assignments.some(a => a.kind !== '24'), 'Some 12-hour duties were generated');
});
test('two linia B people never overlap; day and night halves do not overlap', () => {
  const s = fixture(3); s.participants[0].linia = 'B'; s.participants[1].linia = 'B';
  const pairing = 'Dues persones de la línia B no poden coincidir';
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-01', '24', 1, 1), [assignment(s, '2026-10-01')]).includes(pairing));
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-01', '24', 1, 2), [assignment(s, '2026-10-01')]).includes(pairing), 'B with A');
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-01', '24', 1, 0), [assignment(s, '2026-10-01', '24', 0, 2)]).includes(pairing), 'A with B');
  s.participants.forEach(p => { p.allowedKinds = ['day', 'night']; });
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-03', 'night', 1, 1), [assignment(s, '2026-10-03', 'day')]).includes(pairing), 'Day and night halves');
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-03', 'day', 1, 1), [assignment(s, '2026-10-03', 'day')]).includes(pairing));
  s.months[month].assignments = [assignment(s, '2026-10-03', 'day'), assignment(s, '2026-10-03', 'day', 1, 1)];
  assert.ok(audit(s, month).some(i => i.message === pairing), 'Existing pairings are flagged, not deleted');
});
test('workload accounts for 12/24-hour duties and holiday categories', () => {
  const s = fixture(1); s.months[month].assignments = [assignment(s), assignment(s, '2026-10-03', 'day')];
  assert.deepEqual(totals(s, month)[s.participants[0].id], { hours: 36, holidayHours: 12, holidays: 1, ordinary: 1, weekends: 1 });
});
test('privacy allowlist removes names and arbitrary nested metadata', () => {
  const s = fixture(1);
  s.names = { [s.participants[0].id]: 'PRIVATE_TEST_SENTINEL' };
  s.participants[0].name = 'PRIVATE_TEST_SENTINEL';
  s.participants[0].notes = { secret: 'PRIVATE_TEST_SENTINEL' };
  s.months[month].assignments = [{ ...assignment(s), name: 'PRIVATE_TEST_SENTINEL' }];
  s.months[month].names = ['PRIVATE_TEST_SENTINEL'];
  const text = serialize(s);
  assert.ok(!text.includes('PRIVATE_TEST_SENTINEL'));
  assert.ok(!text.includes('name'));
  assert.deepEqual(Object.keys(parseBackup(text).participants[0]), ['id', 'code', 'allowedKinds', 'blockedWeekdays', 'blockedDates', 'linia', 'agreement']);
});
test('storage format excludes names while the backup file round-trips them', () => {
  const s = fixture(2);
  const names = new Map([[s.participants[0].id, '  QA_NAME_SENTINEL  '], [s.participants[1].id, 'x'.repeat(200)], [randomUUID(), 'ORPHAN_SENTINEL']]);
  assert.ok(!serialize(s).includes('QA_NAME_SENTINEL'), 'Browser storage stays anonymous');
  const text = serializeBackup(s, names, month);
  assert.ok(text.includes('QA_NAME_SENTINEL'));
  assert.ok(!text.includes('ORPHAN_SENTINEL'), 'Names of unknown participants are dropped');
  const restored = parseBackupFile(text);
  assert.deepEqual(restored.state, s);
  assert.equal(restored.names.get(s.participants[0].id), 'QA_NAME_SENTINEL');
  assert.equal(restored.names.get(s.participants[1].id).length, NAME_MAX);
  assert.ok(!serialize(restored.state).includes('QA_NAME_SENTINEL'), 'Imported names never reach the storage format');
  assert.ok(!JSON.stringify(parseBackup(text)).includes('QA_NAME_SENTINEL'), 'The storage parser discards names');
  assert.equal(parseBackupFile(serialize(s)).names.size, 0, 'Older anonymous backups still import');
  for (const bad of [{ names: [] }, { names: { [randomUUID()]: 'X' } }, { names: { [s.participants[0].id]: 7 } }])
    assert.throws(() => parseBackupFile(JSON.stringify({ ...JSON.parse(serialize(s)), ...bad })));
});
test('linia and agreement are validated, kept when set, and absent when unset', () => {
  const s = fixture(2); s.participants[0].linia = 'B'; s.participants[0].agreement = 'acord50'; s.participants[1].linia = null; delete s.participants[1].agreement;
  const restored = parseBackup(serialize(s));
  assert.equal(restored.participants[0].linia, 'B');
  assert.equal(restored.participants[0].agreement, 'acord50');
  assert.deepEqual(Object.keys(restored.participants[1]), ['id', 'code', 'allowedKinds', 'blockedWeekdays', 'blockedDates']);
  for (const mutate of [p => { p.linia = 'C'; }, p => { p.agreement = 'other'; }])
    { const t = fixture(1); mutate(t.participants[0]); assert.throws(() => parseBackup(JSON.stringify(t))); }
});
test('custom pacts: limits stored anonymously, names only in backups, invalid data rejected', () => {
  const s = fixture(2), pact = { id: randomUUID(), ...emptyPactLimits(), perWeekday: [null, null, null, null, null, 1, 1], ordinary: 4 };
  s.pacts = [pact]; s.participants[0].agreement = pact.id;
  const stored = serialize(s, month);
  assert.deepEqual(parseBackup(stored), s, 'Pacts round-trip through storage');
  assert.deepEqual(agreementLimits(s, s.participants[0]), pact);
  assert.equal(agreementLimits(s, { agreement: 'acord50' }).sundaysOnly, true);
  assert.equal(agreementLimits(s, {}), null);
  const text = serializeBackup(s, new Map(), month, [], new Map([[pact.id, '  PACT_NAME_SENTINEL '], [randomUUID(), 'ORPHAN_PACT']]));
  assert.ok(!stored.includes('PACT_NAME_SENTINEL'));
  assert.ok(text.includes('PACT_NAME_SENTINEL') && !text.includes('ORPHAN_PACT'));
  const restored = parseBackupFile(text);
  assert.equal(restored.pactNames.get(pact.id), 'PACT_NAME_SENTINEL');
  assert.ok(!serialize(restored.state).includes('PACT_NAME_SENTINEL'));
  assert.equal(parseBackupFile(serialize(fixture(1))).pactNames.size, 0, 'Backups without pacts still import');
  // An agreement pointing at a pact that no longer exists is left unset.
  const orphan = fixture(1); orphan.participants[0].agreement = randomUUID();
  assert.equal(parseBackup(JSON.stringify(orphan)).participants[0].agreement, undefined);
  for (const bad of [{ ordinary: -1 }, { ordinary: 1.5 }, { holidayHours: 800 }, { perWeekday: [1] }, { perWeekday: [null, 6, null, null, null, null, null] }, { sundaysOnly: 'yes' }, { yearlyHours: null }, { fridayRule: undefined }, { id: 'x' }]) {
    const t = fixture(1); t.pacts = [{ ...pact, ...bad }];
    assert.throws(() => parseBackup(JSON.stringify(t)), JSON.stringify(bad));
  }
  const dup = fixture(1); dup.pacts = [pact, pact];
  assert.throws(() => parseBackup(JSON.stringify(dup)));
  assert.throws(() => parseBackupFile(JSON.stringify({ ...JSON.parse(stored), pactNames: { [randomUUID()]: 'X' } })));
});
test('backup round trip preserves anonymous restrictions and fixed exceptions', () => {
  const s = fixture(2); s.participants[0].blockedDates = ['2026-10-07'];
  s.months[month].assignments = [{ ...assignment(s), fixed: true, override: true }];
  assert.deepEqual(parseBackup(serialize(s)), s);
});
test('malformed, unsupported, duplicate, dangling, or identifiable IDs are rejected', () => {
  for (const input of ['{}', '{', '{"version":2}']) assert.throws(() => parseBackup(input));
  for (const mutate of [s => { s.participants[0].id = 'Person Name'; }, s => { s.participants[0].blockedDates = ['2026-02-30']; }, s => { s.months[month].assignments = [assignment(s), assignment(s)]; }, s => { s.months[month].assignments = [{ ...assignment(s), participantId: randomUUID() }]; }, s => { s.participants.push(s.participants[0]); }]) {
    const s = fixture(1); mutate(s); assert.throws(() => parseBackup(JSON.stringify(s)));
  }
});
test('generation replaces existing monthly duties without changing settings or other months', () => {
  const s = fixture(20), old = { ...assignment(s), fixed: true, override: true };
  s.participants[0].blockedDates = [old.date]; s.months[month].assignments = [old];
  s.months['2026-09'] = { ...newMonth(), assignments: [assignment(s, '2026-09-28')] };
  s.months[month].holidays = ['2026-10-07'];
  const before = serialize(s);
  const result = generate(s, month, searchOptions());
  assert.equal(serialize(s), before, 'Generation is a proposal; settings and other months are untouched');
  assert(!result.assignments.some(a => a.participantId === old.participantId && a.date === old.date));
  assert(result.assignments.every(a => !a.fixed && !a.override));
  assert(result.assignments.length > 20);
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});

test('generator honors adjacent saved month and type-only participants', () => {
  const s = fixture(2); s.months['2026-09'] = { ...newMonth(), assignments: [assignment(s, '2026-09-30')] };
  s.participants[1].allowedKinds = ['night'];
  const result = generate(s, month, searchOptions());
  assert.ok(!result.assignments.some(a => a.date === '2026-10-01' && a.participantId === s.participants[0].id));
  assert.ok(result.assignments.filter(a => a.participantId === s.participants[1].id).every(a => a.kind === (holiday(a.date, s.months[month]) ? 'night' : '24')));
});
test('generation discards confirmed manual exceptions instead of preserving them', () => {
  const s = fixture(8), a = { ...assignment(s), fixed: true, override: true };
  s.participants[0].blockedDates = [a.date]; s.months[month].assignments = [a];
  const result = generate(s, month, searchOptions());
  assert(!result.assignments.includes(a));
  assert(result.assignments.every(a => !a.fixed && !a.override));
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});
test('generation replaces stale short duties on a non-holiday without blocking', () => {
  const s = fixture(2);
  s.months[month].assignments = [{ ...assignment(s, '2026-10-01', 'day'), fixed: true }];
  const result = generate(s, month, searchOptions());
  assert(!result.assignments.some(a => a.kind !== '24'));
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});


test('Friday allowance covers the same and adjacent calendar months in both directions', () => {
  const s = fixture(2), message = 'Només una guàrdia en divendres o vigília de festiu entre setmana per persona cada dos mesos consecutius';
  const october = assignment(s, '2026-10-16');
  for (const date of ['2026-09-04', '2026-10-02', '2026-11-27']) {
    assert(ruleIssues(s, month, october, [assignment(s, date)]).includes(message), date);
  }
  for (const date of ['2026-08-28', '2026-12-04']) {
    assert(!ruleIssues(s, month, october, [assignment(s, date)]).includes(message), date);
  }
  assert(!ruleIssues(s, month, october, [assignment(s, '2026-09-04', '24', 0, 1)]).includes(message));
  assert(!ruleIssues(s, month, assignment(s, '2026-10-15'), [assignment(s, '2026-09-04')]).includes(message));
  assert(ruleIssues(s, '2027-01', assignment(s, '2027-01-15'), [assignment(s, '2026-12-04')]).includes(message));
  assert(ruleIssues(s, '2026-12', assignment(s, '2026-12-04'), [assignment(s, '2027-01-15')]).includes(message));
  s.months[month].holidays = ['2026-10-16']; s.participants[0].allowedKinds = ['day', 'night'];
  for (const kind of ['day', 'night']) assert(ruleIssues(s, month, assignment(s, '2026-10-16', kind), [assignment(s, '2026-09-04')]).includes(message));
  s.months[month].assignments = [assignment(s, '2026-10-02'), october];
  assert.equal(audit(s, month).filter(i => i.message === message).length, 2, 'Existing Friday conflicts remain visible');
});

test('generation respects Friday limits within the month and both saved neighbours', () => {
  const s = fixture(24);
  s.months['2026-09'] = { ...newMonth(), assignments: [assignment(s, '2026-09-04')] };
  s.months['2026-11'] = { ...newMonth(), assignments: [assignment(s, '2026-11-27', '24', 0, 1)] };
  const result = generate(s, month, searchOptions());
  const fridays = result.assignments.filter(a => new Date(a.date + 'T12:00:00Z').getUTCDay() === 5);
  assert(fridays.length > 0);
  assert(!fridays.some(a => [s.participants[0].id, s.participants[1].id].includes(a.participantId)));
  assert.equal(new Set(fridays.map(a => a.participantId)).size, fridays.length);
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});

test('holiday eves count as Fridays for the Friday rule', () => {
  const s = fixture(2), message = FRIDAY_MESSAGE, barcelona = findCity('Barcelona').id;
  // Tuesday 2026-10-13 before a manual Wednesday holiday blocks against a Friday in an adjacent month.
  s.months[month].holidays = ['2026-10-14'];
  assert.ok(holidayEve(s, '2026-10-13', s.months[month]));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-13'), [assignment(s, '2026-09-04')]).includes(message));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-02'), [assignment(s, '2026-10-13')]).includes(message), 'An existing eve reserves the allowance');
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-12'), [assignment(s, '2026-09-04')]).includes(message), 'Monday before Tuesday is not an eve');
  // A holiday Thursday before a holiday Friday counts too.
  s.months[month].holidays = ['2026-10-15', '2026-10-16'];
  assert.ok(holidayEve(s, '2026-10-15', s.months[month]));
  // Saturdays and Sundays are never eves, even before a Monday holiday.
  s.months[month].holidays = ['2026-10-19'];
  assert.ok(!fridayLike(s, '2026-10-18', s.months[month]));
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-18'), [assignment(s, '2026-09-04')]).includes(message));
  // Thursday 2026-12-24 before Christmas (official) when a city is selected.
  s.cityId = barcelona; s.months['2026-12'] = { ...newMonth(), cityId: barcelona };
  assert.ok(ruleIssues(s, '2026-12', assignment(s, '2026-12-24'), [assignment(s, '2026-11-06')]).includes(message));
  // Thursday 2026-04-30 before 1 May, with May unsaved: official dates still apply.
  s.months['2026-04'] = { ...newMonth(), cityId: barcelona };
  assert.equal(s.months['2026-05'], undefined);
  assert.ok(holidayEve(s, '2026-04-30', s.months['2026-04']));
  assert.ok(ruleIssues(s, '2026-04', assignment(s, '2026-04-30'), [assignment(s, '2026-03-06')]).includes(message));
});
test('a holiday eve counts only as Friday toward pact per-weekday caps', () => {
  const s = fixture(1), p = s.participants[0];
  p.agreement = customPact(s, { perWeekday: [null, null, 1, null, null, 1, null] }).id; // 1 Tuesday, 1 Friday
  s.months[month].holidays = ['2026-10-14'];
  // Tuesday eve 2026-10-13 uses the Friday cap, not the Tuesday one.
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-13'), [assignment(s, '2026-10-02')]), ['Límit mensual de divendres superat']);
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-13'), [assignment(s, '2026-10-06')]), [], 'Tuesday cap untouched');
  assert.ok(monthlyExcess(s, p, month, [assignment(s, '2026-10-02'), assignment(s, '2026-10-13')]).weekdaysUncovered.has(5));
});
test('generation never gives one person a Friday and a holiday eve within two months', () => {
  const s = fixture(20);
  s.months[month].holidays = ['2026-10-14', '2026-10-28'];
  const result = generate(s, month, searchOptions());
  const config = s.months[month];
  const fridays = result.assignments.filter(a => fridayLike(s, a.date, config));
  assert.ok(fridays.some(a => weekday(a.date) !== 5), 'Eves are filled');
  assert.equal(new Set(fridays.map(a => a.participantId)).size, fridays.length);
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});

test('quarters run Jan–Mar, Apr–Jun, Jul–Sep and Oct–Dec of one year', () => {
  assert.deepEqual(quarterMonths('2026-01'), ['2026-01', '2026-02', '2026-03']);
  assert.deepEqual(quarterMonths('2026-06'), ['2026-04', '2026-05', '2026-06']);
  assert.deepEqual(quarterMonths('2026-12'), ['2026-10', '2026-11', '2026-12']);
});
test('quarter totals count every saved month of the quarter, earlier and later', () => {
  const s = fixture(2);
  s.months['2026-11'] = { ...newMonth(), assignments: [assignment(s, '2026-11-06'), assignment(s, '2026-11-14')] }; // Friday, Saturday
  s.months['2026-09'] = { ...newMonth(), assignments: [assignment(s, '2026-09-02')] }; // previous quarter
  s.months[month].assignments = [assignment(s, '2026-10-01')];
  const q = quarterTotals(s, month);
  assert.deepEqual(q[s.participants[0].id], { hours: 72, holidays: 1, weekends: 1, fridays: 1 });
  assert.equal(quarterTotals(s, month, [])[s.participants[0].id].hours, 48, 'Replacing the month keeps the others');
  assert.equal(quarterTotals(s, '2026-12')[s.participants[0].id].hours, 72, 'Same quarter from December');
});
test('balance spread is measured only within each agreement group', () => {
  const s = fixture(4); s.participants[2].agreement = s.participants[3].agreement = 'acord50';
  const groups = agreementGroups(s), [a, b, c, d] = s.participants.map(p => p.id);
  assert.equal(groups.size, 2);
  assert.equal(groupSpread(groups, { [a]: { hours: 96 }, [b]: { hours: 96 }, [c]: { hours: 24 }, [d]: { hours: 24 } }, 'hours'), 0, 'Different groups may differ');
  assert.ok(groupSpread(groups, { [a]: { hours: 96 }, [b]: { hours: 72 }, [c]: { hours: 24 }, [d]: { hours: 24 } }, 'hours') > 0);
});
test('generation makes up earlier quarter imbalance within the same agreement only', () => {
  const s = fixture(30);
  // Participants 0–9 already worked 72 h in November (same quarter); September (previous quarter) is ignored.
  const duties = m => Array.from({ length: 10 }, (_, i) => [2, 9, 16].map(d => assignment(s, `${m}-${pad(d + (i % 5))}`, '24', Math.floor(i / 5), i))).flat();
  s.months['2026-11'] = { ...newMonth(), assignments: duties('2026-11') };
  const busy = new Set(s.participants.slice(0, 10).map(p => p.id));
  const result = generate(s, month, searchOptions());
  assert.ok(result.complete);
  const t = totals(s, month, result.assignments);
  const mean = ids => ids.reduce((sum, id) => sum + t[id].hours, 0) / ids.length;
  const ids = s.participants.map(p => p.id);
  assert.ok(mean(ids.filter(id => busy.has(id))) < mean(ids.filter(id => !busy.has(id))), 'People busy elsewhere in the quarter get fewer October hours');
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
});

// Audit A1: rule checks once scanned every saved month, so a year of history left
// a 20-person month mostly empty within the real search budget.
test('rule checks only read the previous, current, and next saved months', () => {
  const s = fixture(2);
  for (const m of ['2026-08', '2026-09', '2026-11', '2026-12']) s.months[m] = { ...newMonth(), assignments: [assignment(s, `${m}-02`)] };
  assert.deepEqual(nearbyAssignments(s, month).map(a => a.date.slice(0, 7)).sort(), ['2026-09', '2026-11']);
  assert.equal(allAssignments(s).length, 4);
});
// Deterministic: distant months must never be read, whatever the machine speed.
test('20 participants with two years of saved history: generation and audit never read distant months', () => {
  const s = fixture(20);
  const distantReads = [];
  for (let k = 1; k <= 24; k++) {
    const m = shiftMonth(month, -k);
    const config = { ...newMonth(), assignments: monthDates(m).flatMap((date, d) => [0, 1].map(seat => assignment(s, date, '24', seat, (d * 2 + seat + k) % 20))) };
    s.months[m] = k === 1 ? config : new Proxy(config, { get(target, key) { if (key === 'assignments') distantReads.push(m); return target[key]; } });
  }
  const result = generate(s, month, searchOptions());
  assert.equal(result.complete, true, `covered ${result.coveredHours}/${result.requiredHours} hours`);
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
  assert.deepEqual(distantReads, []);
});

// Audit A3: visited-but-empty months must not accumulate in storage or backups.
test('serialization drops empty months except the displayed one', () => {
  const s = fixture(1);
  s.months['2026-01'] = newMonth();
  s.months['2026-02'] = { ...newMonth(), holidays: ['2026-02-10'] };
  s.months['2026-03'] = { ...newMonth(), assignments: [assignment(s, '2026-03-02')] };
  const saved = JSON.parse(serialize(s, month));
  assert.deepEqual(Object.keys(saved.months).sort(), ['2026-02', '2026-03', month]);
  assert.deepEqual(Object.keys(JSON.parse(serialize(s)).months).sort(), ['2026-02', '2026-03']);
  assert.deepEqual(parseBackup(serialize(s, month)).months['2026-03'].assignments, s.months['2026-03'].assignments);
});

test('pool suggestions list conflict-free pacte intern people for uncovered holiday places', () => {
  const s = fixture(4); const [a, b, c, d] = s.participants;
  a.agreement = 'pacte'; b.agreement = 'pacte'; c.agreement = 'pacte';
  const duty = (p, date, kind = '24', seat = 0) => ({ date, kind, seat, participantId: p.id, fixed: false, override: false });
  // Everyone already has 24 holiday hours this month; Saturday 2026-10-24 seat 0 is uncovered.
  s.months[month].assignments = [duty(a, '2026-10-03'), duty(b, '2026-10-04'), duty(c, '2026-10-10'), duty(d, '2026-10-11')];
  s.months['2026-03'] = { ...newMonth(), assignments: [duty(b, '2026-03-07'), duty(b, '2026-03-14')] }; // b used 24 extra hours
  const place = poolSuggestions(s, month).find(x => x.date === '2026-10-24' && x.seat === 0);
  assert.equal(place.kind, '24');
  assert.deepEqual(place.candidates.map(x => x.participantId), [a.id, c.id, b.id], 'Most remaining yearly hours first; non-pacte d excluded');
  assert.deepEqual(place.candidates.map(x => x.remaining), [48, 48, 24]);
  // Exhausted pool: b loses eligibility.
  s.months['2026-05'] = { ...newMonth(), assignments: [duty(b, '2026-05-02'), duty(b, '2026-05-09')] };
  assert(!poolSuggestions(s, month).find(x => x.date === '2026-10-24').candidates.some(x => x.participantId === b.id));
  // A weekday holiday is a weekday date for Pacte intern, so it never draws on the yearly pool.
  s.months[month].holidays = ['2026-10-16'];
  assert(!poolSuggestions(s, month).some(x => x.date === '2026-10-16'), 'Weekday holiday is not pool work for Pacte intern');
  // Spacing: c cannot take 2026-10-11/12 (near 2026-10-10).
  assert(!poolSuggestions(s, month).find(x => x.date === '2026-10-11' && x.seat === 1).candidates.some(x => x.participantId === c.id));
});
const customPact = (s, limits) => { const pact = { id: randomUUID(), ...emptyPactLimits(), ...limits }; (s.pacts ??= []).push(pact); return pact; };
const fridaySaturday = [null, null, null, null, null, 1, 1];
test('custom pact per-weekday caps: 1 Friday and 1 Saturday a month', () => {
  const s = fixture(1), p = s.participants[0]; p.agreement = customPact(s, { perWeekday: fridaySaturday }).id;
  // Fridays 2026-10-02 and 2026-10-16; Saturdays 2026-10-03 and 2026-10-24.
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-16'), [assignment(s, '2026-10-02')]), ['Límit mensual de divendres superat']);
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-24'), [assignment(s, '2026-10-03')]), ['Límit mensual de dissabte superat']);
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-24'), [assignment(s, '2026-10-02')]), [], 'Different weekdays; no holiday-hour limit');
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-05'), ['2026-10-02', '2026-10-09', '2026-10-13', '2026-10-21', '2026-10-26'].map(d => assignment(s, d))).filter(m => m.startsWith('Límit')), [], 'No weekday-total limit');
  assert.deepEqual(ruleIssues(s, '2026-11', assignment(s, '2026-11-06'), [assignment(s, '2026-10-02')]), [], 'Caps reset monthly');
  // A holiday Friday still counts as a Friday.
  s.months[month].holidays = ['2026-10-16'];
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-16'), [assignment(s, '2026-10-02')]).includes('Límit mensual de divendres superat'));
});
test('custom pact may turn the team Friday rule off; built-ins keep it', () => {
  const s = fixture(1), p = s.participants[0], pact = customPact(s, {});
  p.agreement = pact.id;
  const friday = 'Només una guàrdia en divendres o vigília de festiu entre setmana per persona cada dos mesos consecutius';
  assert.ok(!ruleIssues(s, month, assignment(s, '2026-10-02'), [assignment(s, '2026-09-25')]).includes(friday));
  pact.fridayRule = true;
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-02'), [assignment(s, '2026-09-25')]).includes(friday));
  p.agreement = 'tercer';
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-02'), [assignment(s, '2026-09-25')]).includes(friday));
});
test('custom pact limits: totals, Sundays-only, and extras lifting a weekday cap once', () => {
  const s = fixture(1), p = s.participants[0];
  p.agreement = customPact(s, { ordinary: 1, holidayHours: 12, sundaysOnly: true, perWeekday: fridaySaturday }).id;
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-05'), [assignment(s, '2026-10-01')]).includes('Límit mensual de dies laborables superat'));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-03', 'day'), []).includes('Aquest pacte només permet festius en diumenge'));
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-11'), []).includes('Límit mensual de festius superat'), '24 h above a 12 h allowance');
  p.agreement = customPact(s, { perWeekday: fridaySaturday }).id; p.extraDuties = 1;
  const fridays = ['2026-10-02', '2026-10-16'].map(d => assignment(s, d));
  assert.deepEqual(ruleIssues(s, month, fridays[1], [fridays[0]]), [], 'One extra lifts the 2nd Friday');
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-30'), fridays), ['Límit mensual de divendres superat']);
  assert.equal(monthlyExcess(s, p, month, fridays).extrasUsed, 1);
  // A duty over two caps uses one extra.
  p.agreement = customPact(s, { ordinary: 1, perWeekday: fridaySaturday }).id;
  assert.deepEqual(ruleIssues(s, month, fridays[1], [fridays[0]]), []);
  assert.equal(monthlyExcess(s, p, month, fridays).extrasUsed, 1);
});
test('custom pact yearly hours produce pool suggestions like Pacte intern', () => {
  const s = fixture(2), [a, b] = s.participants;
  a.agreement = customPact(s, { holidayHours: 24, yearlyHours: 12 }).id; a.allowedKinds = ['day', 'night'];
  const duty = (p, date, kind = '24', seat = 0) => ({ date, kind, seat, participantId: p.id, fixed: false, override: false });
  s.months[month].assignments = [duty(a, '2026-10-03', 'day'), duty(a, '2026-10-10', 'night'), duty(b, '2026-10-04')];
  const place = poolSuggestions(s, month).find(x => x.date === '2026-10-24' && x.seat === 0);
  assert.deepEqual(place.candidates, [{ participantId: a.id, kind: 'day', remaining: 12 }], 'Only 12 yearly hours: a half is offered');
  assert.equal(poolRemaining(s, a.id, '2026'), 12);
  assert.deepEqual(ruleIssues(s, month, duty(a, '2026-10-24', 'day'), s.months[month].assignments), []);
  assert.ok(ruleIssues(s, month, duty(a, '2026-10-24'), s.months[month].assignments).includes('Hores extra anuals del pacte esgotades'));
});
test('generator respects custom pact caps and audits clean', () => {
  const s = fixture(20), pact = customPact(s, { perWeekday: fridaySaturday });
  s.participants.forEach(p => { p.agreement = pact.id; });
  const result = generate(s, month, searchOptions());
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
  for (const p of s.participants) for (const wd of [5, 6])
    assert.ok(result.assignments.filter(a => a.participantId === p.id && weekday(a.date) === wd).length <= 1);
  assert.ok(result.assignments.length > 0);
});
test('pool suggestions are empty when nobody qualifies, and skip people who need no extra hours', () => {
  const s = fixture(2); s.participants[0].agreement = 'pacte';
  assert.deepEqual(poolSuggestions(s, month), [], 'Places someone can fill within the normal limits get no pool suggestion');
  s.participants[0].agreement = 'tercer';
  s.months[month].assignments = [{ date: '2026-10-03', kind: '24', seat: 0, participantId: s.participants[0].id, fixed: false, override: false }];
  assert(poolSuggestions(s, month).every(x => !x.candidates.length));
  assert(!poolSuggestions(s, month).some(x => x.date === '2026-10-03' && x.seat === 0), 'Covered places are not listed');
  const half = { date: '2026-10-04', kind: 'day', seat: 1, participantId: s.participants[1].id, fixed: false, override: false };
  s.participants[1].allowedKinds = ['day', 'night']; s.months[month].assignments.push(half);
  assert.equal(poolSuggestions(s, month).find(x => x.date === '2026-10-04' && x.seat === 1).kind, 'night', 'Only the missing half is offered');
});
test('saved suggestions carry names in the backup file only', () => {
  const s = fixture(1); s.participants[0].agreement = 'pacte';
  const suggestions = [{ date: '2026-10-24', seat: 0, kind: '24', candidates: [{ participantId: s.participants[0].id, kind: '24', remaining: 48 }] }];
  const text = serializeBackup(s, new Map([[s.participants[0].id, 'QA_SUGGESTION_NAME']]), month, suggestions);
  assert.equal(JSON.parse(text).suggestions[0].candidates[0].name, 'QA_SUGGESTION_NAME');
  assert(!serialize(parseBackupFile(text).state).includes('QA_SUGGESTION_NAME'));
});

test('nth-weekday blocks apply to chosen occurrences every month', () => {
  const s = fixture(1), p = s.participants[0];
  p.blockedNthWeekdays = [{ weekday: 2, nth: 2 }, { weekday: 2, nth: 3 }, { weekday: 2, nth: 4 }];
  // Tuesdays in 2026-09: 1st, 8th, 15th, 22nd, 29th (1st–5th occurrences).
  const blocked = date => ruleIssues(s, '2026-09', assignment(s, date), []).some(m => m.startsWith('Dia bloquejat ('));
  assert.deepEqual(['2026-09-01', '2026-09-08', '2026-09-15', '2026-09-22', '2026-09-29'].map(blocked), [false, true, true, true, false]);
  assert.ok(ruleIssues(s, '2026-09', assignment(s, '2026-09-08'), []).includes('Dia bloquejat (2n dimarts)'));
  assert.ok(!blocked('2026-09-09'), 'Other weekdays are unaffected');
  assert.equal(nthOfMonth('2026-10-07'), 1); assert.equal(nthOfMonth('2026-10-08'), 2); assert.equal(nthOfMonth('2026-10-29'), 5);
});
test('nth-weekday blocks are validated, deduplicated, and omitted when empty', () => {
  const s = fixture(2);
  s.participants[0].blockedNthWeekdays = [{ weekday: 2, nth: 3 }, { weekday: 2, nth: 2 }, { weekday: 2, nth: 3, extra: 'x' }];
  s.participants[1].blockedNthWeekdays = [];
  const restored = parseBackup(serialize(s, month));
  assert.deepEqual(restored.participants[0].blockedNthWeekdays, [{ weekday: 2, nth: 2 }, { weekday: 2, nth: 3 }]);
  assert.equal(restored.participants[1].blockedNthWeekdays, undefined);
  for (const bad of [[{ weekday: 2, nth: 0 }], [{ weekday: 2, nth: 6 }], [{ weekday: 7, nth: 1 }], 'x'])
    { const t = fixture(1); t.participants[0].blockedNthWeekdays = bad; assert.throws(() => parseBackup(JSON.stringify(t))); }
});

test('monthly extra duties allow duties above the agreement limits, weekday excess first', () => {
  const s = fixture(1), p = s.participants[0]; p.extraDuties = 2;
  const weekdays = ['2026-10-01', '2026-10-05', '2026-10-08', '2026-10-13', '2026-10-16'].map(d => assignment(s, d));
  const limit = 'Límit mensual de dies laborables superat';
  assert.ok(!ruleIssues(s, month, weekdays[3], weekdays.slice(0, 3)).includes(limit), '4th weekday uses an extra');
  assert.ok(!ruleIssues(s, month, weekdays[4], weekdays.slice(0, 4)).includes(limit), '5th weekday uses the 2nd extra');
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-21'), weekdays).includes(limit), '6th weekday has no extra left');
  assert.ok(ruleIssues(s, month, weekdays[3], weekdays.slice(0, 3), { useExtras: false }).includes(limit), 'Generator first pass ignores extras');
  assert.equal(monthlyExcess(s, p, month, weekdays).extrasUsed, 2);
  // Both extras spent on weekdays: a holiday beyond 24 h is refused, and the weekday duty is not blamed for it.
  const holidays = [assignment(s, '2026-10-24'), assignment(s, '2026-10-31')];
  assert.ok(ruleIssues(s, month, holidays[1], [...weekdays, holidays[0]]).includes('Límit mensual de festius superat'));
  // Taking a weekday that steals the extra a holiday duty relied on is blamed on the new duty.
  p.extraDuties = 1;
  const stolen = ruleIssues(s, month, weekdays[3], [...weekdays.slice(0, 3), ...holidays]);
  assert.ok(stolen.includes('Límit mensual de festius superat'), 'The weekday duty would leave the holiday uncovered');
});
test('an extra covers one holiday duty of any length beyond 24 hours', () => {
  const s = fixture(1), p = s.participants[0]; p.extraDuties = 1; p.allowedKinds = ['24'];
  const first = assignment(s, '2026-10-03'), second = assignment(s, '2026-10-10'), third = assignment(s, '2026-10-17');
  assert.deepEqual(ruleIssues(s, month, second, [first]), [], 'A 24-hour duty beyond the allowance uses the extra');
  assert.ok(ruleIssues(s, month, third, [first, second]).includes('Límit mensual de festius superat'));
  p.allowedKinds = ['day', 'night'];
  const shortA = assignment(s, '2026-10-03', 'day'), shortB = assignment(s, '2026-10-10', 'night'), shortC = assignment(s, '2026-10-17', 'day');
  assert.deepEqual(ruleIssues(s, month, shortC, [shortA, shortB]), [], 'A 12-hour duty beyond the allowance also uses one extra');
});
test('extras are used before the pacte intern yearly pool', () => {
  const s = fixture(1), p = s.participants[0]; p.agreement = 'pacte'; p.extraDuties = 1;
  s.months[month].assignments = [assignment(s, '2026-10-03'), assignment(s, '2026-10-10')];
  assert.equal(poolUsed(s, p.id, '2026'), 0, 'The extra covers the second holiday duty');
  assert.equal(poolRemaining(s, p.id, '2026'), 48);
  assert.deepEqual(ruleIssues(s, month, assignment(s, '2026-10-17'), s.months[month].assignments), [], 'Third duty draws on the pool');
  s.months[month].assignments.push(assignment(s, '2026-10-17'));
  assert.equal(poolUsed(s, p.id, '2026'), 24);
});
test('extras keep every other rule and are validated', () => {
  const s = fixture(1), p = s.participants[0]; p.extraDuties = 5;
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-02'), [assignment(s, '2026-10-01')]).includes('Cal deixar almenys dos dies lliures entre guàrdies'));
  p.blockedDates = ['2026-10-20'];
  assert.ok(ruleIssues(s, month, assignment(s, '2026-10-20'), []).includes('Data bloquejada'));
  const t = fixture(2); t.participants[0].extraDuties = 3; t.participants[1].extraDuties = 0;
  const restored = parseBackup(serialize(t, month));
  assert.equal(restored.participants[0].extraDuties, 3);
  assert.equal(restored.participants[1].extraDuties, undefined, 'Zero is not stored');
  for (const bad of [-1, 11, 1.5, '2']) { const u = fixture(1); u.participants[0].extraDuties = bad; assert.throws(() => parseBackup(JSON.stringify(u)), String(bad)); }
});
