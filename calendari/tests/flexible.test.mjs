import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { newMonth, emptyState, slotsForDate, structuralIssues, audit, generate, serialize, parseBackup, monthDates, holiday, HOURS, monthlyExcess, ruleIssues } from '../core.mjs';
const month = '2026-10';
function fixture(count = 8) {
  const state = emptyState(); state.months[month] = newMonth();
  for (let i = 0; i < count; i++) state.participants.push({ id: randomUUID(), code: state.nextCode++, allowedKinds: ['24'], blockedWeekdays: [], blockedDates: [], linia: 'A', agreement: 'tercer' });
  return state;
}
const duty = (s, date, kind, seat, person) => ({ date, kind, seat, participantId: s.participants[person].id, fixed: true, override: false });
test('every holiday accepts all three coverage combinations without a mode', () => {
  const s = fixture();
  for (const assignments of [
    [duty(s, '2026-10-03', '24', 0, 0), duty(s, '2026-10-03', '24', 1, 1)],
    [duty(s, '2026-10-03', '24', 0, 0), duty(s, '2026-10-03', 'day', 1, 1), duty(s, '2026-10-03', 'night', 1, 2)],
    [duty(s, '2026-10-03', 'day', 0, 0), duty(s, '2026-10-03', 'night', 0, 1), duty(s, '2026-10-03', 'day', 1, 2), duty(s, '2026-10-03', 'night', 1, 3)],
  ]) {
    for (const a of assignments) s.participants.find(p => p.id === a.participantId).allowedKinds = [a.kind];
    s.months[month].assignments = assignments;
    assert.deepEqual(audit(s, month), []);
    assert.equal(slotsForDate('2026-10-03', s.months[month]).length, assignments.length);
    assert.equal(assignments.reduce((n, a) => n + HOURS[a.kind], 0), 48);
  }
});
test('24-hour coverage cannot overlap a 12-hour shift on the same place', () => {
  const s = fixture();
  const long = duty(s, '2026-10-03', '24', 0, 0), short = duty(s, '2026-10-03', 'day', 0, 1);
  assert.ok(structuralIssues(s, month, long, [short]).length);
  assert.ok(structuralIssues(s, month, short, [long]).length);
});
test('legacy monthly modes are discarded without losing existing assignments', () => {
  const s = fixture(); s.months[month].holidayMode = '12';
  s.months[month].assignments = [duty(s, '2026-10-03', '24', 0, 0), duty(s, '2026-10-03', 'day', 1, 1)];
  const restored = parseBackup(serialize(s));
  assert.equal(restored.months[month].holidayMode, undefined);
  assert.deepEqual(restored.months[month].assignments, s.months[month].assignments);
});
test('generator chooses different holiday combinations in a single month', () => {
  const s = fixture(9), dates = ['2026-10-03', '2026-10-10', '2026-10-17'];
  const kinds = [['24'], ['24'], ['24'], ['day'], ['night'], ['day'], ['night'], ['day'], ['night']];
  s.participants.forEach((p, i) => {
    p.allowedKinds = kinds[i];
    const available = i < 2 ? dates[0] : i < 5 ? dates[1] : dates[2];
    p.blockedDates = monthDates(month).filter(d => d !== available);
  });
  let ticks = 0;
  const result = generate(s, month, { timeMs: 1, random: () => 0.5, now: () => ticks++ < 200 ? 0 : 1000 });
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), []);
  for (const [i, date] of dates.entries()) {
    const actual = result.assignments.filter(a => a.date === date);
    assert.equal(actual.length, [2, 3, 4][i]);
    assert.equal(actual.reduce((n, a) => n + HOURS[a.kind], 0), 48);
  }
});

test('generation refuses to run while any participant lacks a linia or agreement', () => {
  const s = fixture(3); delete s.participants[1].linia; s.participants[2].agreement = null;
  assert.throws(() => generate(s, month, { timeMs: 1 }), /Tria la línia i l’acord.*P002, P003/);
});
test('a mixed 20-person team gets a rule-clean proposal that never uses the pacte pool', () => {
  const s = fixture(20);
  s.participants.forEach((p, i) => {
    p.linia = i % 3 === 2 ? 'B' : 'A';
    p.agreement = ['tercer', 'pacte', 'acord50', 'tercer'][i % 4];
  });
  let ticks = 0, seed = 7;
  const random = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };
  const result = generate(s, month, { timeMs: 1, random, now: () => ticks++ < 150 ? 0 : 1000 });
  s.months[month].assignments = result.assignments;
  assert.deepEqual(audit(s, month), [], 'Generation never introduces rule or structural issues');
  assert(result.assignments.length > 30, 'Most of the month is still covered');
  const config = s.months[month];
  for (const p of s.participants) {
    const own = result.assignments.filter(a => a.participantId === p.id);
    const holidayHours = own.filter(a => holiday(a.date, config)).reduce((n, a) => n + HOURS[a.kind], 0);
    assert(holidayHours <= 24, 'Pacte intern stays within the monthly allowance during generation');
  }
});

