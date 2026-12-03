import { cityById, isOfficialHoliday } from './holidays.mjs?v=ccb093538e6b';
export const STORAGE_KEY = 'calendari.anonymous.v1';
export const KINDS = ['24', 'day', 'night'];
export const LINIES = ['A', 'B'];
export const AGREEMENTS = ['tercer', 'pacte', 'acord50'];
export const WEEKDAYS = ['Diumenge', 'Dilluns', 'Dimarts', 'Dimecres', 'Dijous', 'Divendres', 'Dissabte'];
export const HOURS = { '24': 24, day: 12, night: 12 };
// Legacy mixed permissions default to 24 hours. Short shifts remain independently selectable.
export const exclusiveKinds = kinds => kinds.includes('24') ? ['24'] : ['day', 'night'].filter(kind => kinds.includes(kind));
// The 12-hour permissions apply to holidays and weekends only: on weekdays (always two 24-hour
// places) a 12-hour participant takes 24-hour duties; on holidays they take only their 12-hour kinds.
export function kindAllowed(p, kind, isHoliday) {
  const kinds = exclusiveKinds(p.allowedKinds);
  if (!kinds.length) return false;
  return kinds.includes('24') || !isHoliday ? kind === '24' : kinds.includes(kind);
}
export const holidayDutyLimit = p => exclusiveKinds(p.allowedKinds).includes('24') ? 1 : exclusiveKinds(p.allowedKinds).length ? 2 : 0;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
export const pad = n => String(n).padStart(2, '0');
export function todayMonth() { const d = new Date(); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}`; }
export function emptyState() { return { version: 1, nextCode: 1, participants: [], months: {} }; }
export function newMonth() { return { holidays: [], assignments: [] }; }
export function monthDates(month) {
  const [y, m] = month.split('-').map(Number);
  return Array.from({ length: new Date(Date.UTC(y, m, 0)).getUTCDate() }, (_, i) => `${month}-${pad(i + 1)}`);
}
export function weekday(date) { return new Date(`${date}T12:00:00Z`).getUTCDay(); }
export function shiftDate(date, n) { const d = new Date(`${date}T12:00:00Z`); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); }
export function shiftMonth(month, n) { const [y, m] = month.split('-').map(Number); return new Date(Date.UTC(y, m - 1 + n, 1)).toISOString().slice(0, 7); }
export function holiday(date, config) { return [0, 6].includes(weekday(date)) || config.holidays.includes(date) || isOfficialHoliday(config.cityId, date); }
// The eve of a holiday counts as a Friday: a Monday–Thursday date (itself a holiday or not) whose
// next day is any holiday. The next day may fall in the following month: its official holidays
// come from the bundled data and its manual ones only when that month is saved. `config` is the
// date's own month config.
export function holidayEve(state, date, config) {
  const wd = weekday(date);
  if (wd < 1 || wd > 4) return false;
  const next = shiftDate(date, 1), nextMonth = next.slice(0, 7);
  const nextConfig = nextMonth === date.slice(0, 7) ? config : state.months[nextMonth] ?? { holidays: [], cityId: config.cityId ?? state.cityId };
  return holiday(next, nextConfig);
}
export const fridayLike = (state, date, config) => weekday(date) === 5 || holidayEve(state, date, config);
// The weekday a duty counts as for the Friday rule and per-weekday caps: an eve counts only as Friday.
export const countedWeekday = (state, date, config) => fridayLike(state, date, config) ? 5 : weekday(date);
const monthConfig = (state, date) => state.months[date.slice(0, 7)] ?? { ...newMonth(), cityId: state.cityId };
export function slotsForDate(date, config) {
  return [0, 1].flatMap(seat => {
    const split = holiday(date, config) && (config.assignments ?? []).some(a => a.date === date && a.seat === seat && a.kind !== '24');
    return (split ? ['day', 'night'] : ['24']).map(kind => ({ date, kind, seat }));
  });
}
export const slotKey = s => `${s.date}/${s.kind}/${s.seat}`;
export function slotsForMonth(month, config) { return monthDates(month).flatMap(d => slotsForDate(d, config)); }
export function allAssignments(state) { return Object.values(state.months).flatMap(m => m.assignments); }
// Rules reach at most two dates away and Fridays (and holiday eves) in adjacent months, so checks for
// `month` only need the previous, current, and next saved months. Scanning every saved
// month made generation slow down as history grew.
export function nearbyAssignments(state, month) {
  return [shiftMonth(month, -1), month, shiftMonth(month, 1)].flatMap(m => state.months[m]?.assignments ?? []);
}
export function participantCode(p) { return `P${String(p.code).padStart(3, '0')}`; }
export function totals(state, month, assignments = state.months[month]?.assignments ?? []) {
  const config = state.months[month] ?? newMonth();
  const result = Object.fromEntries(state.participants.map(p => [p.id, { hours: 0, holidayHours: 0, holidays: 0, ordinary: 0, weekends: 0 }]));
  const people = new Map(state.participants.map(p => [p.id, p]));
  for (const a of assignments) {
    const t = result[a.participantId];
    if (!t) continue;
    t.hours += HOURS[a.kind];
    // Holiday and weekday counts follow the participant's agreement (see limitHoliday).
    const counted = limitHoliday(state, people.get(a.participantId), a.date, config);
    t[counted ? 'holidays' : 'ordinary']++;
    if (counted) t.holidayHours += HOURS[a.kind];
    if ([0, 6].includes(weekday(a.date))) t.weekends++;
  }
  return result;
}
// Workload balancing uses calendar quarters (Jan–Mar, Apr–Jun, Jul–Sep, Oct–Dec) of one year.
export function quarterMonths(month) {
  const first = Math.floor((Number(month.slice(5, 7)) - 1) / 3) * 3 + 1;
  return [0, 1, 2].map(i => `${month.slice(0, 4)}-${pad(first + i)}`);
}
// Per-participant totals over the quarter of `month`, counting every saved month of it (earlier
// and later); `assignments` replaces `month`'s own. Holiday duties follow the agreement's
// counting (see limitHoliday); `fridays` counts Fridays and holiday eves.
export function quarterTotals(state, month, assignments = state.months[month]?.assignments ?? []) {
  const result = Object.fromEntries(state.participants.map(p => [p.id, { hours: 0, holidays: 0, weekends: 0, fridays: 0 }]));
  const people = new Map(state.participants.map(p => [p.id, p]));
  for (const m of quarterMonths(month)) {
    const config = m === month ? state.months[m] ?? { ...newMonth(), cityId: state.cityId } : state.months[m];
    if (!config) continue;
    for (const a of m === month ? assignments : config.assignments) addQuarterDuty(state, result, people, a, config);
  }
  return result;
}
function addQuarterDuty(state, result, people, a, config) {
  const t = result[a.participantId];
  if (!t) return;
  t.hours += HOURS[a.kind];
  if (limitHoliday(state, people.get(a.participantId), a.date, config)) t.holidays++;
  if ([0, 6].includes(weekday(a.date))) t.weekends++;
  if (fridayLike(state, a.date, config)) t.fridays++;
}
// Balancing compares only people on the same agreement (each built-in agreement and each custom
// pact is its own group). Returns arrays of participant ids, one per agreement in use.
export function agreementGroups(state) {
  const groups = new Map();
  for (const p of state.participants) groups.set(p.agreement ?? '', [...(groups.get(p.agreement ?? '') ?? []), p.id]);
  return groups;
}
// Spread of `key` within each agreement group, as an integer: n·Σx² − (Σx)² summed over groups
// (n times the group's sum of squared deviations from its mean).
export function groupSpread(groups, totalsById, key) {
  let spread = 0;
  for (const ids of groups.values()) {
    let sum = 0, squares = 0;
    for (const id of ids) { const v = totalsById[id][key]; sum += v; squares += v * v; }
    spread += ids.length * squares - sum * sum;
  }
  return spread;
}

// The Nth occurrence of a weekday within its month: days 1–7 are the 1st, 8–14 the 2nd, …
export const nthOfMonth = date => Math.ceil(Number(date.slice(8, 10)) / 7);
export const ORDINALS = { 1: '1r', 2: '2n', 3: '3r', 4: '4t', 5: '5è' };
export const normalizeNthBlocks = blocks => [...new Map(blocks.map(b => [`${b.weekday}/${b.nth}`, { weekday: b.weekday, nth: b.nth }])).values()]
  .sort((a, b) => a.weekday - b.weekday || a.nth - b.nth);
export const MONTHLY_HOLIDAY_HOURS = 24;
export const PACTE_YEARLY_EXTRA_HOURS = 48;
export const MIN_GAP_DAYS = 2; // free days required on each side of a start date
const dayNumber = date => Date.UTC(+date.slice(0, 4), +date.slice(5, 7) - 1, +date.slice(8, 10)) / 86400000;
// Two duties on one date share hours unless one is the day half and the other the night half.
export const overlaps = (a, b) => a.date === b.date && (a.kind === '24' || b.kind === '24' || a.kind === b.kind);
export const MAX_EXTRA_DUTIES = 10;
export const BALANCE_MESSAGE = 'Cal alternar les guàrdies de 12 hores entre dia i nit';
export const FRIDAY_MESSAGE = 'Només una guàrdia en divendres o vigília de festiu entre setmana per persona cada dos mesos consecutius';
// Every agreement is described by the same limits. `null` means no limit. `perWeekday` is indexed
// by `weekday()` (0 = Sunday) and caps duties starting on that weekday each month; a holiday eve
// counts only as Friday (see `countedWeekday`).
const NO_WEEKDAY_CAPS = [null, null, null, null, null, null, null];
export const BUILT_IN_LIMITS = {
  tercer: { ordinary: 3, holidayHours: 24, perWeekday: NO_WEEKDAY_CAPS, sundaysOnly: false, yearlyHours: 0, fridayRule: true },
  pacte: { ordinary: 3, holidayHours: 24, perWeekday: NO_WEEKDAY_CAPS, sundaysOnly: false, yearlyHours: 48, fridayRule: true },
  acord50: { ordinary: 2, holidayHours: 24, perWeekday: NO_WEEKDAY_CAPS, sundaysOnly: true, yearlyHours: 0, fridayRule: true },
};
export const MAX_PACTS = 50;
// A new custom pact has no limits at all.
export const emptyPactLimits = () => ({ ordinary: null, holidayHours: null, perWeekday: [...NO_WEEKDAY_CAPS], sundaysOnly: false, yearlyHours: 0, fridayRule: false });
// The participant's limits, or null when the agreement is unset or unknown.
export function agreementLimits(state, p) {
  if (!p?.agreement) return null;
  return BUILT_IN_LIMITS[p.agreement] ?? state.pacts?.find(pact => pact.id === p.agreement) ?? null;
}
// Limits used for counting: an unset or unknown agreement counts like Tercer acord (the unset
// agreement itself is a separate warning).
const countingLimits = (state, p) => agreementLimits(state, p) ?? BUILT_IN_LIMITS.tercer;
// Whether a duty on `date` counts as holiday work for the participant's agreement limits. For the
// three built-in agreements (and an unset agreement, counted like Tercer acord) only Saturdays and
// Sundays do: a weekday holiday counts as a weekday date. Custom pacts count every holiday. The
// date's shift structure (12-hour splits and permissions) still follows `holiday()`.
export function limitHoliday(state, p, date, config) {
  const custom = agreementLimits(state, p) && !BUILT_IN_LIMITS[p.agreement];
  return custom ? holiday(date, config) : [0, 6].includes(weekday(date));
}
// Duties above the agreement limits in one month, after the participant's monthly extra duties.
// In date order, a duty is over-limit when it passes the non-holiday date total, the holiday
// hours (by the hours beyond the allowance), or its weekday's cap. One extra covers one
// over-limit duty, whatever its length or how many caps it passes: non-holiday duties first, then
// holiday duties, each in date order. Returns what extras leave uncovered.
export function monthlyExcess(state, p, month, assignments, { useExtras = true } = {}) {
  const config = state.months[month] ?? newMonth();
  const limits = countingLimits(state, p);
  const own = assignments.filter(a => a.participantId === p.id && a.date.startsWith(month))
    .sort((a, b) => a.date.localeCompare(b.date) || KINDS.indexOf(a.kind) - KINDS.indexOf(b.kind));
  const perWeekday = [0, 0, 0, 0, 0, 0, 0];
  let ordinaryCount = 0, holidayHours = 0;
  const ordinaryOver = [], holidayOver = [];
  for (const a of own) {
    const wd = countedWeekday(state, a.date, config), cap = limits.perWeekday[wd];
    const overWeekday = cap !== null && ++perWeekday[wd] > cap;
    if (limitHoliday(state, p, a.date, config)) {
      const before = holidayHours; holidayHours += HOURS[a.kind];
      const hours = limits.holidayHours === null || holidayHours <= limits.holidayHours ? 0 : holidayHours - Math.max(before, limits.holidayHours);
      if (hours || overWeekday) holidayOver.push({ hours, weekday: overWeekday ? wd : null });
    } else {
      const overTotal = limits.ordinary !== null && ++ordinaryCount > limits.ordinary;
      if (overTotal || overWeekday) ordinaryOver.push({ total: overTotal, weekday: overWeekday ? wd : null });
    }
  }
  let extras = useExtras ? (p.extraDuties ?? 0) : 0;
  const ordinaryCovered = Math.min(extras, ordinaryOver.length); extras -= ordinaryCovered;
  const holidayCovered = Math.min(extras, holidayOver.length);
  const ordinaryLeft = ordinaryOver.slice(ordinaryCovered), holidayLeft = holidayOver.slice(holidayCovered);
  return {
    ordinaryUncovered: ordinaryLeft.filter(d => d.total).length,
    holidayUncoveredHours: holidayLeft.reduce((sum, d) => sum + d.hours, 0),
    weekdaysUncovered: new Set([...ordinaryLeft, ...holidayLeft].map(d => d.weekday).filter(wd => wd !== null)),
    extrasUsed: ordinaryCovered + holidayCovered,
  };
}
// Yearly extra holiday hours used in `year` (Pacte intern and custom pacts with yearly hours):
// holiday hours above the monthly allowance that the month's extra duties do not cover.
// `monthOverride` replaces one month's assignments.
export function poolUsed(state, participantId, year, monthOverride = null) {
  const p = state.participants.find(p => p.id === participantId);
  if (!p) return 0;
  let used = 0;
  for (let m = 1; m <= 12; m++) {
    const month = `${year}-${pad(m)}`;
    const assignments = monthOverride?.month === month ? monthOverride.assignments : state.months[month]?.assignments;
    if (assignments) used += monthlyExcess(state, p, month, assignments).holidayUncoveredHours;
  }
  return used;
}
export function poolRemaining(state, participantId, year) {
  const p = state.participants.find(p => p.id === participantId);
  return Math.max(0, (p ? countingLimits(state, p).yearlyHours : 0) - poolUsed(state, participantId, year));
}
// `usePool: false` makes Pacte intern participants keep the plain monthly allowance; the
// generator uses it so it never draws on the yearly pool by itself. `useExtras: false` ignores
// the participant's monthly extra duties (the generator's first preference).
export function ruleIssues(state, month, assignment, others, { usePool = true, useExtras = true } = {}) {
  const p = state.participants.find(p => p.id === assignment.participantId);
  if (!p) return ['El participant ja no existeix'];
  const config = state.months[month] ?? newMonth();
  const issues = [];
  if (!p.linia || !agreementLimits(state, p)) issues.push('Falta triar la línia o l’acord del participant');
  const isHoliday = holiday(assignment.date, config);
  if (!kindAllowed(p, assignment.kind, isHoliday)) issues.push('Tipus de torn no permès');
  if (p.blockedWeekdays.includes(weekday(assignment.date))) issues.push('Dia de la setmana bloquejat');
  const nth = nthOfMonth(assignment.date), wd = weekday(assignment.date);
  if (p.blockedNthWeekdays?.some(b => b.weekday === wd && b.nth === nth)) issues.push(`Dia bloquejat (${ORDINALS[nth]} ${WEEKDAYS[wd].toLowerCase()})`);
  if (p.blockedDates.includes(assignment.date)) issues.push('Data bloquejada');
  const own = others.filter(a => a.participantId === p.id);
  const day = dayNumber(assignment.date);
  if (own.some(a => a.date !== assignment.date && Math.abs(dayNumber(a.date) - day) <= MIN_GAP_DAYS)) issues.push('Cal deixar almenys dos dies lliures entre guàrdies');
  if (p.linia === 'B' && others.some(a => a.participantId !== p.id && overlaps(a, assignment) && state.participants.find(q => q.id === a.participantId)?.linia === 'B'))
    issues.push('Dues persones de la línia B no poden coincidir');
  const limits = countingLimits(state, p);
  // A Friday (or holiday-eve) start reserves that participant's Friday allowance in this and both
  // adjacent months. Custom pacts may turn this team rule off.
  if (limits.fridayRule && fridayLike(state, assignment.date, config)) {
    const fridayMonths = [shiftMonth(month, -1), month, shiftMonth(month, 1)];
    if (own.some(a => a.date !== assignment.date && fridayMonths.includes(a.date.slice(0, 7)) && fridayLike(state, a.date, monthConfig(state, a.date))))
      issues.push(FRIDAY_MESSAGE);
  }
  // Limits count holidays per agreement: for the built-in ones a weekday holiday is a weekday date,
  // so Acord 50's Sundays-only rule concerns weekends only.
  const limitDay = limitHoliday(state, p, assignment.date, config);
  if (limitDay && limits.sundaysOnly && weekday(assignment.date) !== 0)
    issues.push(p.agreement === 'acord50' ? 'L’acord 50 només permet festius en diumenge' : 'Aquest pacte només permet festius en diumenge');
  // Monthly limits: compare the month with and without this duty, so a duty is only blamed for
  // limits it breaks, including when it takes an extra another duty was relying on.
  const before = own.filter(a => a.date.startsWith(month));
  // Someone allowed both 12-hour kinds alternates them: day and night counts in a month differ by
  // at most one. Only the majority kind is blamed.
  const kinds = exclusiveKinds(p.allowedKinds);
  if (assignment.kind !== '24' && kinds.includes('day') && kinds.includes('night')) {
    const same = before.filter(a => a.kind === assignment.kind).length + 1;
    const opposite = before.filter(a => a.kind !== '24' && a.kind !== assignment.kind).length;
    if (same - opposite > 1) issues.push(BALANCE_MESSAGE);
  }
  // Fast path: within the normal limits nothing below can apply (most generator candidates).
  let ordinaryCount = limitDay ? 0 : 1, holidayHours = limitDay ? HOURS[assignment.kind] : 0;
  const capDay = countedWeekday(state, assignment.date, config);
  const perWeekday = [0, 0, 0, 0, 0, 0, 0]; perWeekday[capDay]++;
  for (const a of before) { perWeekday[countedWeekday(state, a.date, config)]++; if (limitHoliday(state, p, a.date, config)) holidayHours += HOURS[a.kind]; else ordinaryCount++; }
  if ((limits.ordinary === null || ordinaryCount <= limits.ordinary) && (limits.holidayHours === null || holidayHours <= limits.holidayHours) &&
    perWeekday.every((count, i) => limits.perWeekday[i] === null || count <= limits.perWeekday[i])) return issues;
  const violations = assignments => {
    const excess = monthlyExcess(state, p, month, assignments, { useExtras });
    const poolOK = usePool && limits.yearlyHours > 0 && excess.holidayUncoveredHours > 0 &&
      poolUsed(state, p.id, month.slice(0, 4), { month, assignments }) <= limits.yearlyHours;
    return { ordinary: excess.ordinaryUncovered > 0, holiday: excess.holidayUncoveredHours > 0 && !poolOK, weekdays: excess.weekdaysUncovered };
  };
  const was = violations(before), now = violations([...before, assignment]);
  if (now.ordinary && (!limitDay || !was.ordinary)) issues.push('Límit mensual de dies laborables superat');
  if (now.holiday && (limitDay || !was.holiday))
    issues.push(limits.yearlyHours > 0 && usePool ? (p.agreement === 'pacte' ? 'Hores extra anuals del pacte intern esgotades' : 'Hores extra anuals del pacte esgotades') : 'Límit mensual de festius superat');
  for (const day of now.weekdays)
    if (day === capDay || !was.weekdays.has(day)) issues.push(`Límit mensual de ${WEEKDAYS[day].toLowerCase()} superat`);
  return issues;
}
export function structuralIssues(state, month, assignment, others) {
  const config = state.months[month] ?? newMonth();
  const issues = [];
  if (!KINDS.includes(assignment.kind) || ![0, 1].includes(assignment.seat)) issues.push('Estructura de torn no vàlida');
  if (assignment.kind !== '24' && !holiday(assignment.date, config)) issues.push('Els dies laborables requereixen guàrdies de 24 hores');
  if (others.some(a => a.date === assignment.date && a.seat === assignment.seat && (a.kind === assignment.kind || a.kind === '24' || assignment.kind === '24'))) issues.push('Plaça ja ocupada');
  if (others.some(a => a.participantId === assignment.participantId && a.date === assignment.date)) issues.push('Una persona no pot fer dos torns el mateix dia');
  return issues;
}
export function audit(state, month) {
  const assignments = state.months[month]?.assignments ?? [];
  const outside = nearbyAssignments(state, month).filter(a => !a.date.startsWith(month));
  return assignments.flatMap((a, i) => {
    const others = [...outside, ...assignments.filter((_, j) => j !== i)];
    return [...structuralIssues(state, month, a, others), ...ruleIssues(state, month, a, others)].map(message => ({ assignment: a, message }));
  });
}

// Count each nominal half-day independently: four separate short duties are valid.
export function coverageStatus(date, assignments) {
  const duties = assignments.filter(a => a.date === date);
  const periods = ['day', 'night'].map(kind => [0, 1].map(seat =>
    duties.filter(a => a.seat === seat && (a.kind === '24' || a.kind === kind)).length));
  return {
    missing: periods.some(seats => seats.some(count => count === 0)),
    overstaffed: periods.some(seats => seats.some(count => count > 1))
  };
}

// Return a new assignment list; callers commit it only after every check passes.
export function movedAssignments(state, month, sourceKey, target) {
  const config = state.months[month];
  const source = config?.assignments.find(a => slotKey(a) === sourceKey);
  if (!source) throw new Error('L’assignació original ja no existeix.');
  if (!target || !monthDates(month).includes(target.date) || target.date === source.date)
    throw new Error('Tria un altre dia d’aquest mes.');
  if (target.kind !== source.kind) throw new Error('Mantén el tipus de torn original.');
  // A hand move makes the duty hand-made, so "keep" generation preserves it.
  const candidate = { date: target.date, kind: target.kind, seat: target.seat, participantId: source.participantId, fixed: false, override: false, manual: true };
  const others = nearbyAssignments(state, month).filter(a => a !== source);
  const issues = [...structuralIssues(state, month, candidate, others), ...ruleIssues(state, month, candidate, others)];
  if (issues.length) throw new Error([...new Set(issues)].join('. '));
  return [...config.assignments.filter(a => a !== source), candidate];
}

export function moveTargets(state, month, sourceKey) {
  const source = state.months[month]?.assignments.find(a => slotKey(a) === sourceKey);
  if (!source) return [];
  return monthDates(month).flatMap(date => [0, 1].flatMap(seat => {
    const target = { date, kind: source.kind, seat };
    try { movedAssignments(state, month, sourceKey, target); return [target]; }
    catch { return []; }
  }));
}

// Every persisted field is explicitly selected and validated. Names never enter this model.
export function anonymousState(input) {
  const fail = () => { throw new Error('El format de la còpia no és vàlid o no és compatible. S’han conservat les dades existents.'); };
  const integer = (v, min, max) => Number.isInteger(v) && v >= min && v <= max;
  const dateOK = d => typeof d === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(d) && !Number.isNaN(Date.parse(d)) && new Date(`${d}T12:00:00Z`).toISOString().slice(0, 10) === d;
  const monthOK = m => /^\d{4}-(0[1-9]|1[0-2])$/.test(m) && Number(m.slice(0, 4)) >= 1900 && Number(m.slice(0, 4)) <= 2200;
  if (!input || input.version !== 1 || !Array.isArray(input.participants) || input.participants.length > 500 || !input.months || typeof input.months !== 'object' || Array.isArray(input.months)) fail();
  // Custom pacts: anonymous limits only; their names live in backups (`pactNames`).
  const pactIds = new Set();
  const capOK = (v, max) => v === null || integer(v, 0, max);
  if (input.pacts !== undefined && (!Array.isArray(input.pacts) || input.pacts.length > MAX_PACTS)) fail();
  const pacts = (input.pacts ?? []).map(t => {
    if (!t || !UUID.test(t.id) || pactIds.has(t.id) || !capOK(t.ordinary, 31) || !capOK(t.holidayHours, 744) ||
      !Array.isArray(t.perWeekday) || t.perWeekday.length !== 7 || t.perWeekday.some(v => !capOK(v, 5)) ||
      typeof t.sundaysOnly !== 'boolean' || !integer(t.yearlyHours, 0, 1000) || typeof t.fridayRule !== 'boolean') fail();
    pactIds.add(t.id);
    return { id: t.id, ordinary: t.ordinary, holidayHours: t.holidayHours, perWeekday: [...t.perWeekday], sundaysOnly: t.sundaysOnly, yearlyHours: t.yearlyHours, fridayRule: t.fridayRule };
  });
  const ids = new Set(), codes = new Set();
  const participants = input.participants.map(p => {
    if (!p || !UUID.test(p.id) || ids.has(p.id) || !integer(p.code, 1, 1000000) || codes.has(p.code) || !Array.isArray(p.allowedKinds) || p.allowedKinds.some(k => !KINDS.includes(k)) || !Array.isArray(p.blockedWeekdays) || p.blockedWeekdays.some(d => !integer(d, 0, 6)) || !Array.isArray(p.blockedDates) || p.blockedDates.some(d => !dateOK(d))) fail();
    // Linia and agreement are mandatory choices without defaults; absent or null means unset.
    if ((p.linia ?? null) !== null && !LINIES.includes(p.linia)) fail();
    // A built-in key or a custom pact id; an id of a pact that no longer exists leaves it unset.
    if ((p.agreement ?? null) !== null && !AGREEMENTS.includes(p.agreement) && !UUID.test(p.agreement)) fail();
    ids.add(p.id); codes.add(p.code);
    const clean = { id: p.id, code: p.code, allowedKinds: exclusiveKinds(p.allowedKinds), blockedWeekdays: [...new Set(p.blockedWeekdays)], blockedDates: [...new Set(p.blockedDates)] };
    if (p.linia != null) clean.linia = p.linia;
    if (AGREEMENTS.includes(p.agreement) || pactIds.has(p.agreement)) clean.agreement = p.agreement;
    if (p.extraDuties !== undefined) {
      if (!integer(p.extraDuties, 0, MAX_EXTRA_DUTIES)) fail();
      if (p.extraDuties > 0) clean.extraDuties = p.extraDuties;
    }
    if (p.blockedNthWeekdays !== undefined) {
      if (!Array.isArray(p.blockedNthWeekdays) || p.blockedNthWeekdays.length > 35 || p.blockedNthWeekdays.some(b => !b || !integer(b.weekday, 0, 6) || !integer(b.nth, 1, 5))) fail();
      const blocks = normalizeNthBlocks(p.blockedNthWeekdays);
      if (blocks.length) clean.blockedNthWeekdays = blocks;
    }
    return clean;
  });
  const months = {};
  if (Object.keys(input.months).length > 1000) fail();
  for (const [month, config] of Object.entries(input.months)) {
    if (!monthOK(month) || !config || !Array.isArray(config.holidays) || config.holidays.some(d => !dateOK(d) || !d.startsWith(month)) || !Array.isArray(config.assignments) || config.assignments.length > 124) fail();
    const keys = new Set(), peopleDates = new Set();
    const assignments = config.assignments.map(a => {
      if (!a || !dateOK(a.date) || !a.date.startsWith(month) || !KINDS.includes(a.kind) || ![0, 1].includes(a.seat) || !ids.has(a.participantId) || typeof a.fixed !== 'boolean' || typeof a.override !== 'boolean' || (a.manual !== undefined && typeof a.manual !== 'boolean')) fail();
      const key = slotKey(a), personDate = `${a.participantId}/${a.date}`;
      if (keys.has(key) || peopleDates.has(personDate)) fail();
      keys.add(key); peopleDates.add(personDate);
      const clean = { date: a.date, kind: a.kind, seat: a.seat, participantId: a.participantId, fixed: a.fixed, override: a.override };
      // Hand-made duties survive "keep" generation; the flag is stored only when true.
      if (a.manual === true) clean.manual = true;
      return clean;
    });
    // Older backups may carry a monthly holidayMode. It is intentionally dropped:
    // the assignments themselves now describe the coverage of each holiday.
    months[month] = { holidays: [...new Set(config.holidays)], assignments };
    if (config.cityId !== undefined) {
      if (!cityById(config.cityId)) fail();
      months[month].cityId = config.cityId;
    }
  }
  const maxCode = Math.max(0, ...participants.map(p => p.code));
  if (!integer(input.nextCode, maxCode + 1, 1000001)) fail();
  const result = { version: 1, nextCode: input.nextCode, participants, months };
  if (pacts.length) result.pacts = pacts;
  if (input.cityId !== undefined) {
    if (!cityById(input.cityId)) fail();
    result.cityId = input.cityId;
  }
  return result;
}
// Visiting a month creates an empty entry; saving those would grow storage without bound
// and eventually exceed the import limit. Empty months carry no scheduling data, so only
// the displayed month (`keepMonth`) is kept when empty.
export function serialize(state, keepMonth = null) {
  const clean = anonymousState(state);
  for (const [m, config] of Object.entries(clean.months))
    if (m !== keepMonth && !config.holidays.length && !config.assignments.length) delete clean.months[m];
  return JSON.stringify(clean, null, 2);
}
// Storage format only: always anonymous. Any names in the input are discarded by the allowlist.
export function parseBackup(text) { try { return anonymousState(JSON.parse(text)); } catch { throw new Error('El format de la còpia no és vàlid o no és compatible. S’han conservat les dades existents.'); } }

export const NAME_MAX = 80;
// Backup files the user exports carry names; browser storage never does (see `serialize`).
// `names` is a Map or object of participantId -> name; `suggestions` is a saved snapshot that
// importers ignore and recompute.
// `pactNames` is a Map or object of custom pact id -> name, exported like participant names.
const cleanNames = (names, ids) => Object.fromEntries((names instanceof Map ? [...names] : Object.entries(names ?? {}))
  .filter(([id, name]) => ids.has(id) && typeof name === 'string' && name.trim())
  .map(([id, name]) => [id, name.trim().slice(0, NAME_MAX)]));
export function serializeBackup(state, names, keepMonth = null, suggestions = [], pactNames = {}) {
  const clean = JSON.parse(serialize(state, keepMonth));
  const ids = new Set(clean.participants.map(p => p.id));
  clean.names = cleanNames(names, ids);
  if (clean.pacts) clean.pactNames = cleanNames(pactNames, new Set(clean.pacts.map(t => t.id)));
  clean.suggestions = suggestions.filter(s => s && typeof s.date === 'string' && Array.isArray(s.candidates)).map(s => ({
    date: s.date, kind: s.kind, seat: s.seat,
    candidates: s.candidates.map(c => typeof c === 'string' ? { participantId: c } : c).filter(c => ids.has(c?.participantId))
      .map(c => ({ participantId: c.participantId, name: clean.names[c.participantId] ?? null, kind: KINDS.includes(c.kind) ? c.kind : null, remaining: Number.isInteger(c.remaining) ? c.remaining : null })),
  }));
  return JSON.stringify(clean, null, 2);
}
// Returns the anonymous state plus a validated name map. Saved suggestions are dropped:
// they are derived data and are recomputed from the imported schedule.
export function parseBackupFile(text) {
  const fail = () => { throw new Error('El format de la còpia no és vàlid o no és compatible. S’han conservat les dades existents.'); };
  let input;
  try { input = JSON.parse(text); } catch { fail(); }
  const state = anonymousState(input);
  const ids = new Set(state.participants.map(p => p.id));
  const readNames = (map, known) => {
    const result = new Map();
    if (map === undefined) return result;
    if (!map || typeof map !== 'object' || Array.isArray(map)) fail();
    for (const [id, name] of Object.entries(map)) {
      if (!known.has(id) || typeof name !== 'string') fail();
      if (name.trim()) result.set(id, name.trim().slice(0, NAME_MAX));
    }
    return result;
  };
  const names = readNames(input.names, ids);
  const pactNames = readNames(input.pactNames, new Set((state.pacts ?? []).map(t => t.id)));
  return { state, names, pactNames };
}

// For each holiday place still missing coverage that no participant can take within the normal
// monthly limits, list Pacte intern participants who could take
// it only by drawing on their yearly extra hours, with no other rule or structural conflict.
// A place missing both halves is offered as a 24-hour duty or either half, per permission.
// Candidates are ordered by remaining yearly hours, most first. Pure and anonymous.
export function poolSuggestions(state, month) {
  const config = state.months[month];
  if (!config) return [];
  const year = month.slice(0, 4);
  const assignments = config.assignments;
  const others = nearbyAssignments(state, month);
  // Pacte intern and any custom pact with yearly extra holiday hours.
  const pacte = state.participants.filter(p => agreementLimits(state, p)?.yearlyHours > 0);
  const result = [];
  // Weekends always count as holiday work; a weekday holiday draws on a yearly pool only for a
  // custom pact (for Pacte intern it counts as a weekday date), so it is listed only then.
  const poolDate = d => holiday(d, config) && ([0, 6].includes(weekday(d)) || pacte.some(p => limitHoliday(state, p, d, config)));
  for (const date of monthDates(month).filter(poolDate)) {
    for (const seat of [0, 1]) {
      const held = assignments.filter(a => a.date === date && a.seat === seat);
      const missing = ['day', 'night'].filter(half => !held.some(a => a.kind === '24' || a.kind === half));
      if (!missing.length) continue;
      const kinds = missing.length === 2 ? ['24', 'day', 'night'] : missing;
      // Suggest only when nobody can take the place within the normal monthly limits.
      const fillable = state.participants.some(p => kinds.some(kind => {
        const a = { date, kind, seat, participantId: p.id, fixed: false, override: false };
        return !structuralIssues(state, month, a, others).length && !ruleIssues(state, month, a, others, { usePool: false }).length;
      }));
      if (fillable) continue;
      const candidates = [];
      for (const p of pacte) {
        const kind = kinds.find(kind => {
          const a = { date, kind, seat, participantId: p.id, fixed: false, override: false };
          if (structuralIssues(state, month, a, others).length || ruleIssues(state, month, a, others).length) return false;
          // Only suggest what genuinely needs the yearly pool; anything else the generator can place.
          return ruleIssues(state, month, a, others, { usePool: false }).includes('Límit mensual de festius superat');
        });
        if (kind) candidates.push({ participantId: p.id, kind, remaining: poolRemaining(state, p.id, year) });
      }
      candidates.sort((a, b) => b.remaining - a.remaining || state.participants.findIndex(p => p.id === a.participantId) - state.participants.findIndex(p => p.id === b.participantId));
      result.push({ date, seat, kind: missing.length === 2 ? '24' : missing[0], candidates });
    }
  }
  return result;
}

export const incompleteParticipants = state => state.participants.filter(p => !LINIES.includes(p.linia) || !agreementLimits(state, p));
export const INCOMPLETE_MESSAGE = 'Tria la línia i l’acord de tots els participants abans de generar el mes.';

// Greedy restarts with repair. Every candidate is validated; time exhaustion is not an infeasibility proof.
export function generate(state, month, { timeMs = 10000, random = Math.random, onProgress = () => {}, now = () => performance.now(), keepManual = true } = {}) {
  // Linia and agreement have no defaults, so an incomplete team cannot be scheduled.
  const incomplete = incompleteParticipants(state);
  if (incomplete.length) throw new Error(`${INCOMPLETE_MESSAGE} Falten: ${incomplete.map(participantCode).join(', ')}.`);
  const config = state.months[month];
  const dates = monthDates(month);
  const requiredHours = dates.length * 48;
  // A holiday has four half-day coverage units. A 24-hour duty can satisfy two
  // units on one place; day/night duties can satisfy those units independently.
  const units = dates.flatMap(date => [0, 1].flatMap(seat => (holiday(date, config) ? ['day', 'night'] : ['24']).map(kind => ({ date, kind, seat }))));
  const covers = (a, unit) => a.date === unit.date && a.seat === unit.seat && (a.kind === '24' || a.kind === unit.kind);
  const hours = assignments => assignments.reduce((sum, a) => sum + HOURS[a.kind], 0);
  const outside = nearbyAssignments(state, month).filter(a => !a.date.startsWith(month));
  // Hand-made duties (including accepted exceptions) are kept as they are; only those that
  // structurally conflict with adjacent months or with each other are dropped.
  const kept = [];
  let dropped = 0;
  for (const a of keepManual ? (config?.assignments ?? []).filter(a => a.manual) : []) {
    if (structuralIssues(state, month, a, [...outside, ...kept]).length) dropped++;
    else kept.push({ ...a });
  }
  const proposal = (assignments, iterations) => ({ assignments, iterations, coveredHours: hours(assignments), requiredHours, complete: hours(assignments) === requiredHours, kept: kept.length, dropped });
  // Balance over the quarter, only between people on the same agreement: the other saved months
  // of the quarter are counted once; this month's duties are added per proposal.
  const groups = agreementGroups(state), people = new Map(state.participants.map(p => [p.id, p]));
  const base = quarterTotals(state, month, []);
  const ownConfig = config ?? { ...newMonth(), cityId: state.cityId };
  const quarter = assignments => {
    const t = Object.fromEntries(Object.entries(base).map(([id, v]) => [id, { ...v }]));
    for (const a of assignments) addQuarterDuty(state, t, people, a, ownConfig);
    return t;
  };
  const groupMeans = t => {
    const means = {};
    for (const ids of groups.values()) {
      const mean = key => ids.reduce((sum, id) => sum + t[id][key], 0) / ids.length;
      const m = { hours: mean('hours'), holidays: mean('holidays'), weekends: mean('weekends'), fridays: mean('fridays') };
      for (const id of ids) means[id] = m;
    }
    return means;
  };
  const score = assignments => {
    const t = quarter(assignments);
    return [-hours(assignments), groupSpread(groups, t, 'hours'), groupSpread(groups, t, 'holidays') + groupSpread(groups, t, 'weekends'), groupSpread(groups, t, 'fridays')];
  };
  const better = (a, b) => { for (let i = 0; i < a.length; i++) { if (a[i] !== b[i]) return a[i] < b[i]; } return false; };
  // Removing duties can unbalance someone's day/night alternation (the only rule that removal can
  // break), so a partial repair also drops their latest generated duties of the surplus kind.
  // Kept hand-made duties are never dropped.
  const rebalance = assignments => {
    for (const p of state.participants) {
      const kinds = exclusiveKinds(p.allowedKinds);
      if (!kinds.includes('day') || !kinds.includes('night')) continue;
      const count = kind => assignments.filter(a => a.participantId === p.id && a.kind === kind).length;
      let surplus = count('day') - count('night');
      while (Math.abs(surplus) > 1) {
        const kind = surplus > 0 ? 'day' : 'night';
        const index = assignments.findLastIndex(a => a.participantId === p.id && a.kind === kind && !kept.includes(a));
        if (index < 0) break;
        assignments.splice(index, 1);
        surplus += surplus > 0 ? -1 : 1;
      }
    }
    return assignments;
  };
  // Every run starts from the kept hand-made duties only. Legacy fixed flags never pin duties.
  let best = [...kept];
  let bestScore = score(best), iterations = 0;
  const start = now();
  onProgress(proposal(best, iterations));
  do {
    // Alternate full restarts with partial repairs of the best proposal; kept duties always stay.
    const assignments = iterations % 3 === 0 ? [...kept] : rebalance(best.filter(a => kept.includes(a) || random() > 0.25));
    let remaining = units.filter(unit => !assignments.some(a => covers(a, unit)));
    while (remaining.length) {
      let choice, candidates, choiceIndex;
      const others = [...outside, ...assignments];
      // Minimum remaining values: fill the most constrained seats first.
      for (let i = 0; i < remaining.length; i++) {
        const unit = remaining[i];
        const kinds = unit.kind === '24' ? ['24'] : ['24', unit.kind];
        const eligible = kinds.flatMap(kind => state.participants.flatMap(p => {
          const a = { date: unit.date, seat: unit.seat, kind, participantId: p.id, fixed: false, override: false };
          if (structuralIssues(state, month, a, others).length || ruleIssues(state, month, a, others, { usePool: false }).length) return [];
          // Tag duties that only fit thanks to the person's monthly extras; they rank last.
          return [p.extraDuties && ruleIssues(state, month, a, others, { usePool: false, useExtras: false }).length ? { ...a, usesExtra: true } : a];
        }));
        if (!candidates || eligible.length < candidates.length || (eligible.length === candidates.length && random() < 0.2)) { choice = unit; candidates = eligible; choiceIndex = i; }
        if (!eligible.length) break;
      }
      remaining.splice(choiceIndex, 1);
      if (candidates.length) {
        const t = quarter(assignments), means = groupMeans(t);
        const isHoliday = holiday(choice.date, ownConfig), isWeekend = [0, 6].includes(weekday(choice.date)), isFriday = fridayLike(state, choice.date, ownConfig);
        // Prefer whoever is furthest below their agreement group's quarter average. Extra duties
        // are a last resort: any candidate within the normal limits ranks first.
        const ranked = candidates.map(a => {
          const q = t[a.participantId], m = means[a.participantId];
          const behind = (q.hours - m.hours) + (isHoliday ? (q.holidays - m.holidays) * 3 : 0) + (isWeekend ? (q.weekends - m.weekends) * 3 : 0) + (isFriday ? (q.fridays - m.fridays) * 3 : 0);
          return { assignment: a, rank: (a.usesExtra ? 1e6 : 0) + behind + random() * 30 - (a.kind === '24' ? 6 : 0) };
        }).sort((a, b) => a.rank - b.rank);
        const { usesExtra, ...picked } = ranked[0].assignment;
        ranked[0].assignment = picked;
        assignments.push(picked);
        remaining = remaining.filter(unit => !covers(ranked[0].assignment, unit));
      }
      if (now() - start >= timeMs) break;
    }
    const nextScore = score(assignments);
    if (better(nextScore, bestScore)) { best = assignments; bestScore = nextScore; onProgress(proposal(best, iterations)); }
    iterations++;
  } while (now() - start < timeMs);
  return proposal(best.sort((a, b) => slotKey(a).localeCompare(slotKey(b))), iterations);
}