test('monthly extras raise coverage of a short-handed team without rule issues, and are used last', () => {
  const run = extras => {
    const s = fixture(8); s.participants[0].extraDuties = extras;
    let ticks = 0, seed = 11;
    const random = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };
    const result = generate(s, month, { timeMs: 1, random, now: () => ticks++ < 120 ? 0 : 1000 });
    s.months[month].assignments = result.assignments;
    return { s, result };
  };
  const without = run(0), withExtras = run(4);
  assert(withExtras.result.coveredHours > without.result.coveredHours, 'Extras add coverage');
  assert.deepEqual(audit(withExtras.s, month), [], 'Extras never create rule issues');
  const used = monthlyExcess(withExtras.s, withExtras.s.participants[0], month, withExtras.result.assignments).extrasUsed;
  assert(used > 0 && used <= 4, `extras used: ${used}`);
  // Last resort: for each duty that needed an extra, nobody else fits that seat within the normal limits.
  const { s, result } = withExtras, p0 = s.participants[0];
  const extraDuties = result.assignments.filter(a => a.participantId === p0.id).filter(a => {
    const rest = result.assignments.filter(b => b !== a);
    return ruleIssues(s, month, a, rest, { usePool: false, useExtras: false }).length > 0;
  });
  assert(extraDuties.length > 0);
  for (const a of extraDuties) {
    const rest = result.assignments.filter(b => b !== a);
    const alternative = s.participants.slice(1).find(p => {
      const c = { ...a, participantId: p.id };
      return !structuralIssues(s, month, c, rest).length && !ruleIssues(s, month, c, rest, { usePool: false, useExtras: false }).length;
    });
    assert.equal(alternative, undefined, `${a.date} could have gone to someone within normal limits`);
  }
});

const quickRun = (s, options = {}) => {
  let ticks = 0, seed = 5;
  const random = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };
  return generate(s, month, { timeMs: 1, random, now: () => ticks++ < 60 ? 0 : 1000, ...options });
};
test('generation keeps hand-made duties, including accepted exceptions, and replaces the rest', () => {
  const s = fixture(12);
  const manual = { ...duty(s, '2026-10-01', '24', 0, 0), fixed: false, manual: true };
  // An accepted exception: two days apart from the first duty breaks the spacing rule.
  const exception = { ...duty(s, '2026-10-02', '24', 1, 0), fixed: false, override: true, manual: true };
  const generated = { ...duty(s, '2026-10-05', '24', 0, 1), fixed: false };
  s.months[month].assignments = [manual, exception, generated];
  const result = quickRun(s);
  assert.equal(result.kept, 2); assert.equal(result.dropped, 0);
  assert.deepEqual(result.assignments.find(a => a.date === '2026-10-01' && a.seat === 0), manual);
  assert.deepEqual(result.assignments.find(a => a.date === '2026-10-02' && a.seat === 1), exception);
  assert(result.assignments.filter(a => a !== manual && a.participantId === s.participants[0].id && !a.manual)
    .every(a => Math.abs(Number(a.date.slice(8)) - 2) > 2), 'New duties respect the kept ones');
  assert(result.assignments.filter(a => !a.manual).every(a => !a.override), 'No new exceptions');
  s.months[month].assignments = result.assignments;
  const issues = audit(s, month);
  assert(issues.every(i => i.assignment.manual), 'Only the kept exception has rule issues');
});
test('replacing the whole month drops hand-made duties; structural conflicts are dropped and counted', () => {
  const s = fixture(12);
  s.months[month].assignments = [{ ...duty(s, '2026-10-01', '24', 0, 0), fixed: false, manual: true }];
  const replaced = quickRun(s, { keepManual: false });
  assert.equal(replaced.kept, 0);
  assert(!replaced.assignments.some(a => a.manual));
  // A 12-hour duty on a weekday (for example after a holiday was removed) cannot be kept.
  s.months[month].assignments = [{ ...duty(s, '2026-10-01', 'day', 0, 0), fixed: false, manual: true }];
  const result = quickRun(s);
  assert.equal(result.kept, 0); assert.equal(result.dropped, 1);
  assert(!result.assignments.some(a => a.manual));
});
test('the manual flag is stored only when true and rejects non-boolean values', () => {
  const s = fixture(2);
  s.months[month].assignments = [{ ...duty(s, '2026-10-01', '24', 0, 0), manual: true }, { ...duty(s, '2026-10-05', '24', 0, 1), manual: false }];
  const restored = parseBackup(serialize(s)).months[month].assignments;
  assert.equal(restored[0].manual, true);
  assert.equal('manual' in restored[1], false);
  s.months[month].assignments[0].manual = 'yes';
  assert.throws(() => parseBackup(serialize(s)));
});
