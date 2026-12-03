import { STORAGE_KEY, WEEKDAYS, HOURS, pad, todayMonth, emptyState, newMonth, monthDates, weekday, shiftMonth, holiday, slotsForDate, slotsForMonth, slotKey, participantCode, totals, nearbyAssignments, ruleIssues, structuralIssues, audit, serialize, parseBackup, serializeBackup, parseBackupFile, anonymousState,
  coverageStatus, movedAssignments, moveTargets, exclusiveKinds, holidayDutyLimit, incompleteParticipants, INCOMPLETE_MESSAGE, LINIES, AGREEMENTS, poolSuggestions, poolRemaining, poolUsed, limitHoliday, MONTHLY_HOLIDAY_HOURS, normalizeNthBlocks, ORDINALS, monthlyExcess, MAX_EXTRA_DUTIES, agreementLimits, emptyPactLimits, BUILT_IN_LIMITS, MAX_PACTS, holidayEve, countedWeekday, quarterTotals, quarterMonths, agreementGroups } from './core.mjs?v=3d11f0f4854c';
import { CITIES, cityById, findCity, cityYearAvailable, generalYearAvailable, localDatesFor, OFFICIAL_YEARS, holidayDetails } from './holidays.mjs?v=ccb093538e6b';
const yearsText = () => OFFICIAL_YEARS.length > 1 ? `${OFFICIAL_YEARS.slice(0, -1).join(', ')} i ${OFFICIAL_YEARS.at(-1)}` : OFFICIAL_YEARS[0];
// Missing official data for the selected municipality and year, as one Catalan sentence (or '').
function holidayDataGap(cityId, year) {
  const city = cityById(cityId);
  if (!city || cityYearAvailable(cityId, year)) return '';
  if (!generalYearAvailable(cityId, year)) return `Les dates oficials de festius del ${year} no estan disponibles a les dades incloses. Marca els festius manualment; no es copien dates d’altres anys.`;
  return `Les festes locals de ${city.name} del ${year} encara no s’han publicat a les dades incloses; les festes generals de Catalunya sí que hi són. Marca les festes locals manualment quan l’ajuntament les fixi.`;
}

const SEARCH_MS = 10000; // Generation budget; the status text is derived from it.
const WORKER_VERSION = 'dd40564e0ca2'; // First 12 SHA-256 characters of scheduler.worker.mjs.

const $ = selector => document.querySelector(selector);
const escape = value => String(value).replace(/[&<>"']/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
const names = new Map(); // Only exported backup files and printed PDFs may contain names: never storage, worker messages, or URLs.
const AGREEMENT_LABELS = { tercer: 'Tercer acord', pacte: 'Pacte intern', acord50: 'Acord 50' };
// Custom pact names are session-only, like participant names; exported only in backups.
const pactNames = new Map();
const pactLabel = id => { const i = (state.pacts ?? []).findIndex(t => t.id === id); return i < 0 ? 'Pacte desconegut' : pactNames.get(id)?.trim() || `Pacte ${i + 1}`; };
const agreementLabel = agreement => AGREEMENT_LABELS[agreement] ?? pactLabel(agreement);
const contractComplete = p => LINIES.includes(p.linia) && Boolean(agreementLimits(state, p));
const contractLabel = p => contractComplete(p) ? `Línia ${p.linia} · ${agreementLabel(p.agreement)}` : 'Falta línia o acord';
const extrasValid = draft => /^\d{1,2}$/.test(String(draft.extraDuties).trim()) && Number(draft.extraDuties) <= MAX_EXTRA_DUTIES;
const kindLabel = kind => ({ '24': '24 hores', day: 'Dia · 12 hores', night: 'Nit · 12 hores' }[kind]);
const shortKind = kind => ({ '24': '24h', day: 'Dia', night: 'Nit' }[kind]);
const timeLabel = kind => ({ '24': '09:00–09:00 +1', day: '09:00–21:00', night: '21:00–09:00 +1' }[kind]);
const splitChoices = new Set(); // Temporary choices for editing an otherwise empty holiday place.
const monthTitle = month => new Date(`${month}-01T12:00:00Z`).toLocaleDateString('ca-ES', { month: 'long', year: 'numeric', timeZone: 'UTC' });
const dateTitle = date => new Date(`${date}T12:00:00Z`).toLocaleDateString('ca-ES', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });
let state = emptyState(), month = todayMonth(), selectedId = null, openDate = null;
let storageBlocked = false, worker = null, latestProposal = null, searchBaseline = 0;
let migratedShiftPermissions = false;
let moving = null, pointer = null, suppressClickUntil = 0;
let selectedAssignmentKey = null;
let calendarParticipantId = null; // View-only; never persist this filter or session names.
let participantDraft = null, participantDirty = false;
let setupStep = null, setupSubmitting = false, setupReviewPending = false, saveFailed = false;
let setupCount = 0, setupCreatedIds = [], setupPeople = [], setupPersonIndex = 0;
const assignmentDrafts = new Map(); // Anonymous pending selections for the open date only.

function notify(message, error = false) {
  $('#message').textContent = message;
  $('#message').classList.toggle('error', error);
  $('#message').hidden = false;
  if ($('#setup-dialog').open) { $('#setup-error').textContent = message; $('#setup-error').hidden = false; }
}
// Participants whose saved shift permissions mix 24 hours with 12-hour kinds (normalized on load).
function mixedPermissionCount(text) {
  try {
    const people = JSON.parse(text)?.participants;
    return Array.isArray(people) ? people.filter(p => Array.isArray(p?.allowedKinds) && p.allowedKinds.includes('24') && p.allowedKinds.some(kind => kind !== '24')).length : 0;
  } catch { return 0; }
}
try {
  const saved = localStorage.getItem(STORAGE_KEY);
  if (saved) {
    state = parseBackup(saved);
    const mixed = mixedPermissionCount(saved);
    if (mixed) {
      migratedShiftPermissions = true;
      notify(`${mixed} participant(s) amb permisos de torn mixtos ara tenen guàrdies de 24 hores per defecte. Si cal, tria guàrdies de dia/nit de 12 hores als seus paràmetres. S’han conservat les assignacions existents; revisa els avisos de permisos.`);
    }
  }
} catch {
  storageBlocked = true;
  notify('No s’han pogut llegir les dades desades. No s’han sobreescrit. Exporta aquesta sessió com a còpia o importa una còpia vàlida per tornar a desar.', true);
}
function ensureMonth() {
  state.months[month] ??= newMonth();
  if (state.cityId) state.months[month].cityId = state.cityId;
}
function renderCity() {
  const city = cityById(state.cityId);
  $('#city-input').value = city?.label ?? '';
  $('#city-highlight').textContent = city ? `${city.name} · Catalunya` : 'Cap municipi seleccionat';
  $('#city-highlight').classList.toggle('selected', Boolean(city));
  $('#clear-city').disabled = !city;
  const available = city && cityYearAvailable(city.id, month.slice(0, 4));
  $('#city-status').classList.toggle('unavailable', Boolean(city && !available));
  if (!city) $('#city-status').textContent = `Tria un municipi de la llista per marcar les festes locals i oficials. Dades oficials disponibles per al ${yearsText()} (el ${OFFICIAL_YEARS.at(-1)}, festes locals només dels municipis que ja les han publicat); els caps de setmana i les dates manuals funcionen tots els anys.`;
  else if (!available) $('#city-status').textContent = holidayDataGap(city.id, month.slice(0, 4));
  else {
    const count = localDatesFor(city.id, month.slice(0, 4)).length;
    $('#city-status').textContent = `Dades oficials del ${month.slice(0, 4)}: ${count} ${count === 1 ? 'festa local' : 'festes locals'} més les festes generals de Catalunya. ${count < 2 ? 'En aquestes dades només s’ha publicat una data municipal; verifica l’altra amb l’ajuntament.' : 'Les assignacions existents es conserven i es tornen a comprovar amb aquestes dates.'}`;
  }
}
function setCity(city) {
  if (city) state.cityId = city.id; else delete state.cityId;
  for (const config of Object.values(state.months)) {
    if (city) config.cityId = city.id; else delete config.cityId;
  }
  changed();
  notify(city ? `Municipi establert: ${city.name}. Els festius oficials ja s’apliquen a la planificació i a les comprovacions de càrrega. Revisa els avisos nous abans de tornar a generar.` : 'Municipi esborrat. S’han tret les festes locals i oficials; s’han mantingut els caps de setmana i els festius afegits manualment.');
}
function personLabel(id) {
  const p = state.participants.find(p => p.id === id);
  return names.get(id)?.trim() || (p ? `Participant ${p.code}` : 'Participant desconegut');
}
function save() {
  if (storageBlocked) { $('#save-status').textContent = 'No desat · desa una còpia'; return; }
  try {
    localStorage.setItem(STORAGE_KEY, serialize(state, month));
    saveFailed = false;
    $('#save-status').textContent = 'Dades anònimes desades';
  } catch {
    saveFailed = true;
    $('#save-status').textContent = 'No desat · desa una còpia';
    notify('L’emmagatzematge del navegador no està disponible o és ple. Desa una còpia abans de tancar aquesta pàgina.', true);
  }
}
function render() {
  ensureMonth();
  $('#month-title').textContent = monthTitle(month);
  $('#month-input').value = month;
  renderCity();
  renderParticipants(); renderEditor(); renderCalendar(); renderTotals(); renderIssues();
}
function renderParticipants() {
  $('#participant-count').textContent = state.participants.length;
  $('#participants').innerHTML = state.participants.length ? state.participants.map(p => `<button class="participant-button ${p.id === selectedId ? 'active' : ''}" data-person="${p.id}" aria-haspopup="dialog" aria-controls="participant-dialog"><span>${escape(personLabel(p.id))}</span><small>${participantCode(p)} · <span class="${contractComplete(p) ? '' : 'contract-missing'}">${escape(contractLabel(p))}</span></small></button>`).join('') : '<p class="empty-state">Comença pel teu equip.<br>Afegeix participants i després defineix-ne la disponibilitat.</p>';
}
function renderEditor() {
  const p = state.participants.find(p => p.id === selectedId);
  if (!p) { participantDraft = null; participantDirty = false; $('#participant-editor').innerHTML = ''; return; }
  $('#participant-title').textContent = `${participantCode(p)} · Paràmetres del participant`;
  if (!participantDraft || participantDraft.id !== p.id || participantDraft.month !== month) {
    participantDraft = { id: p.id, month, name: names.get(p.id) || '', linia: p.linia ?? null, agreement: p.agreement ?? null, allowedKinds: [...p.allowedKinds], blockedWeekdays: [...p.blockedWeekdays],
      blockedDates: [...p.blockedDates].sort(), pickerMonth: month, blockedNthWeekdays: (p.blockedNthWeekdays ?? []).map(b => ({ ...b })), extraDuties: String(p.extraDuties ?? 0) };
    participantDirty = false;
  }
  const guided = setupPeople.length > 0;
  $('#participant-setup-progress').hidden = !guided;
  $('#participant-setup-progress').textContent = guided ? `Participant ${setupPersonIndex + 1} de ${setupPeople.length}. Tria la línia i l’acord i confirma per continuar.` : '';
  const draft = participantDraft;
  const shiftChoice = kind => `<label class="checkbox-label"><input type="checkbox" data-kind="${kind}" ${draft.allowedKinds.includes(kind) ? 'checked' : ''} ${(kind === '24' ? draft.allowedKinds.some(k => k !== '24') : draft.allowedKinds.includes('24')) ? 'disabled' : ''}>${kindLabel(kind)}</label>`;
  $('#participant-editor').innerHTML = `<form class="participant-editor" id="participant-form">
    <h3>${participantCode(p)} · Disponibilitat</h3>
    <label>Nom · es desa només a les còpies que exportis<input id="person-name" type="text" maxlength="80" autocomplete="off" spellcheck="false" value="${escape(draft.name)}" placeholder="Participant ${p.code}"></label>
    <fieldset><legend>Tipus de torn permesos</legend><div class="shift-families" aria-describedby="shift-choice-hint"><div class="shift-family"><p class="shift-family-title">Guàrdia de 24 hores</p><div class="checkbox-list">${shiftChoice('24')}</div></div><div class="shift-family"><p class="shift-family-title">Guàrdies de 12 hores</p><div class="checkbox-list">${shiftChoice('day')}${shiftChoice('night')}</div></div></div><p class="muted" id="shift-choice-hint">Desmarca l’opció actual per canviar entre 24 h i 12 h. Es poden seleccionar dia i nit alhora. Les guàrdies de 12 hores només s’apliquen a festius i caps de setmana: els dies laborables tothom fa guàrdies de 24 hores. Límit mensual en festius: una guàrdia de 24 h o dues de 12 h en dies diferents. Qui té dia i nit seleccionats alterna les guàrdies de 12 h: cada mes, com a màxim una més d’un tipus que de l’altre.</p></fieldset>
    <fieldset class="contract-choices"><legend>Línia i acord · obligatori</legend><div class="shift-families"><div class="shift-family"><p class="shift-family-title">Línia</p><div class="checkbox-list">${LINIES.map(l => `<label class="checkbox-label"><input type="radio" name="linia" data-linia="${l}" ${draft.linia === l ? 'checked' : ''}>Línia ${l}</label>`).join('')}</div></div><div class="shift-family"><p class="shift-family-title">Acord</p><div class="checkbox-list">${[...AGREEMENTS, ...(state.pacts ?? []).map(t => t.id)].map(a => `<label class="checkbox-label"><input type="radio" name="agreement" data-agreement="${a}" ${draft.agreement === a ? 'checked' : ''}>${escape(agreementLabel(a))}</label>`).join('')}</div></div></div><p class="muted">La línia B només pot coincidir amb persones de la línia A. Tercer acord: 3 dies laborables i 24 h de festius al mes. Pacte intern: igual, amb 48 h extra de festius a l’any si cal. Acord 50: 2 dies laborables i 24 h de festius al mes, en cap de setmana només en diumenge. En aquests tres acords, un festiu entre setmana compta com a dia laborable. Els pactes personalitzats tenen els límits definits a «Pactes personalitzats» i hi compten tots els festius.</p><button type="button" class="small" id="participant-pacts" aria-haspopup="dialog" aria-controls="pact-dialog">Crea o edita pactes personalitzats</button></fieldset>
    <label class="extra-duties">Guàrdies extra al mes · qualsevol tipus<input id="extra-duties" type="number" inputmode="numeric" min="0" max="${MAX_EXTRA_DUTIES}" step="1" value="${escape(draft.extraDuties)}" aria-describedby="extra-duties-hint"><small id="extra-duties-hint" class="muted">Guàrdies que pot fer cada mes per sobre dels límits del seu acord (laborables o festius, de 24 h o de 12 h). Les altres normes es mantenen. La generació automàtica només les fa servir si ningú més pot cobrir la plaça. De 0 a ${MAX_EXTRA_DUTIES}.</small></label>
    <fieldset><legend>Dies de la setmana bloquejats · cada mes</legend><div class="checkbox-list weekday-choices">${[1, 2, 3, 4, 5, 6, 0].map(d => `<label class="checkbox-label"><input type="checkbox" data-weekday="${d}" ${draft.blockedWeekdays.includes(d) ? 'checked' : ''}>${WEEKDAYS[d]}</label>`).join('')}</div></fieldset>
    <fieldset class="nth-weekdays"><legend>Setmanes concretes del mes · cada mes</legend><p class="muted">Bloqueja només algunes setmanes d’un dia, per exemple el 2n, 3r i 4t dimarts de cada mes.</p><div class="nth-grid" role="group" aria-label="Setmanes concretes bloquejades"><span aria-hidden="true"></span>${[1, 2, 3, 4, 5].map(n => `<span class="nth-head" aria-hidden="true">${ORDINALS[n]}</span>`).join('')}${[1, 2, 3, 4, 5, 6, 0].map(d => `<span class="nth-day">${WEEKDAYS[d]}</span>${[1, 2, 3, 4, 5].map(n => `<label class="nth-cell"><input type="checkbox" data-nth-weekday="${d}" data-nth="${n}" ${draft.blockedNthWeekdays.some(b => b.weekday === d && b.nth === n) ? 'checked' : ''} aria-label="${ORDINALS[n]} ${WEEKDAYS[d].toLowerCase()} de cada mes"></label>`).join('')}`).join('')}</div></fieldset>
    ${blockedDatePicker(draft)}
    <p id="participant-edit-status" class="muted" role="status">${participantDirty ? 'Canvis sense confirmar. Confirma’ls per aplicar-los.' : (contractComplete(draft) ? 'Els canvis només s’apliquen després de confirmar-los. Els noms no es desen al navegador.' : 'Tria la línia i l’acord abans de confirmar.')}</p>
    <div class="participant-edit-actions"><button type="submit" class="primary" id="confirm-participant" ${(participantDirty || guided) && contractComplete(draft) ? '' : 'disabled'}>${guided ? 'Confirma i continua' : 'Confirma els canvis del participant'}</button><button type="button" id="cancel-participant" ${guided ? 'hidden' : ''}>Cancel·la els canvis</button></div>
    <button type="button" class="danger remove-person" id="remove-person" ${guided ? 'hidden' : ''}>Elimina el participant</button>
  </form>`;
}

const PICKER_MIN = '1900-01', PICKER_MAX = '2200-12';
function blockedDateCount(draft) {
  const shown = draft.blockedDates.filter(d => d.startsWith(draft.pickerMonth)).length;
  const upcoming = draft.blockedDates.filter(d => d >= currentToday()).length;
  return `${shown} ${shown === 1 ? 'data bloquejada' : 'dates bloquejades'} aquest mes · ${upcoming} a partir d’avui en total`;
}
function blockedDatePicker(draft) {
  const shownMonth = draft.pickerMonth, dates = monthDates(shownMonth), selected = new Set(draft.blockedDates);
  const offset = (weekday(dates[0]) + 6) % 7;
  const first = draft.blockedDates.find(d => d.startsWith(shownMonth)) ?? dates[0];
  return `<fieldset class="blocked-date-picker"><legend>Dates bloquejades · qualsevol mes</legend><div class="picker-nav"><button type="button" class="small" data-picker-nav="-1" aria-label="Mes anterior" ${shownMonth <= PICKER_MIN ? 'disabled' : ''}>‹</button><strong id="picker-month" aria-live="polite">${escape(monthTitle(shownMonth))}</strong><button type="button" class="small" data-picker-nav="1" aria-label="Mes següent" ${shownMonth >= PICKER_MAX ? 'disabled' : ''}>›</button></div><div class="blocked-date-weekdays" aria-hidden="true">${['Dl', 'Dt', 'Dc', 'Dj', 'Dv', 'Ds', 'Dg'].map(d => `<span>${d}</span>`).join('')}</div><div class="blocked-date-grid" role="group" aria-label="Tria les dates bloquejades de ${escape(monthTitle(shownMonth))}">${'<span aria-hidden="true"></span>'.repeat(offset)}${dates.map(date => `<button type="button" class="blocked-date ${selected.has(date) ? 'selected' : ''} ${[0, 6].includes(weekday(date)) ? 'weekend' : ''}" data-block-date="${date}" aria-pressed="${selected.has(date)}" aria-label="${escape(dateTitle(date))}, ${selected.has(date) ? 'bloquejada' : 'no seleccionada'}" tabindex="${date === first ? 0 : -1}">${Number(date.slice(-2))}</button>`).join('')}</div><p class="muted" id="blocked-date-count">${blockedDateCount(draft)}</p><p id="blocked-hint" class="muted">Fes servir les fletxes per anar a qualsevol mes i any. Selecciona les dates per bloquejar-les i torna-les a seleccionar per desbloquejar-les. Res no s’aplica fins que confirmes el participant.</p></fieldset>`;
}

function discardParticipantDraft() {
  if (participantDirty && !confirm('Vols descartar els canvis sense confirmar del participant? Confirma’ls primer per conservar-los.')) {
    $('#confirm-participant').focus(); return false;
  }
  participantDraft = null; participantDirty = false; return true;
}
function currentToday() { const d = new Date(); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`; }
function renderCalendar(proposal = null) {
  if (!state.participants.some(p => p.id === calendarParticipantId)) calendarParticipantId = null;
  const individual = Boolean(calendarParticipantId);
  $('#participant-view').innerHTML = '<option value="">Tots els participants</option>' + state.participants.map(p => `<option value="${p.id}">${escape(personLabel(p.id))} · ${participantCode(p)}</option>`).join('');
  $('#participant-view').value = calendarParticipantId ?? '';
  const config = proposal ? { ...state.months[month], assignments: proposal } : state.months[month];
  const view = { ...state, months: { ...state.months, [month]: config } };
  const issues = audit(view, month);
  const issueKeys = new Set(issues.map(i => slotKey(i.assignment)));
  const dates = monthDates(month), offset = (weekday(dates[0]) + 6) % 7;
  const targets = moving ? moveTargets(state, month, moving.key) : [];
  const targetKeys = new Set(targets.map(slotKey));
  const cells = Array.from({ length: offset }, () => '<div class="empty-cell" aria-hidden="true"></div>');
  const suggestions = proposal || individual ? [] : poolSuggestions(state, month);
  for (const date of dates) {
    const dateSuggestions = suggestions.filter(s => s.date === date);
    const holidayInfo = holidayDetails(date, config);
    const holidayBadge = holidayInfo.label && holidayInfo.label !== 'Cap de setmana' ? `<span class="holiday-tag ${holidayInfo.local ? 'local' : holidayInfo.general ? 'public' : 'other'}">${escape(holidayInfo.label)}</span>` : '';
    const eve = holidayEve(state, date, config);
    const eveBadge = eve ? '<span class="holiday-tag eve">Vigília</span>' : '';
    const daySlots = slotsForDate(date, config).flatMap(s =>
      moving && s.kind === '24' && targets.some(t => t.date === date && t.seat === s.seat && t.kind !== '24')
        ? ['day', 'night'].map(kind => ({ ...s, kind })) : [s]);
    const assigned = config.assignments.filter(a => a.date === date);
    const visibleAssigned = assigned.filter(a => !individual || a.participantId === calendarParticipantId);
    const workday = individual && visibleAssigned.length > 0;
    const stale = visibleAssigned.filter(a => !daySlots.some(s => slotKey(s) === slotKey(a)));
    const lines = daySlots.map(s => {
      const a = assigned.find(a => slotKey(a) === slotKey(s));
      const key = slotKey(s), target = targetKeys.has(key);
      if (individual && !target && (!a || a.participantId !== calendarParticipantId)) return '';
      const content = `<span class="slot-kind">${shortKind(s.kind)}</span><span class="slot-name">${a ? escape(personLabel(a.participantId)) : target ? 'Mou aquí' : 'Sense cobrir'}</span>${a?.manual ? '<span class="manual-tag">manual</span>' : ''}`;
      const label = `${dateTitle(date)}, ${kindLabel(s.kind)}, plaça ${s.seat + 1}${a?.manual ? ', guàrdia manual' : ''}`;
      if (a) return `<button type="button" class="slot-line move-entry ${issueKeys.has(key) ? 'conflict' : ''} ${moving?.key === key ? 'move-source' : ''}" data-move="${key}" ${worker || moving ? 'disabled' : ''} aria-haspopup="dialog" aria-controls="assignment-dialog" aria-label="${escape(`Opcions de l’assignació: ${personLabel(a.participantId)}, ${label}`)}">${content}<span class="move-hint" aria-hidden="true">↔</span></button>`;
      if (target) return `<button type="button" class="slot-line pending drop-target" data-drop="${key}" aria-label="${escape(`Mou aquí: ${label}`)}">${content}</button>`;
      return `<span class="slot-line pending">${content}</span>`;
    }).join('');
    const dayCobert = daySlots.filter(s => assigned.some(a => slotKey(a) === slotKey(s))).length;
    const staleLines = stale.map(a => `<button type="button" class="slot-line move-entry conflict" data-move="${slotKey(a)}" ${worker || moving ? 'disabled' : ''} aria-haspopup="dialog" aria-controls="assignment-dialog" aria-label="${escape(`Opcions de l’assignació: ${personLabel(a.participantId)}, ${kindLabel(a.kind)} incompatible, ${dateTitle(date)}`)}"><span class="slot-kind">${shortKind(a.kind)}</span><span class="slot-name">${escape(personLabel(a.participantId))}</span><span class="move-hint" aria-hidden="true">↔</span></button>`).join('');
    const { missing: unfilled, overstaffed } = coverageStatus(date, assigned);
    cells.push(`<div class="day-cell ${holidayInfo.weekend ? 'weekend' : ''} ${holiday(date, config) ? 'holiday' : ''} ${holidayInfo.local ? 'local-holiday' : ''} ${holidayInfo.general ? 'public-holiday' : ''} ${individual ? `participant-day ${workday ? 'participant-workday' : ''}` : `${unfilled ? 'unfilled' : overstaffed ? '' : 'covered'} ${overstaffed ? 'overstaffed' : ''}`} ${date === currentToday() ? 'today' : ''}" data-date="${date}"><button type="button" class="date-row date-open" ${worker || moving ? 'disabled' : ''} aria-label="${escape(`Obre ${dateTitle(date)}`)}, ${escape(holidayInfo.name || 'dia laborable')}${eve ? ', vigília de festiu' : ''}, ${individual ? `${visibleAssigned.length} guàrdies de ${escape(personLabel(calendarParticipantId))}` : `${dayCobert} de ${daySlots.length} places cobertes${unfilled ? ', falta cobertura' : ''}${overstaffed ? ', excés de personal o cobertura solapada' : ''}`}${stale.length ? ', cal revisar assignacions incompatibles' : ''}"><span class="date-number">${Number(date.slice(-2))}</span><span class="date-mode">${individual ? workday ? 'De guàrdia' : 'Sense guàrdia' : unfilled ? 'Cal cobrir' : 'Cobert'}</span></button>${holidayBadge}${eveBadge}${!individual && overstaffed ? '<span class="coverage-warning">Excés de personal / cobertura solapada</span>' : ''}${dateSuggestions.length ? `<span class="pool-suggestion">${escape(suggestionText(dateSuggestions))}</span>` : ''}${lines}${stale.length ? `<span class="slot-line conflict">${stale.length} ${stale.length === 1 ? 'incompatible' : 'incompatibles'}</span>${staleLines}` : ''}</div>`);
  }
  while (cells.length % 7) cells.push('<div class="empty-cell" aria-hidden="true"></div>');
  $('#month-grid').innerHTML = cells.join('');
  $('#month-grid').classList.toggle('participant-view', individual);
  $('#coverage-legend').hidden = individual; $('#participant-view-legend').hidden = !individual;
  const duties = config.assignments.filter(a => a.participantId === calendarParticipantId);
  $('#participant-view-status').hidden = !individual;
  $('#participant-view-status').textContent = individual ? `${personLabel(calendarParticipantId)} · ${new Set(duties.map(a => a.date)).size} dies de guàrdia (${monthTitle(month)}). Només es mostren les guàrdies d’aquest participant.` : '';
  $('#move-controls').hidden = !moving;
  $('#move-status').textContent = moving ? `Movent una guàrdia (${kindLabel(moving.kind)}). Tria una plaça destacada. ${targets.length} places vàlides. Escape cancel·la.` : '';
  for (const id of ['previous', 'next', 'today', 'month-input', 'generate', 'apply-city', 'clear-city', 'city-input', 'restore', 'add-participant', 'open-pacts', 'print', 'participant-view']) {
    const el = $(`#${id}`);
    el.disabled = Boolean(worker || moving) || (id === 'clear-city' && !state.cityId);
  }
  for (const button of $('#participants').querySelectorAll('button')) button.disabled = Boolean(worker || moving);
}
// Agreement groups for quarter balancing, in agreement-choice order (built-ins, then custom pacts),
// with participants lacking an agreement last.
function balanceGroups() {
  const groups = agreementGroups(state), order = [...AGREEMENTS, ...(state.pacts ?? []).map(t => t.id)];
  const rank = key => key === '' ? Infinity : order.indexOf(key) < 0 ? order.length : order.indexOf(key);
  return [...groups.entries()].sort((a, b) => rank(a[0]) - rank(b[0]))
    .map(([key, ids]) => ({ key, label: key ? agreementLabel(key) : 'Sense acord', ids }));
}
const quarterTitle = () => { const [first, , last] = quarterMonths(month); return `${ORDINALS[Math.ceil(Number(first.slice(5)) / 3)]} trimestre (${monthTitle(first).split(' ')[0]}–${monthTitle(last).split(' ')[0]})`; };
// Quarter hour ranges per agreement group (assigned agreements only).
function quarterRanges() {
  const q = quarterTotals(state, month);
  return balanceGroups().filter(g => g.key).map(g => { const hours = g.ids.map(id => q[id].hours); return { label: g.label, min: Math.min(...hours), max: Math.max(...hours) }; });
}
function renderTotals() {
  const t = totals(state, month), q = quarterTotals(state, month);
  const ranges = quarterRanges();
  $('#balance-note').textContent = state.participants.length ? `${quarterTitle()}: ${ranges.map(r => `${r.label} ${r.min}–${r.max} h`).join(' · ') || 'cap acord triat'}` : 'Encara no hi ha participants';
  const assignments = state.months[month]?.assignments ?? [];
  const people = new Map(state.participants.map(p => [p.id, p]));
  $('#workloads').innerHTML = balanceGroups().map(g => `<tr class="group-row"><th scope="colgroup" colspan="6">${escape(g.label)}</th></tr>` + g.ids.map(id => people.get(id)).map(p => {
    // Red only for what neither the monthly extras nor (for Pacte intern) the yearly pool cover.
    const excess = monthlyExcess(state, p, month, assignments);
    const limits = agreementLimits(state, p) ?? BUILT_IN_LIMITS.tercer;
    const poolExhausted = limits.yearlyHours > 0 && poolUsed(state, p.id, month.slice(0, 4)) > limits.yearlyHours;
    const holidayOver = excess.holidayUncoveredHours > 0 && (!(limits.yearlyHours > 0) || poolExhausted);
    const extras = p.extraDuties ? `<br><small>Extra: ${excess.extrasUsed} / ${p.extraDuties} guàrdies</small>` : '';
    const own = assignments.filter(a => a.participantId === p.id);
    // Per-weekday caps of custom pacts, Monday first; red when extras do not cover the excess.
    const caps = [1, 2, 3, 4, 5, 6, 0].filter(d => limits.perWeekday[d] !== null).map(d =>
      `<span class="${excess.weekdaysUncovered.has(d) ? 'over-limit' : ''}">${['Dg', 'Dl', 'Dt', 'Dc', 'Dj', 'Dv', 'Ds'][d]} ${own.filter(a => countedWeekday(state, a.date, state.months[month]) === d).length}/${limits.perWeekday[d]}</span>`).join(' ');
    const cap = value => value === null ? '∞' : value;
    const holidayCount = limits.holidayHours === MONTHLY_HOLIDAY_HOURS ? ` / ${holidayDutyLimit(p)}` : '';
    return `<tr><td>${escape(personLabel(p.id))} <small class="muted">${participantCode(p)}</small>${extras}${caps ? `<br><small>${caps}</small>` : ''}</td><td><strong>${t[p.id].hours}</strong></td><td class="${holidayOver ? 'over-limit' : ''}">${t[p.id].holidays}${holidayCount}<br><small>${t[p.id].holidayHours} / ${cap(limits.holidayHours)}h</small>${limits.yearlyHours > 0 ? `<br><small>Extra anual: ${poolRemaining(state, p.id, month.slice(0, 4))} h disponibles</small>` : ''}</td><td class="${excess.ordinaryUncovered > 0 ? 'over-limit' : ''}">${t[p.id].ordinary} / ${cap(limits.ordinary)}</td><td>${t[p.id].weekends}</td><td><strong>${q[p.id].hours} h</strong><br><small>Festius ${q[p.id].holidays} · Cap de setmana ${q[p.id].weekends} · Dv/vigília ${q[p.id].fridays}</small></td></tr>`;
  }).join('')).join('') || '<tr><td colspan="6">Afegeix participants per veure la càrrega de treball.</td></tr>';
}
// Upper bound on the holiday hours the team can work in the month: agreement limits plus monthly
// extras, Sundays-only rules, shift permissions, blocked days and duty spacing. Dates that count as
// holiday work for the person's agreement use the holiday-hour allowance; weekday holidays that
// count as weekday dates (built-in agreements) use the weekday-date allowance. The yearly pool is
// left out because generation never uses it. A shortfall is certain; enough capacity is not a promise.
// Checked for every combination of Saturdays, Sundays and weekday holidays, so a group nobody can
// work (such as Saturdays for an all-Acord 50 team) is caught. Returns the first shortfall or null.
function holidayCapacity(config) {
  const dates = monthDates(month).filter(d => holiday(d, config));
  const groups = [['dissabtes', d => weekday(d) === 6], ['diumenges', d => weekday(d) === 0], ['festius entre setmana', d => ![0, 6].includes(weekday(d))]]
    .map(([label, test]) => ({ label, dates: dates.filter(test) })).filter(g => g.dates.length);
  // Most duties that fit on these dates with at least 3 days between start dates.
  const spaced = list => { let count = 0, last = -Infinity; for (const d of list) { const day = Number(d.slice(8)); if (day - last >= 3) { count++; last = day; } } return count; };
  const people = state.participants.flatMap(p => {
    const limits = agreementLimits(state, p), kinds = exclusiveKinds(p.allowedKinds);
    if (!limits || !kinds.length) return [];
    const free = d => !p.blockedDates.includes(d) && !p.blockedWeekdays.includes(weekday(d)) &&
      !p.blockedNthWeekdays?.some(b => b.weekday === weekday(d) && b.nth === Math.ceil(Number(d.slice(8)) / 7));
    const perDate = kinds.includes('24') ? 24 : 12, extras = p.extraDuties ?? 0;
    const holidayAllowance = limits.holidayHours === null ? Infinity : limits.holidayHours + extras * 24;
    const weekdayAllowance = limits.ordinary === null ? Infinity : (limits.ordinary + extras) * perDate;
    const counted = d => limitHoliday(state, p, d, config);
    // Sundays-only limits only dates that count as holiday work.
    const usable = d => free(d) && (!limits.sundaysOnly || !counted(d) || weekday(d) === 0);
    return [list => Math.min(holidayAllowance, spaced(list.filter(d => usable(d) && counted(d))) * perDate) +
      Math.min(weekdayAllowance, spaced(list.filter(d => usable(d) && !counted(d))) * perDate)];
  });
  // Largest combination first, so the broadest shortfall is the one reported.
  const subsets = Array.from({ length: (1 << groups.length) - 1 }, (_, i) => groups.filter((_, g) => (i + 1) & (1 << g)))
    .sort((a, b) => b.length - a.length);
  for (const subset of subsets) {
    const list = subset.flatMap(g => g.dates).sort();
    const demand = list.length * 48, supply = people.reduce((sum, hours) => sum + hours(list), 0);
    if (supply < demand) return { label: subset.length === groups.length ? null : subset.map(g => g.label).join(' i '), count: list.length, demand, supply };
  }
  return null;
}
function renderIssues() {
  const config = state.months[month], assignments = config.assignments;
  const missing = slotsForMonth(month, config).filter(s => !assignments.some(a => slotKey(a) === slotKey(s)));
  const issues = audit(state, month);
  const dates = monthDates(month), holidayDates = dates.filter(d => holiday(d, config)).length;
  const lines = [];
  const dataGap = holidayDataGap(state.cityId, month.slice(0, 4));
  if (dataGap) lines.push(`<li class="warning">${escape(dataGap)} Fes-ho abans de generar.</li>`);
  const incomplete = incompleteParticipants(state);
  if (incomplete.length) lines.push(`<li class="warning">${INCOMPLETE_MESSAGE} Falten: ${incomplete.map(p => escape(personLabel(p.id))).join(', ')}. Selecciona cada participant per completar-ho.</li>`);
  const capacity = holidayCapacity(config);
  const poolNote = ' Les hores extra anuals no es compten: la generació no les fa servir.';
  if (capacity) lines.push(`<li class="warning">${capacity.label ? `Els ${escape(capacity.label)} d’aquest mes (${capacity.count} ${capacity.count === 1 ? 'dia' : 'dies'})` : `Els ${holidayDates} festius d’aquest mes`} necessiten ${capacity.demand} hores de guàrdia, però amb els límits dels acords, la disponibilitat, els permisos de torn i les guàrdies extra l’equip en pot fer com a màxim ${capacity.supply}. Queden places de festiu sense cobrir.${poolNote}</li>`);
  if (missing.length) lines.push(`<li>Queden ${missing.length} places de torn sense cobrir en ${new Set(missing.map(s => s.date)).size} dies. Obre un dia per revisar les persones disponibles.</li>`);
  for (const date of monthDates(month)) if (coverageStatus(date, assignments).overstaffed)
    lines.push(`<li class="warning">${escape(date)} · Excés de personal / cobertura solapada. Obre el dia i elimina les guàrdies solapades o incompatibles.</li>`);
  if (issues.length) lines.push(...issues.map(i => `<li class="warning">${escape(i.assignment.date)} · ${escape(personLabel(i.assignment.participantId))}: ${escape(i.message)}${i.assignment.override ? ' · excepció manual confirmada' : ''}.</li>`));
  for (const r of quarterRanges()) if (r.max - r.min > 24)
    lines.push(`<li class="warning">${escape(r.label)}: les hores del trimestre difereixen més de 24 hores. Revisa la disponibilitat o genera una altra proposta per equilibrar-les.</li>`);
  if (!state.months[shiftMonth(month, -1)] || !state.months[shiftMonth(month, 1)]) lines.push('<li>Les comprovacions de descans inclouen tots els mesos adjacents desats. Els mesos no desats no tenen assignacions conegudes.</li>');
  $('#issues').innerHTML = lines.length ? `<ul class="issue-list">${lines.join('')}</ul>` : '<p class="muted">Totes les places estan cobertes. No s’ha trobat cap conflicte.</p>';
}
// Pacte intern yearly-extra suggestions are derived from the saved schedule, never from previews.
// Pool wording: "pacte intern" only when everyone concerned is on Pacte intern; custom pacts with
// yearly hours get pact-neutral text.
const poolPeople = () => state.participants.filter(p => agreementLimits(state, p)?.yearlyHours > 0);
const onlyPacte = ids => { const people = state.participants.filter(p => ids.includes(p.id)); return people.length > 0 && people.every(p => p.agreement === 'pacte'); };
const poolSource = ids => onlyPacte(ids) ? 'pacte intern' : 'pacte';
const noPoolCandidate = () => onlyPacte(poolPeople().map(p => p.id)) ? 'Cap candidat Pacte intern disponible' : 'Cap candidat amb hores extra anuals disponible';
function suggestionText(list) {
  const people = [...new Map(list.flatMap(s => s.candidates).map(c => [c.participantId, c])).values()];
  return people.length ? `Hores extra anuals (${poolSource(people.map(c => c.participantId))}): ${people.map(c => `${personLabel(c.participantId)} (${c.remaining} h)`).join(', ')}` : noPoolCandidate();
}
function changed() { save(); render(); if (openDate && $('#day-dialog').open) renderDay(); }
// Rules only reach adjacent months (see nearbyAssignments in core.mjs).
function otherAssignments(slot) { return nearbyAssignments(state, month).filter(a => !(a.date === slot.date && a.kind === slot.kind && a.seat === slot.seat)); }
// Why a participant cannot take a place: "already working" only when that is the actual cause.
function structuralReason(structural) {
  if (structural.includes('Una persona no pot fer dos torns el mateix dia')) return 'ja treballa aquest dia';
  const first = structural[0];
  return first.charAt(0).toLowerCase() + first.slice(1);
}
function showDay(date) { assignmentDrafts.clear(); openDate = date; renderDay(); $('#day-dialog').showModal(); }
function renderDay() {
  const config = state.months[month];
  $('#day-title').textContent = dateTitle(openDate);
  const weekend = [0, 6].includes(weekday(openDate));
  const info = holidayDetails(openDate, config);
  const official = info.local || info.general;
  const slots = slotsForDate(openDate, config).flatMap(s => holiday(openDate, config) && s.kind === '24' && splitChoices.has(`${openDate}/${s.seat}`) && !config.assignments.some(a => a.date === openDate && a.seat === s.seat) ? [{ ...s, kind: 'day' }, { ...s, kind: 'night' }] : [s]);
  const issues = audit(state, month);
  const suggestions = poolSuggestions(state, month); // Once per render, not once per empty place.
  $('#day-content').innerHTML = `<label class="checkbox-label holiday-toggle"><input id="mark-holiday" type="checkbox" ${holiday(openDate, config) ? 'checked' : ''} ${weekend || official ? 'disabled' : ''}>${official ? escape(`${info.label} · ${info.name}`) : weekend ? 'Cap de setmana · sempre festiu' : 'Marca com a festiu addicional'}</label><p class="dialog-note">${holidayEve(state, openDate, config) ? 'Vigília de festiu entre setmana · compta com a divendres. ' : ''}${holiday(openDate, config) ? 'Festiu · es permet qualsevol combinació de guàrdies de 24 hores i de 12 hores separades' : 'Dia laborable · torns de 24 hores'}. Calen dues persones en tot moment. Selecciona un participant i confirma per aplicar l’assignació. Cancel·la o tanca per descartar les seleccions pendents.</p>` + slots.map(s => {
    const a = config.assignments.find(a => slotKey(a) === slotKey(s));
    const pending = assignmentDrafts.has(slotKey(s));
    const selected = pending ? assignmentDrafts.get(slotKey(s)) : a?.participantId ?? '';
    const warnings = issues.filter(i => slotKey(i.assignment) === slotKey(s));
    const others = otherAssignments(s);
    return `<div class="assignment-editor"><div class="assignment-row"><label>${kindLabel(s.kind)} · Plaça ${s.seat + 1}<select data-assign="${s.kind}/${s.seat}"><option value="" ${selected ? '' : 'selected'}>Sense cobrir</option>${state.participants.map(p => {
      const candidate = { ...s, participantId: p.id };
      const structural = structuralIssues(state, month, candidate, others);
      const rules = ruleIssues(state, month, candidate, others);
      return `<option value="${p.id}" ${p.id === selected ? 'selected' : ''} ${structural.length ? 'disabled' : ''}>${escape(personLabel(p.id))} (${participantCode(p)})${structural.length ? ` · ${escape(structuralReason(structural))}` : rules.length ? ` · ${rules.length} restricció(ns)` : ''}</option>`;
    }).join('')}</select></label></div><p class="assignment-pending muted" role="status">${pending ? 'Selecció pendent. Confirma per aplicar-la.' : 'Selecciona un participant i confirma.'}</p><div class="assignment-actions"><button type="button" class="primary" data-confirm-assign="${s.kind}/${s.seat}" ${pending ? '' : 'disabled'}>Confirma l’assignació</button><button type="button" data-cancel-assign="${s.kind}/${s.seat}" ${pending ? '' : 'disabled'}>Cancel·la la selecció</button></div><div class="assignment-meta"><span>${timeLabel(s.kind)}</span></div>${a ? '' : suggestionButtons(s, suggestions)}${holiday(openDate, config) && s.kind !== 'night' ? `<button class="small" data-${s.kind === '24' ? 'split' : 'merge'}="${s.seat}">${s.kind === '24' ? 'Divideix en torns de dia i de nit' : 'Usa una guàrdia de 24 hores'}</button>` : ''}${warnings.length ? `<p class="assignment-warnings">${warnings.map(i => escape(i.message)).join(' · ')}${a?.override ? ' · excepció manual confirmada' : ''}</p>` : ''}</div>`;
  }).join('') + config.assignments.filter(a => a.date === openDate && !slots.some(s => slotKey(s) === slotKey(a))).map(a => `<div class="assignment-editor stale-assignment"><p>Assignació incompatible (${kindLabel(a.kind)}): ${escape(personLabel(a.participantId))}. El tipus de torn d’aquest dia ha canviat.</p><button class="danger" data-stale="${a.kind}/${a.seat}">Elimina l’assignació incompatible</button></div>`).join('');
}

function suggestionButtons(slot, suggestions) {
  const place = suggestions.find(s => s.date === slot.date && s.seat === slot.seat);
  if (!place) return '';
  if (!place.candidates.length) return `<p class="pool-suggestion">${noPoolCandidate()} per a aquesta plaça.</p>`;
  const fits = place.candidates.filter(c => c.kind === slot.kind), others = place.candidates.filter(c => c.kind !== slot.kind);
  return `<div class="pool-suggestion"><p>Suggeriments amb hores extra anuals (${poolSource(place.candidates.map(c => c.participantId))}):</p>${fits.map(c => `<button type="button" class="small" data-suggest="${slot.kind}/${slot.seat}" data-person="${c.participantId}">Assigna amb hores extra anuals: ${escape(personLabel(c.participantId))} · ${c.remaining} h</button>`).join('')}${others.length ? `<p class="muted">${others.map(c => `${escape(personLabel(c.participantId))} (${kindLabel(c.kind)})`).join(', ')}: cal ${slot.kind === '24' ? 'dividir la plaça en dia i nit' : 'una guàrdia de 24 hores'}.</p>` : ''}</div>`;
}
function addParticipants(count) {
  for (let i = 0; i < count; i++) {
    const p = { id: crypto.randomUUID(), code: state.nextCode++, allowedKinds: ['24'], blockedWeekdays: [], blockedDates: [] };
    state.participants.push(p); selectedId = p.id;
  }
  changed();
}
$('#add-participant').addEventListener('click', () => {
  const count = Number($('#add-count').value);
  if (!Number.isInteger(count) || count < 1 || count > 100 || state.participants.length + count > 500) return notify('Afegeix entre 1 i 100 persones alhora, fins a 500 en total.', true);
  if (!discardParticipantDraft()) return;
  addParticipants(count);
});
$('#participants').addEventListener('click', event => {
  const button = event.target.closest('[data-person]');
  if (!button || worker || moving) return;
  if (!discardParticipantDraft()) return;
  selectedId = button.dataset.person; renderParticipants(); renderEditor();
  $('#participant-dialog').showModal();
  $('#person-name').focus({ preventScroll: true });
});
$('#participant-dialog').addEventListener('close', () => {
  if ($('#participant-dialog').open) return;
  participantDraft = null; participantDirty = false; clearSetupSaved();
  if (setupPeople.length) {
    const finished = setupPersonIndex >= setupPeople.length;
    if (finished) { setupPeople = []; setupPersonIndex = 0; }
    renderEditor(); renderSetup(finished ? 'ready' : 'choice');
    $('#setup-dialog').showModal(); $(setupReadyToGenerate() ? '#setup-generate' : '#setup-edit-people').focus(); return;
  }
  renderEditor();
  if ($('#setup-dialog').open) return;
  const selected = [...$('#participants').querySelectorAll('[data-person]')].find(button => button.dataset.person === selectedId);
  (selected ?? $('#add-participant')).focus({ preventScroll: true });
});
function updateParticipantDraft(event) {
  if (!participantDraft) return;
  const kind = event.target.dataset.kind;
  if (kind && event.target.checked) {
    for (const input of $('#participant-editor').querySelectorAll('[data-kind]')) {
      if ((kind === '24' && input.dataset.kind !== '24') || (kind !== '24' && input.dataset.kind === '24')) input.checked = false;
    }
  }
  participantDraft.name = $('#person-name').value;
  participantDraft.linia = $('#participant-editor [data-linia]:checked')?.dataset.linia ?? null;
  participantDraft.agreement = $('#participant-editor [data-agreement]:checked')?.dataset.agreement ?? null;
  participantDraft.allowedKinds = [...$('#participant-editor').querySelectorAll('[data-kind]:checked')].map(el => el.dataset.kind);
  for (const input of $('#participant-editor').querySelectorAll('[data-kind]')) {
    input.disabled = input.dataset.kind === '24'
      ? participantDraft.allowedKinds.some(k => k !== '24')
      : participantDraft.allowedKinds.includes('24');
  }
  participantDraft.blockedWeekdays = [...$('#participant-editor').querySelectorAll('[data-weekday]:checked')].map(el => Number(el.dataset.weekday));
  participantDraft.blockedNthWeekdays = [...$('#participant-editor').querySelectorAll('[data-nth-weekday]:checked')].map(el => ({ weekday: Number(el.dataset.nthWeekday), nth: Number(el.dataset.nth) }));
  participantDirty = true;
  // A participant with no shift type could never be assigned, so confirmation needs at least one.
  participantDraft.extraDuties = $('#extra-duties').value;
  const noShift = !participantDraft.allowedKinds.length, noContract = !contractComplete(participantDraft), badExtras = !extrasValid(participantDraft);
  $('#confirm-participant').disabled = noShift || noContract || badExtras; $('#cancel-participant').disabled = false;
  $('#extra-duties').toggleAttribute('aria-invalid', badExtras);
  $('#participant-edit-status').textContent = noShift ? 'Tria almenys un tipus de torn abans de confirmar.' : noContract ? 'Tria la línia i l’acord abans de confirmar.' : badExtras ? `Les guàrdies extra han de ser un nombre enter de 0 a ${MAX_EXTRA_DUTIES}.` : 'Canvis sense confirmar. Confirma’ls per aplicar-los.';
}
$('#participant-editor').addEventListener('input', updateParticipantDraft);
$('#participant-editor').addEventListener('change', updateParticipantDraft);
$('#participant-editor').addEventListener('submit', event => {
  event.preventDefault();
  const p = state.participants.find(p => p.id === selectedId);
  if (!p || !participantDraft || (!participantDirty && !setupPeople.length) || worker) return;
  if (!exclusiveKinds(participantDraft.allowedKinds).length) {
    $('#participant-edit-status').textContent = 'Tria almenys un tipus de torn. No s’ha aplicat cap canvi al participant.';
    $('#participant-editor [data-kind]:not(:disabled)')?.focus(); return;
  }
  if (!contractComplete(participantDraft)) {
    $('#participant-edit-status').textContent = 'Tria la línia i l’acord. No s’ha aplicat cap canvi al participant.';
    $('#participant-editor [data-linia]')?.focus(); return;
  }
  if (participantDraft.blockedDates.some(date => !/^\d{4}-\d{2}-\d{2}$/.test(date) || date.slice(0, 7) < PICKER_MIN || date.slice(0, 7) > PICKER_MAX || !monthDates(date.slice(0, 7)).includes(date))) {
    $('#participant-edit-status').textContent = 'Hi ha dates bloquejades no vàlides. No s’ha aplicat cap canvi al participant.';
    $('.blocked-date-grid button').focus(); return;
  }
  if (!extrasValid(participantDraft)) {
    $('#participant-edit-status').textContent = `Les guàrdies extra han de ser un nombre enter de 0 a ${MAX_EXTRA_DUTIES}. No s’ha aplicat cap canvi al participant.`;
    $('#extra-duties').focus(); return;
  }
  // Everything is valid: apply the name and all settings together.
  names.set(p.id, participantDraft.name);
  p.linia = participantDraft.linia; p.agreement = participantDraft.agreement;
  const extras = Number(participantDraft.extraDuties);
  if (extras > 0) p.extraDuties = extras; else delete p.extraDuties;
  p.allowedKinds = exclusiveKinds(participantDraft.allowedKinds);
  p.blockedWeekdays = [...participantDraft.blockedWeekdays];
  p.blockedDates = [...new Set(participantDraft.blockedDates)].sort();
  const nthBlocks = normalizeNthBlocks(participantDraft.blockedNthWeekdays);
  if (nthBlocks.length) p.blockedNthWeekdays = nthBlocks; else delete p.blockedNthWeekdays;
  participantDraft = null; participantDirty = false;
  changed();
  if (setupPeople.length) {
    const next = setupPersonIndex + 2;
    showSetupSaved(`Participant ${setupPersonIndex + 1} de ${setupPeople.length} desat: ${personLabel(p.id)} · ${contractLabel(p)}.${next <= setupPeople.length ? ` Ara: participant ${next}.` : ''}`);
    advanceSetupPerson(); return;
  }
  $('#participant-dialog').close();
  notify('Canvis del participant confirmats. Els noms no es desen al navegador; desa una còpia per conservar-los.');
});
$('#participant-editor').addEventListener('click', event => {
  if (event.target.closest('#participant-pacts')) return openPacts();
  const navButton = event.target.closest('[data-picker-nav]');
  if (navButton && participantDraft) {
    const next = shiftMonth(participantDraft.pickerMonth, Number(navButton.dataset.pickerNav));
    if (next < PICKER_MIN || next > PICKER_MAX) return;
    participantDraft.pickerMonth = next;
    $('#participant-editor .blocked-date-picker').outerHTML = blockedDatePicker(participantDraft);
    $(`#participant-editor [data-picker-nav="${navButton.dataset.pickerNav}"]`)?.focus();
    return;
  }
  const dateButton = event.target.closest('[data-block-date]');
  if (dateButton && participantDraft) {
    const date = dateButton.dataset.blockDate;
    const dates = new Set(participantDraft.blockedDates);
    if (dates.has(date)) dates.delete(date); else dates.add(date);
    participantDraft.blockedDates = [...dates].sort();
    const selected = dates.has(date);
    dateButton.classList.toggle('selected', selected);
    dateButton.setAttribute('aria-pressed', String(selected));
    dateButton.setAttribute('aria-label', `${dateTitle(date)}, ${selected ? 'bloquejada' : 'no seleccionada'}`);
    for (const button of $('#participant-editor').querySelectorAll('[data-block-date]')) button.tabIndex = button === dateButton ? 0 : -1;
    $('#blocked-date-count').textContent = blockedDateCount(participantDraft);
    updateParticipantDraft(event); return;
  }
  if (event.target.id === 'cancel-participant') {
    participantDraft = null; participantDirty = false;
    if (setupPeople.length) { advanceSetupPerson(); return; }
    renderEditor(); $('#participant-dialog').close(); return;
  }
  if (event.target.id !== 'remove-person') return;
  if (!confirm('Vols eliminar aquest participant i totes les seves assignacions de tots els mesos desats? No es pot desfer. Si cal, exporta abans una còpia.')) return;
  state.participants = state.participants.filter(p => p.id !== selectedId);
  for (const config of Object.values(state.months)) config.assignments = config.assignments.filter(a => a.participantId !== selectedId);
  names.delete(selectedId); participantDraft = null; participantDirty = false; selectedId = state.participants[0]?.id ?? null; changed();
  $('#participant-dialog').close();
});
$('#participant-editor').addEventListener('keydown', event => {
  const current = event.target.closest('[data-block-date]');
  if (!current) return;
  const buttons = [...$('#participant-editor').querySelectorAll('[data-block-date]')];
  const index = buttons.indexOf(current), column = (weekday(current.dataset.blockDate) + 6) % 7;
  const steps = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7, Home: -column, End: 6 - column };
  if (!(event.key in steps)) return;
  event.preventDefault();
  const next = buttons[Math.max(0, Math.min(buttons.length - 1, index + steps[event.key]))];
  for (const button of buttons) button.tabIndex = button === next ? 0 : -1;
  next.focus();
});
function navigate(next) {
  if (moving || worker) return;
  const year = Number(next.slice(0, 4));
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(next) || year < 1900 || year > 2200) return notify('Tria un mes entre gener de 1900 i desembre de 2200.', true);
  if (next === month) return;
  if (!discardParticipantDraft()) { $('#month-input').value = month; return; }
  month = next; ensureMonth(); save(); render();
}
$('#participant-view').addEventListener('change', event => {
  if (worker || moving) return;
  calendarParticipantId = event.target.value || null; renderCalendar();
});
$('#previous').addEventListener('click', () => navigate(shiftMonth(month, -1)));
$('#next').addEventListener('click', () => navigate(shiftMonth(month, 1)));
$('#today').addEventListener('click', () => navigate(todayMonth()));
$('#month-input').addEventListener('change', event => navigate(event.target.value));
$('#city-options').innerHTML = CITIES.map(city => `<option value="${escape(city.label)}"></option>`).join('');
$('#apply-city').addEventListener('click', () => {
  const city = findCity($('#city-input').value);
  if (!city) {
    $('#city-input').setAttribute('aria-invalid', 'true');
    return notify('Tria un municipi o nucli de la llista. No s’ha trobat cap registre municipal oficial coincident; s’ha mantingut el municipi anterior.', true);
  }
  $('#city-input').removeAttribute('aria-invalid'); setCity(city);
});
$('#city-input').addEventListener('keydown', event => { if (event.key === 'Enter') { event.preventDefault(); $('#apply-city').click(); } });
$('#clear-city').addEventListener('click', () => setCity(null));
function readSlot(key) { const [date, kind, seat] = key.split('/'); return { date, kind, seat: Number(seat) }; }
function focusEntry(key) {
  const entry = [...document.querySelectorAll('[data-move]')].find(el => el.dataset.move === key);
  (entry ?? $('#calendar')).focus({ preventScroll: true });
}
function showAssignmentOptions(key) {
  if (worker || moving) return;
  const assignment = state.months[month].assignments.find(a => slotKey(a) === key);
  if (!assignment) return;
  selectedAssignmentKey = key;
  $('#assignment-context').textContent = `${personLabel(assignment.participantId)} · ${dateTitle(assignment.date)} · ${kindLabel(assignment.kind)} · Plaça ${assignment.seat + 1}`;
  $('#assignment-dialog').showModal();
  $('#choose-move').focus({ preventScroll: true });
}
$('#assignment-dialog').addEventListener('close', () => {
  if ($('#assignment-dialog').open) return; // Ignore a delayed close event after reopening.
  const key = selectedAssignmentKey;
  selectedAssignmentKey = null;
  $('#assignment-context').textContent = '';
  // Moving sets its own destination focus; otherwise return to the origin.
  if (moving) return;
  const entry = [...document.querySelectorAll('[data-move]')].find(el => el.dataset.move === key);
  const day = [...document.querySelectorAll('.day-cell')].find(el => el.dataset.date === key?.split('/')[0]);
  (entry ?? day?.querySelector('.date-open') ?? $('#calendar')).focus({ preventScroll: true });
});
$('#choose-move').addEventListener('click', () => {
  const key = selectedAssignmentKey;
  $('#assignment-dialog').close();
  if (key) beginMove(key, true);
});
$('#cancel-assignment').addEventListener('click', () => {
  if (!selectedAssignmentKey || worker || moving) return;
  const config = state.months[month];
  if (!config.assignments.some(a => slotKey(a) === selectedAssignmentKey)) return;
  config.assignments = config.assignments.filter(a => slotKey(a) !== selectedAssignmentKey);
  $('#assignment-dialog').close();
  changed();
  notify('Assignació cancel·lada. La plaça ara està sense cobrir.');
});
function beginMove(key, keyboard = false) {
  if (worker || moving) return false;
  const source = state.months[month].assignments.find(a => slotKey(a) === key);
  if (!source) return false;
  moving = { key, kind: source.kind };
  renderCalendar();
  if (keyboard) ($('#month-grid [data-drop]') ?? $('#cancel-move')).focus({ preventScroll: true });
  return true;
}
function clearPointer() {
  if (pointer) { clearTimeout(pointer.timer); cancelAnimationFrame(pointer.frame); }
  pointer = null;
  $('#move-cursor').hidden = true;
  document.querySelector('.drop-hover')?.classList.remove('drop-hover');
}
function cancelMove(message = 'Moviment cancel·lat. Es manté l’assignació original.') {
  const key = moving?.key;
  clearPointer();
  if (!moving) return;
  moving = null; renderCalendar();
  notify(message); focusEntry(key);
}
function completeMove(key) {
  if (!moving || worker) return;
  const original = moving.key;
  try {
    const assignments = movedAssignments(state, month, original, readSlot(key));
    clearPointer(); moving = null;
    state.months[month].assignments = assignments;
    changed(); notify('Assignació moguda.'); focusEntry(key);
  } catch (error) { cancelMove(`Moviment rebutjat: ${error.message} Es manté l’assignació original.`); }
}
$('#cancel-move').addEventListener('click', () => cancelMove());
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && (moving || pointer)) { event.preventDefault(); cancelMove(); }
});
$('#month-grid').addEventListener('click', event => {
  if (performance.now() < suppressClickUntil || worker) return;
  const target = event.target.closest('[data-drop]');
  if (target && moving) return completeMove(target.dataset.drop);
  if (moving) return;
  const entry = event.target.closest('[data-move]');
  if (entry) return showAssignmentOptions(entry.dataset.move);
  const day = event.target.closest('[data-date]');
  if (day) showDay(day.dataset.date);
});

// Pointer state contains anonymous assignment keys only, never participant names.
function updateDrag() {
  if (!pointer?.active) return;
  const { x, y } = pointer;
  const scroller = $('.calendar-scroll'), rect = scroller.getBoundingClientRect();
  if (x < rect.left + 30) scroller.scrollLeft -= 12;
  if (x > rect.right - 30) scroller.scrollLeft += 12;
  if (y < 55) window.scrollBy(0, -14);
  if (y > window.innerHeight - 55) window.scrollBy(0, 14);
  $('#move-cursor').style.transform = `translate(${x + 14}px, ${y + 14}px)`;
  document.querySelector('.drop-hover')?.classList.remove('drop-hover');
  document.elementFromPoint(x, y)?.closest('[data-drop]')?.classList.add('drop-hover');
  pointer.frame = requestAnimationFrame(updateDrag);
}
function activatePointer() {
  if (!pointer || pointer.scrolling || !beginMove(pointer.key)) return;
  pointer.active = true;
  // Release touch's implicit capture before replacing/targeting individual spots.
  $('#move-cursor').textContent = `${shortKind(moving.kind)} · movent la guàrdia`;
  $('#move-cursor').hidden = false;
  updateDrag();
}
$('#month-grid').addEventListener('pointerdown', event => {
  const entry = event.target.closest('[data-move]');
  if (!entry || worker || moving || !event.isPrimary || event.button !== 0) return;
  clearPointer();
  pointer = { id: event.pointerId, key: entry.dataset.move, x: event.clientX, y: event.clientY,
    startX: event.clientX, startY: event.clientY, touch: event.pointerType === 'touch', active: false, scrolling: false };
  if (entry.hasPointerCapture(event.pointerId)) entry.releasePointerCapture(event.pointerId);
  if (pointer.touch) pointer.timer = setTimeout(activatePointer, 300);
});
$('#month-grid').addEventListener('contextmenu', event => {
  if (event.target.closest('[data-move]') || pointer?.active) event.preventDefault();
});
document.addEventListener('pointermove', event => {
  if (!pointer || pointer.id !== event.pointerId) return;
  const dx = event.clientX - pointer.x, dy = event.clientY - pointer.y;
  pointer.x = event.clientX; pointer.y = event.clientY;
  const distance = Math.hypot(pointer.x - pointer.startX, pointer.y - pointer.startY);
  if (!pointer.active && distance > 6) {
    if (pointer.touch) { clearTimeout(pointer.timer); pointer.scrolling = true; }
    else activatePointer();
  }
  if (pointer?.scrolling) {
    // A swipe before the hold scrolls instead of picking up a duty.
    $('.calendar-scroll').scrollLeft -= dx;
    window.scrollBy(0, -dy);
  }
  if (pointer?.active && event.cancelable) event.preventDefault();
}, { passive: false });
document.addEventListener('pointerup', event => {
  if (!pointer || pointer.id !== event.pointerId) return;
  const { active, scrolling } = pointer;
  if (active || scrolling) suppressClickUntil = performance.now() + 450;
  if (!active) { clearPointer(); return; }
  const target = document.elementFromPoint(event.clientX, event.clientY)?.closest('[data-drop]');
  if (target) completeMove(target.dataset.drop);
  else cancelMove('No s’ha seleccionat cap plaça vàlida. Es manté l’assignació original.');
});
document.addEventListener('pointercancel', () => { if (pointer?.active) cancelMove(); else clearPointer(); });
window.addEventListener('blur', () => { if (pointer?.active) cancelMove(); else clearPointer(); });
$('#day-dialog').addEventListener('close', () => { openDate = null; assignmentDrafts.clear(); });
$('#day-content').addEventListener('change', event => {
  const config = state.months[month];
  if (event.target.id === 'mark-holiday') {
    assignmentDrafts.clear();
    config.holidays = event.target.checked ? [...new Set([...config.holidays, openDate])] : config.holidays.filter(d => d !== openDate);
    changed(); return;
  }
  if (!event.target.dataset.assign) return;
  const [kind, seatString] = event.target.dataset.assign.split('/');
  const slot = { date: openDate, kind, seat: Number(seatString) };
  assignmentDrafts.set(slotKey(slot), event.target.value);
  const editor = event.target.closest('.assignment-editor');
  editor.querySelector('[data-confirm-assign]').disabled = false;
  editor.querySelector('[data-cancel-assign]').disabled = false;
  editor.querySelector('.assignment-pending').textContent = 'Selecció pendent. Confirma per aplicar-la.';
});
// One click handler for the date editor: pending assignment actions, then place actions.
$('#day-content').addEventListener('click', event => {
  const confirmButton = event.target.closest('[data-confirm-assign]');
  const cancelButton = event.target.closest('[data-cancel-assign]');
  const suggest = event.target.closest('[data-suggest]');
  if (suggest) {
    // Suggestions only fill the pending selection; the usual confirmation still applies.
    const [kind, seat] = suggest.dataset.suggest.split('/');
    assignmentDrafts.set(slotKey({ date: openDate, kind, seat: Number(seat) }), suggest.dataset.person);
    renderDay(); $(`#day-content [data-confirm-assign="${kind}/${seat}"]`)?.focus({ preventScroll: true }); return;
  }
  if (confirmButton || cancelButton) handleAssignmentAction(confirmButton, cancelButton);
  else handlePlaceAction(event);
});
function handleAssignmentAction(confirmButton, cancelButton) {
  const value = confirmButton?.dataset.confirmAssign ?? cancelButton.dataset.cancelAssign;
  const [kind, seatString] = value.split('/');
  const slot = { date: openDate, kind, seat: Number(seatString) };
  const key = slotKey(slot), config = state.months[month];
  const focusSelection = () => $(`#day-content [data-assign="${value}"]`)?.focus({ preventScroll: true });
  if (cancelButton) { assignmentDrafts.delete(key); renderDay(); focusSelection(); return; }
  if (!assignmentDrafts.has(key)) return;
  const participantId = assignmentDrafts.get(key);
  const status = confirmButton.closest('.assignment-editor').querySelector('.assignment-pending');
  if (!participantId) { assignmentDrafts.delete(key); config.assignments = config.assignments.filter(a => slotKey(a) !== key); changed(); focusSelection(); return; }
  const candidate = { ...slot, participantId, fixed: false, override: false, manual: true };
  const others = otherAssignments(slot);
  const structural = structuralIssues(state, month, candidate, others);
  if (structural.length) { status.textContent = `No aplicat: ${structural.join('. ')}.`; return; }
  const issues = ruleIssues(state, month, candidate, others);
  if (issues.length && !confirm(`Aquesta assignació incompleix normes de planificació:\n\n${issues.join('\n')}\n\nVols mantenir-la com a excepció manual explícita?`)) { status.textContent = 'Excepció rebutjada. Canvia o cancel·la aquesta selecció pendent.'; return; }
  candidate.override = issues.length > 0;
  assignmentDrafts.delete(key);
  config.assignments = [...config.assignments.filter(a => slotKey(a) !== slotKey(slot)), candidate]; changed();
  focusSelection();
}
// Split/merge a holiday place, or remove an incompatible (stale) assignment.
function handlePlaceAction(event) {
  const split =event.target.closest('[data-split]'), merge = event.target.closest('[data-merge]');
  if (split || merge) {
    const seat = Number(split?.dataset.split ?? merge.dataset.merge);
    const config = state.months[month];
    const assigned = config.assignments.filter(a => a.date === openDate && a.seat === seat);
    if (assigned.length && !confirm('Vols substituir les assignacions d’aquesta plaça? S’esborraran les guàrdies existents d’aquest dia i plaça.')) return;
    assignmentDrafts.clear();
    config.assignments = config.assignments.filter(a => a.date !== openDate || a.seat !== seat);
    const key = `${openDate}/${seat}`;
    if (split) splitChoices.add(key); else splitChoices.delete(key);
    changed(); return;
  }
  const staleButton = event.target.closest('[data-stale]');
  const value = staleButton?.dataset.stale;
  if (!value) return;
  const [kind, seat] = value.split('/');
  const config = state.months[month];
  const a = config.assignments.find(a => a.date === openDate && a.kind === kind && a.seat === Number(seat));
  if (!a) return;
  config.assignments = config.assignments.filter(other => other !== a);
  changed();
}

function busy(on) {
  for (const el of document.querySelectorAll('.app-shell button, .app-shell input, .app-shell select')) {
    if (el.id !== 'cancel' && el.id !== 'restart') el.disabled = on;
  }
  $('#cancel').hidden = !on;
  $('#generate').textContent = on ? 'Cercant…' : 'Genera el mes';
}
// Hours of the month's 48-hour daily need that a schedule covers (overstaffing adds nothing).
function monthCoverage(assignments) {
  const perDate = new Map();
  for (const a of assignments) perDate.set(a.date, (perDate.get(a.date) ?? 0) + HOURS[a.kind]);
  return [...perDate.values()].reduce((sum, hours) => sum + Math.min(48, hours), 0);
}
function finishSearch(stopped = false) {
  worker?.terminate(); worker = null;
  // Stopping early must not replace the schedule with a proposal that covers less than it did.
  const proposalHours = latestProposal ? monthCoverage(latestProposal.assignments) : 0;
  const keepPrevious = !latestProposal || (stopped && proposalHours < searchBaseline);
  if (!keepPrevious) state.months[month].assignments = latestProposal.assignments;
  busy(false); changed();
  if (keepPrevious) {
    $('#search-status').textContent = latestProposal
      ? `Cerca aturada abans de trobar una proposta que cobreixi tant com el calendari anterior (${proposalHours} hores davant de ${searchBaseline}). S’ha conservat el calendari anterior sense canvis.`
      : 'Cerca aturada. S’ha conservat el calendari anterior sense canvis.';
  } else {
    const kept = latestProposal.kept ? ` S’han mantingut ${latestProposal.kept} ${latestProposal.kept === 1 ? 'guàrdia manual' : 'guàrdies manuals'}.` : '';
    const dropped = latestProposal.dropped ? ` S’han descartat ${latestProposal.dropped} ${latestProposal.dropped === 1 ? 'guàrdia manual incompatible' : 'guàrdies manuals incompatibles'} amb l’estructura del mes.` : '';
    const worse = proposalHours < searchBaseline ? ` Atenció: la proposta nova cobreix ${proposalHours} hores; el calendari anterior en cobria ${searchBaseline}.` : '';
    $('#search-status').textContent = `${stopped ? 'Cerca aturada.' : 'Cerca finalitzada.'}${kept}${dropped} ${latestProposal.complete ? 'Totes les places cobertes.' : 'S’ha conservat la millor proposta; queden places sense cobrir.'}${worse} Revisa la càrrega de treball i les restriccions. Una cerca amb límit de temps no demostra que no hi hagi una proposta millor.`;
  }
  if (setupReviewPending) {
    setupReviewPending = false;
    notify('Següent pas: revisa els dies destacats. Selecciona un participant per editar-ne el nom, les preferències de torn o la disponibilitat. Torna a generar el mes després de fer canvis.');
  }
}
function startSearch(keepManual = null) {
  if (moving || worker) return;
  if (participantDirty) { notify('Confirma o cancel·la els canvis del participant abans de generar.', true); $('#confirm-participant').focus(); return; }
  if (!state.participants.length) return notify('Afegeix participants abans de generar un mes.', true);
  const incomplete = incompleteParticipants(state);
  if (incomplete.length) return notify(`${INCOMPLETE_MESSAGE} Falten: ${incomplete.map(p => personLabel(p.id)).join(', ')}.`, true);
  const manualCount = (state.months[month]?.assignments ?? []).filter(a => a.manual).length;
  if (manualCount && keepManual === null) {
    $('#generate-choice-text').textContent = `Aquest mes té ${manualCount} ${manualCount === 1 ? 'guàrdia manual' : 'guàrdies manuals'} (assignades o mogudes a mà). Pots mantenir-les i generar la resta, o substituir tot el mes.`;
    $('#generate-dialog').showModal(); $('#generate-keep').focus(); return;
  }
  latestProposal = null; searchBaseline = monthCoverage(state.months[month]?.assignments ?? []);
  try {
    worker = new Worker(new URL(`./scheduler.worker.mjs?v=${WORKER_VERSION}`, import.meta.url), { type: 'module' });
    worker.onmessage = ({ data }) => {
      // Error paths re-render so the unsaved preview and busy-state controls are replaced.
      if (data.type === 'error') { worker.terminate(); worker = null; busy(false); render(); notify(data.message, true); $('#search-status').hidden = true; return; }
      latestProposal = data;
      const coveredHours = data.assignments.reduce((sum, a) => sum + HOURS[a.kind], 0);
      $('#search-status').textContent = `Cercant durant un màxim de ${SEARCH_MS / 1000} segons… Millor cobertura: ${coveredHours}/${monthDates(month).length * 48} hores. Els dies grocs necessiten cobertura. Si atures la cerca, aquesta proposta només substitueix el calendari si en cobreix almenys tantes hores (ara: ${searchBaseline}).`;
      renderCalendar(data.assignments);
      if (data.type === 'done') finishSearch();
    };
    worker.onerror = () => { worker?.terminate(); worker = null; busy(false); render(); $('#search-status').hidden = true; notify('No s’ha pogut executar la cerca. Serveix aquesta carpeta per HTTP i torna-ho a provar. S’han conservat les assignacions existents.', true); };
    busy(true); $('#search-status').hidden = false; $('#search-status').textContent = 'Iniciant la cerca anònima de planificació…';
    worker.postMessage({ state: anonymousState(state), month, timeMs: SEARCH_MS, keepManual: keepManual !== false });
  } catch {
    worker?.terminate(); worker = null; busy(false); render();
    notify('El navegador no ha pogut iniciar el procés de planificació. Serveix aquesta carpeta per HTTP i fes servir un navegador actual.', true);
  }
}
$('#generate').addEventListener('click', () => startSearch());
$('#generate-keep').addEventListener('click', () => { $('#generate-dialog').close(); startSearch(true); });
$('#generate-replace').addEventListener('click', () => { $('#generate-dialog').close(); startSearch(false); });
$('#cancel').addEventListener('click', () => finishSearch(true));
// Custom pacts window: a list, or one pact's form. The form is read only on save, so its drafts
// are discarded by Cancel, Escape and close.
let pactEditing = null; // null: list; 'new' or a pact id: form.
const PACT_WEEKDAYS = [1, 2, 3, 4, 5, 6, 0];
function pactSummary(t) {
  const parts = [];
  if (t.ordinary !== null) parts.push(`${t.ordinary} laborables/mes`);
  if (t.holidayHours !== null) parts.push(`${t.holidayHours} h de festius/mes`);
  for (const d of PACT_WEEKDAYS) if (t.perWeekday[d] !== null) parts.push(`${t.perWeekday[d]} ${WEEKDAYS[d].toLowerCase()}/mes`);
  if (t.sundaysOnly) parts.push('festius només en diumenge');
  if (t.yearlyHours > 0) parts.push(`${t.yearlyHours} h extra de festius/any`);
  if (t.fridayRule) parts.push('1 divendres o vigília cada 2 mesos');
  return parts.length ? parts.join(' · ') : 'Sense límits';
}
function renderPacts() {
  const pacts = state.pacts ?? [];
  if (!pactEditing) {
    $('#pact-content').innerHTML = `<p class="muted">Defineix acords propis i tria’ls a cada participant, com els acords generals. Els camps buits no tenen límit.</p>
      <ul class="pact-list">${pacts.map(t => {
        const users = state.participants.filter(p => p.agreement === t.id).length;
        return `<li><div><strong>${escape(pactLabel(t.id))}</strong><br><small class="muted">${escape(pactSummary(t))} · ${users} ${users === 1 ? 'participant' : 'participants'}</small></div><div class="pact-actions"><button type="button" class="small" data-pact-edit="${t.id}">Edita</button><button type="button" class="small danger" data-pact-delete="${t.id}">Elimina</button></div></li>`;
      }).join('') || '<li class="muted">Encara no hi ha cap pacte personalitzat.</li>'}</ul>
      <button type="button" class="primary" id="pact-add" ${pacts.length >= MAX_PACTS ? 'disabled' : ''}>Afegeix un pacte</button>`;
    return;
  }
  const t = pactEditing === 'new' ? { id: null, ...emptyPactLimits() } : pacts.find(x => x.id === pactEditing);
  const value = v => v === null ? '' : v;
  const number = (id, label, v, max, attrs = '') => `<label>${label}<input id="${id}" type="number" inputmode="numeric" min="0" max="${max}" step="1" value="${value(v)}" placeholder="Sense límit" ${attrs}></label>`;
  $('#pact-content').innerHTML = `<form id="pact-form" class="pact-form" novalidate>
    <label>Nom del pacte · es desa només a les còpies que exportis<input id="pact-name" type="text" maxlength="80" autocomplete="off" spellcheck="false" value="${escape(t.id ? pactNames.get(t.id) ?? '' : '')}" placeholder="${escape(t.id ? pactLabel(t.id) : `Pacte ${pacts.length + 1}`)}" aria-describedby="pact-name-hint"><small id="pact-name-hint" class="muted">No hi posis noms de persones.</small></label>
    <fieldset><legend>Límits mensuals · buit vol dir sense límit</legend><div class="pact-grid">${number('pact-ordinary', 'Dies laborables al mes', t.ordinary, 31)}${number('pact-holiday-hours', 'Hores de festius al mes', t.holidayHours, 744)}</div></fieldset>
    <fieldset><legend>Màxim de guàrdies al mes per dia de la setmana</legend><div class="pact-grid pact-weekdays">${PACT_WEEKDAYS.map(d => `<label>${WEEKDAYS[d]}<input type="number" inputmode="numeric" min="0" max="5" step="1" data-pact-weekday="${d}" value="${value(t.perWeekday[d])}" placeholder="—"></label>`).join('')}</div><p class="muted">Compta les guàrdies que comencen aquell dia, de qualsevol durada, també si és festiu. Les vigílies de festiu entre setmana compten com a divendres.</p></fieldset>
    <fieldset><legend>Altres normes</legend>
      <label class="checkbox-label"><input type="checkbox" id="pact-sundays" ${t.sundaysOnly ? 'checked' : ''}>Festius només en diumenge</label>
      <label class="checkbox-label"><input type="checkbox" id="pact-friday" ${t.fridayRule ? 'checked' : ''}>Norma general de divendres: com a màxim 1 divendres o vigília de festiu entre setmana cada 2 mesos seguits</label>
      ${number('pact-yearly', 'Hores extra de festius a l’any (com el pacte intern; 0 = cap)', t.yearlyHours, 1000)}
      <p class="muted">Les hores extra anuals només es fan servir a mà o com a suggeriment; la generació automàtica no les fa servir.</p></fieldset>
    <p id="pact-form-status" class="muted" role="status"></p>
    <div class="participant-edit-actions"><button type="submit" class="primary">Desa el pacte</button><button type="button" id="pact-cancel">Cancel·la</button></div>
  </form>`;
  $('#pact-name').focus({ preventScroll: true });
}
function readPactForm() {
  const read = (el, max, blank) => {
    const text = el.value.trim();
    if (!text) return blank;
    return /^\d+$/.test(text) && Number(text) <= max ? Number(text) : undefined;
  };
  const limits = {
    ordinary: read($('#pact-ordinary'), 31, null), holidayHours: read($('#pact-holiday-hours'), 744, null),
    perWeekday: [0, 1, 2, 3, 4, 5, 6].map(d => read($(`[data-pact-weekday="${d}"]`), 5, null)),
    sundaysOnly: $('#pact-sundays').checked, yearlyHours: read($('#pact-yearly'), 1000, 0), fridayRule: $('#pact-friday').checked,
  };
  const bad = [limits.ordinary, limits.holidayHours, limits.yearlyHours, ...limits.perWeekday].includes(undefined);
  return bad ? null : limits;
}
// Opened from the side panel or from the participant window (also during guided setup). Over the
// participant window it keeps that window's draft; saved pacts appear in its agreement choice at once.
function openPacts() {
  pactEditing = null; $('#pact-status').textContent = ''; renderPacts();
  $('#pact-dialog').showModal(); ($('#pact-add') ?? $('#pact-dialog button')).focus({ preventScroll: true });
}
$('#open-pacts').addEventListener('click', openPacts);
$('#pact-dialog').addEventListener('close', () => {
  pactEditing = null; $('#pact-content').replaceChildren();
  (($('#participant-dialog').open && $('#participant-pacts')) || $('#open-pacts')).focus({ preventScroll: true });
});
$('#pact-content').addEventListener('click', event => {
  const target = event.target.closest('button');
  if (!target) return;
  if (target.id === 'pact-add') { pactEditing = 'new'; $('#pact-status').textContent = ''; renderPacts(); }
  else if (target.id === 'pact-cancel') { pactEditing = null; $('#pact-status').textContent = 'Canvis descartats.'; renderPacts(); $('#pact-add')?.focus(); }
  else if (target.dataset.pactEdit) { pactEditing = target.dataset.pactEdit; $('#pact-status').textContent = ''; renderPacts(); }
  else if (target.dataset.pactDelete) {
    const id = target.dataset.pactDelete, label = pactLabel(id);
    const users = state.participants.filter(p => p.agreement === id);
    if (!confirm(`Vols eliminar el pacte «${label}»? ${users.length ? `${users.length} ${users.length === 1 ? 'participant el fa servir i es quedarà' : 'participants el fan servir i es quedaran'} sense acord: caldrà triar-ne un abans de generar. Es conserven les guàrdies.` : 'Cap participant el fa servir.'}`)) return;
    state.pacts = (state.pacts ?? []).filter(t => t.id !== id);
    for (const p of users) delete p.agreement;
    pactNames.delete(id);
    if (participantDraft?.agreement === id) participantDraft.agreement = null;
    changed(); renderPacts();
    $('#pact-status').textContent = `Pacte «${label}» eliminat.${users.length ? ` ${users.length} participant(s) sense acord.` : ''}`;
    $('#pact-add')?.focus();
  }
});
$('#pact-content').addEventListener('submit', event => {
  event.preventDefault();
  const limits = readPactForm();
  if (!limits) { $('#pact-form-status').textContent = 'Revisa els valors: han de ser nombres enters dins dels límits (laborables fins a 31, hores de festius fins a 744, cada dia de la setmana fins a 5, hores anuals fins a 1000).'; return; }
  const id = pactEditing === 'new' ? crypto.randomUUID() : pactEditing;
  const pact = { id, ...limits };
  state.pacts = pactEditing === 'new' ? [...(state.pacts ?? []), pact] : state.pacts.map(t => t.id === id ? pact : t);
  const name = $('#pact-name').value.trim().slice(0, 80);
  if (name) pactNames.set(id, name); else pactNames.delete(id);
  pactEditing = null;
  changed(); renderPacts();
  $('#pact-status').textContent = `Pacte «${pactLabel(id)}» desat. Revisa els avisos abans de tornar a generar.`;
  $('#pact-add')?.focus();
});
$('#restart').addEventListener('click', () => {
  if (!confirm('Vols reiniciar el planificador? S’eliminaran tots els participants, assignacions, restriccions, festius afegits i el municipi seleccionat de tots els mesos desats en aquest navegador. Si els vols conservar, exporta abans una còpia. No es pot desfer.')) return;
  try { localStorage.removeItem(STORAGE_KEY); }
  catch { notify('No s’han pogut esborrar les dades desades del planificador. No s’ha reiniciat res. Torna-ho a provar.', true); return; }
  if (worker) { worker.onmessage = null; worker.onerror = null; worker.terminate(); worker = null; }
  clearPointer(); moving = null; suppressClickUntil = 0; latestProposal = null;
  state = emptyState(); calendarParticipantId = null; month = todayMonth(); selectedId = null; openDate = null;
  names.clear(); pactNames.clear(); splitChoices.clear(); assignmentDrafts.clear();
  participantDraft = null; participantDirty = false; selectedAssignmentKey = null;
  storageBlocked = false; saveFailed = false; migratedShiftPermissions = false;
  setupPeople = []; setupCreatedIds = []; setupPersonIndex = 0; setupCount = 0;
  for (const dialog of document.querySelectorAll('dialog[open]')) dialog.close();
  $('#assignment-context').textContent = '';
  $('#participant-title').textContent = 'Paràmetres del participant';
  $('#day-content').replaceChildren(); $('#day-title').textContent = '';
  $('#move-cursor').textContent = '';
  $('#print-report').replaceChildren(); $('#print-report').setAttribute('aria-hidden', 'true');
  $('#import-file').value = ''; $('#city-input').removeAttribute('aria-invalid');
  $('#search-status').textContent = ''; $('#search-status').hidden = true;
  $('.city-source').open = false;
  $('#participant-panel').open = !window.matchMedia('(max-width: 800px)').matches;
  busy(false); render();
  $('#save-status').textContent = 'Només dades anònimes';
  notify('Planificador reiniciat. S’han esborrat totes les dades de planificació desades.');
  window.scrollTo(0, 0);
  ($('#participant-panel').open ? $('#add-count') : $('#participant-panel summary')).focus({ preventScroll: true });
  setupReviewPending = false; checkSetup();
});
$('#backup').addEventListener('click', () => {
  const blob = new Blob([serializeBackup(state, names, month, Object.keys(state.months).sort().flatMap(m => poolSuggestions(state, m)), pactNames)], { type: 'application/json' });
  const url = URL.createObjectURL(blob), a = document.createElement('a');
  a.href = url; a.download = 'calendari-guardies-copia.json'; a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  notify('Còpia exportada. Atenció: el fitxer conté els noms dels participants i dels pactes personalitzats; guarda’l en un lloc segur.');
});
$('#restore').addEventListener('click', () => $('#import-file').click());
$('#import-file').addEventListener('change', async event => {
  const file = event.target.files[0];
  if (!file) return;
  try {
    if (file.size > 5_000_000) throw new Error('La còpia és massa gran. Tria una còpia JSON de menys de 5 MB.');
    const text = await file.text();
    const { state: restored, names: restoredNames, pactNames: restoredPactNames } = parseBackupFile(text);
    const mixed = mixedPermissionCount(text);
    if (!confirm('Vols substituir tots els participants, restriccions i mesos desats per aquesta còpia? Els noms de la sessió actual se substituiran pels de la còpia.')) return;
    state = restored; calendarParticipantId = null; names.clear(); for (const [id, name] of restoredNames) names.set(id, name); pactNames.clear(); for (const [id, name] of restoredPactNames) pactNames.set(id, name); splitChoices.clear(); participantDraft = null; participantDirty = false; selectedId = state.participants[0]?.id ?? null;
    storageBlocked = false; setupPeople = []; setupCreatedIds = []; setupPersonIndex = 0; setupCount = 0;
    for (const dialog of document.querySelectorAll('dialog[open]')) if (dialog.id !== 'setup-dialog') dialog.close();
    assignmentDrafts.clear(); selectedAssignmentKey = null;
    changed(); checkSetup();
    notify(`Còpia restaurada. ${restoredNames.size ? `S’han recuperat ${restoredNames.size} noms de la còpia.` : 'La còpia no conté noms: torna a introduir-los per a aquesta sessió.'}${mixed ? ` ${mixed} participant(s) amb permisos de torn mixtos passen a 24 hores per defecte; es conserven les assignacions existents i se’n mostren els avisos de permisos.` : ''}`);
  } catch (error) { notify(error.message, true); }
  finally { event.target.value = ''; }
});

function renderSetup(step) {
  setupStep = step;
  const team = step === 'team', choice = step === 'choice' || step === 'ready';
  $('#setup-progress').textContent = storageBlocked ? 'Recupera el planificador' : choice ? 'Tria el pas següent' : state.participants.length ? 'Acaba la configuració: el teu equip ja està desat' : `Pas ${team ? 2 : 1} de 2`;
  $('#setup-title').textContent = storageBlocked ? 'El planificador desat requereix atenció' : step === 'ready' ? 'Els participants estan a punt' : choice ? 'Què vols fer?' : team ? 'Afegeix els participants' : 'Tria el teu municipi';
  $('#setup-description').textContent = storageBlocked ? 'Recupera l’accés sense sobreescriure les dades desades il·legibles.' : choice ? 'Omple la informació de cada participant. Cal triar la línia i l’acord de tothom abans de generar el calendari.' : team ? 'Indica la mida de l’equip. Després, tria com vols continuar.' : state.participants.length ? 'Tria un municipi per acabar la configuració. Es conservaran els participants i les assignacions existents.' : 'Comença pel teu municipi perquè s’hi incloguin les festes locals i oficials.';
  $('#setup-form').hidden = storageBlocked;
  $('#setup-recovery').hidden = !storageBlocked;
  $('#setup-restart').hidden = !storageBlocked;
  $('#setup-city-step').hidden = team || choice;
  $('#setup-team-step').hidden = !team;
  $('#setup-choice-step').hidden = !choice;
  $('#setup-choice-description').textContent = `${setupCreatedIds.length ? state.participants.length : state.participants.length + setupCount} participants. ${setupReadyToGenerate() ? 'Es faran servir els paràmetres confirmats per generar.' : 'Per a cada participant cal triar la línia i l’acord. El nom, les preferències de torn i la disponibilitat són opcionals.'}`;
  $('#setup-generate').disabled = !setupReadyToGenerate();
  $('#setup-edit-people').textContent = setupPeople.length ? 'Continua amb la informació dels participants' : step === 'ready' ? 'Revisa la informació dels participants' : 'Omple la informació dels participants';
  $('#setup-back').hidden = !team && !(choice && !setupCreatedIds.length);
  $('#setup-next').hidden = choice;
  $('#setup-next').textContent = team ? 'Continua' : state.participants.length ? 'Confirma el municipi i obre el planificador' : 'Confirma el municipi';
  $('#setup-month').textContent = `Mes de planificació: ${monthTitle(month)}. Pots revisar la informació abans de generar.`;
  $('#setup-error').textContent = saveFailed ? 'No es pot desar. Pots continuar en aquesta sessió; desa una còpia abans de sortir.' : '';
  $('#setup-error').hidden = !saveFailed;
  const city = cityById(state.cityId);
  const setupGap = city ? holidayDataGap(city.id, month.slice(0, 4)) : '';
  $('#setup-data-warning').hidden = !setupGap;
  $('#setup-data-warning').textContent = setupGap ? `${setupGap} Pots continuar i fer-ho al planificador.` : '';
  $('#setup-city').removeAttribute('aria-invalid'); $('#setup-count').removeAttribute('aria-invalid');
  if (!team && !choice) $('#setup-city').value = cityById(state.cityId)?.label ?? '';
}
function setupReadyToGenerate() { return setupCreatedIds.length > 0 && state.participants.length > 0 && !incompleteParticipants(state).length; }
function closeSetup() {
  setupStep = null; $('#setup-dialog').close();
  $('#generate').focus({ preventScroll: true });
}
function checkSetup() {
  setupPeople = []; setupCreatedIds = []; setupPersonIndex = 0; setupCount = 0;
  if (!storageBlocked && cityById(state.cityId) && state.participants.length) {
    if ($('#setup-dialog').open) closeSetup();
    return;
  }
  for (const dialog of document.querySelectorAll('dialog[open]')) if (dialog.id !== 'setup-dialog') dialog.close();
  participantDraft = null; participantDirty = false;
  $('#setup-count').value = '1';
  renderSetup(!storageBlocked && cityById(state.cityId) ? 'team' : 'city');
  if (!$('#setup-dialog').open) $('#setup-dialog').showModal();
  (storageBlocked ? $('#setup-import') : $(setupStep === 'team' ? '#setup-count' : '#setup-city')).focus();
}
$('#setup-dialog').addEventListener('cancel', event => event.preventDefault());
document.addEventListener('keydown', event => {
  if (!$('#setup-dialog').open || event.key !== 'Tab') return;
  const controls = [...$('#setup-dialog').querySelectorAll('button, input, select, a[href]')].filter(el => !el.disabled && el.getClientRects().length);
  const first = controls[0], last = controls.at(-1), active = document.activeElement;
  if (!controls.includes(active) || (event.shiftKey && active === first) || (!event.shiftKey && active === last)) {
    event.preventDefault(); (event.shiftKey ? last : first)?.focus();
  }
});
$('#setup-back').addEventListener('click', () => {
  const fromChoice = setupStep === 'choice';
  renderSetup(fromChoice ? 'team' : 'city'); $(fromChoice ? '#setup-count' : '#setup-city').focus();
});
$('#setup-import').addEventListener('click', () => $('#import-file').click());
$('#setup-restart').addEventListener('click', () => $('#restart').click());
function createSetupTeam() {
  if (setupCreatedIds.length) return;
  const before = state.participants.length;
  addParticipants(setupCount);
  setupCreatedIds = state.participants.slice(before).map(p => p.id);
}
function openSetupPerson() {
  selectedId = setupPeople[setupPersonIndex]; participantDraft = null; participantDirty = false;
  renderParticipants(); renderEditor();
  if (!$('#participant-dialog').open) $('#participant-dialog').showModal();
  // Each guided participant starts at the top of the window, next to the saved note.
  $('#participant-dialog').scrollTop = 0;
  $('#person-name').focus({ preventScroll: true });
}
// The note names the participant only in the live document; it is cleared when the window closes.
function showSetupSaved(text) { $('#participant-setup-saved').textContent = text; $('#participant-setup-saved').hidden = false; }
function clearSetupSaved() { $('#participant-setup-saved').textContent = ''; $('#participant-setup-saved').hidden = true; }
function advanceSetupPerson() {
  setupPersonIndex++; participantDraft = null; participantDirty = false;
  if (setupPersonIndex < setupPeople.length) openSetupPerson();
  else $('#participant-dialog').close();
}
$('#setup-edit-people').addEventListener('click', () => {
  if (!['choice', 'ready'].includes(setupStep) || setupSubmitting) return;
  setupSubmitting = true;
  try {
    createSetupTeam();
    if (!setupPeople.length) { setupPeople = state.participants.map(p => p.id); setupPersonIndex = 0; }
    closeSetup(); openSetupPerson();
  } finally { setupSubmitting = false; }
});
$('#setup-generate').addEventListener('click', () => {
  if (!['choice', 'ready'].includes(setupStep) || setupSubmitting || !setupReadyToGenerate()) return;
  setupSubmitting = true;
  try {
    createSetupTeam(); setupPeople = []; setupPersonIndex = 0;
    closeSetup(); setupReviewPending = true; startSearch(true);
    $('#cancel').focus({ preventScroll: true });
  } finally { setupSubmitting = false; }
});
$('#setup-form').addEventListener('submit', event => {
  event.preventDefault();
  if (setupSubmitting || storageBlocked || !setupStep) return;
  if (setupStep === 'city') {
    const city = findCity($('#setup-city').value);
    if (!city) {
      $('#setup-city').setAttribute('aria-invalid', 'true');
      notify('Tria un municipi reconegut de la llista abans de continuar.', true); $('#setup-city').focus(); return;
    }
    setCity(city);
    if (state.participants.length) { closeSetup(); return; }
    renderSetup('team'); $('#setup-count').focus(); return;
  }
  if (!cityById(state.cityId)) { renderSetup('city'); $('#setup-city').focus(); return; }
  if (setupStep === 'choice' || setupStep === 'ready') return;
  const count = Number($('#setup-count').value);
  if (!Number.isInteger(count) || count < 1 || count > 100 || state.participants.length + count > 500) {
    $('#setup-count').setAttribute('aria-invalid', 'true');
    notify('Introdueix un nombre enter d’1 a 100 participants, fins a 500 en total.', true); $('#setup-count').focus(); return;
  }
  setupCount = count;
  renderSetup('choice'); $('#setup-edit-people').focus();
});

// `view` is the saved state, or the state with a live search preview in place of this month.
function printCalendar(participantId, view, preview) {
  const config = view.months[month], dates = monthDates(month), offset = (weekday(dates[0]) + 6) % 7;
  const cells = Array.from({ length: offset }, () => '<div class="print-day empty"></div>');
  const issueKeys = new Set(audit(view, month).map(i => slotKey(i.assignment)));
  // Like the screen, suggestions come from the saved schedule only, never from a preview.
  const monthSuggestions = participantId || preview ? [] : poolSuggestions(state, month);
  for (const date of dates) {
    const info = holidayDetails(date, config), slots = slotsForDate(date, config);
    const assigned = config.assignments.filter(a => a.date === date);
    const own = assigned.filter(a => !participantId || a.participantId === participantId);
    const stale = own.filter(a => !slots.some(s => slotKey(s) === slotKey(a)));
    const relevant = participantId ? own : [...slots, ...stale];
    const lines = relevant.map(s => {
      const a = participantId || stale.includes(s) ? s : assigned.find(a => slotKey(a) === slotKey(s));
      return `<div class="print-shift ${a ? '' : 'pending'} ${a && issueKeys.has(slotKey(a)) ? 'conflict' : ''}"><span class="print-kind">${shortKind(s.kind)}</span><span class="print-name">${a ? escape(personLabel(a.participantId)) : 'Sense cobrir'}</span>${a?.override ? '<span class="print-exception">!</span>' : ''}${a?.manual ? '<span class="print-manual">manual</span>' : ''}</div>`;
    }).join('');
    const { missing, overstaffed } = coverageStatus(date, assigned);
    const status = participantId ? own.length ? 'De guàrdia' : 'Sense guàrdia' : missing ? 'Cal cobrir' : 'Cobert';
    const colour = participantId ? `participant-day ${own.length ? 'participant-workday' : ''}` : overstaffed ? 'overstaffed' : missing ? 'unfilled' : 'covered';
    const badge = (info.label && info.label !== 'Cap de setmana' ? `<span class="print-holiday">${escape(info.label)}</span>` : '') + (holidayEve(state, date, config) ? '<span class="print-holiday eve">Vigília</span>' : '');
    const printSuggestions = monthSuggestions.filter(s => s.date === date);
    const suggestionLine = printSuggestions.length ? `<div class="print-suggestion">Suggeriment · ${escape(suggestionText(printSuggestions))}</div>` : '';
    cells.push(`<div class="print-day ${info.weekend ? 'weekend' : ''} ${info.local ? 'local-holiday' : ''} ${info.general ? 'public-holiday' : ''} ${colour} ${relevant.length >= 4 ? 'busy-day' : ''}" data-print-date="${date}"><div class="print-date"><strong>${Number(date.slice(-2))}</strong><span>${status}</span></div>${badge}${!participantId && overstaffed ? '<div class="print-coverage-warning">Excés de personal / cobertura solapada</div>' : ''}${!participantId && overstaffed && missing ? '<div class="print-coverage-warning">Falta cobertura</div>' : ''}${lines}${suggestionLine}</div>`);
  }
  while (cells.length % 7) cells.push('<div class="print-day empty"></div>');
  return `<div class="print-weekdays"><span class="print-weekend-heading">Cap de setmana</span>${['Dl', 'Dt', 'Dc', 'Dj', 'Dv', 'Ds', 'Dg'].map((d, i) => `<span class="print-weekday-name ${i >= 5 ? 'weekend' : ''}">${d}</span>`).join('')}</div><div class="print-calendar">${cells.join('')}</div>`;
}
function buildPrintReport() {
  const participantId = state.participants.some(p => p.id === calendarParticipantId) ? calendarParticipantId : null;
  const city = cityById(state.cityId), location = city ? `${city.name}, Catalunya` : 'Cap municipi seleccionat';
  // During a search the screen shows the unsaved preview, so the printout shows it too, labelled.
  const preview = Boolean(worker && latestProposal);
  const view = preview ? { ...state, months: { ...state.months, [month]: { ...state.months[month], assignments: latestProposal.assignments } } } : state;
  const issues = audit(view, month).filter(i => !participantId || i.assignment.participantId === participantId);
  const dataWarning = city && !cityYearAvailable(city.id, month.slice(0, 4)) ? (generalYearAvailable(city.id, month.slice(0, 4)) ? ' Les festes locals d’aquest any no són a les dades incloses; verifica les dates manuals.' : ' No hi ha festius oficials disponibles per a aquest any; verifica les dates manuals.') : '';
  const heading = participantId ? personLabel(participantId) : 'Tots els participants';
  const legend = participantId ? '<span class="print-key on-duty">De guàrdia</span><span class="print-key no-duty">Sense guàrdia</span>' : '<span class="print-key covered">Cobert</span><span class="print-key unfilled">Cal cobrir</span><span class="print-key overstaffed">Excés de personal / cobertura solapada</span>';
  $('#print-report').innerHTML = `<section class="print-page"><header class="print-header"><div><h1>Calendari de guàrdies</h1><p>${escape(location)} | ${escape(heading)}${preview ? ' | Proposta en curs, no desada' : ''}</p></div><h2>${escape(monthTitle(month))}</h2></header><div class="print-legend">${legend}</div>${printCalendar(participantId, view, preview)}<footer class="print-footer"><span>24h 09:00-09:00 l’endemà | Dia 09:00-21:00 | Nit 21:00-09:00 l’endemà | Europa/Madrid</span><span>${issues.length} avís(os) de normes.${issues.length ? ' Cal revisar les guàrdies marcades al planificador.' : ''}${escape(dataWarning)}</span></footer></section>`;
  $('#print-report').removeAttribute('aria-hidden');
}
$('#print').addEventListener('click', () => window.print());
window.addEventListener('beforeprint', buildPrintReport);
window.addEventListener('afterprint', () => { $('#print-report').replaceChildren(); $('#print-report').setAttribute('aria-hidden', 'true'); });
// Another tab saved or restarted this planner. Load its data instead of overwriting it with this
// tab's older copy on the next change. Names stay in this tab's memory for participants that still
// exist. Nothing is saved here: the other tab has just saved this exact data.
window.addEventListener('storage', event => {
  if (event.storageArea !== localStorage || (event.key !== null && event.key !== STORAGE_KEY)) return;
  const value = event.key === null ? null : event.newValue;
  const searching = Boolean(worker);
  if (worker) { worker.onmessage = null; worker.onerror = null; worker.terminate(); worker = null; }
  latestProposal = null; $('#search-status').textContent = ''; $('#search-status').hidden = true;
  clearPointer(); moving = null;
  setupPeople = []; setupPersonIndex = 0;
  for (const dialog of document.querySelectorAll('dialog[open]')) if (dialog.id !== 'setup-dialog') dialog.close();
  participantDraft = null; participantDirty = false; assignmentDrafts.clear(); splitChoices.clear(); selectedAssignmentKey = null;
  try {
    state = value === null ? emptyState() : parseBackup(value);
    storageBlocked = false;
  } catch {
    storageBlocked = true; busy(false); render();
    notify('Una altra pestanya ha desat dades que no es poden llegir. No s’han sobreescrit. Exporta aquesta sessió com a còpia o importa una còpia vàlida.', true);
    return;
  }
  if (value === null) { names.clear(); pactNames.clear(); month = todayMonth(); calendarParticipantId = null; }
  const ids = new Set(state.participants.map(p => p.id));
  for (const id of [...names.keys()]) if (!ids.has(id)) names.delete(id);
  if (!ids.has(selectedId)) selectedId = state.participants[0]?.id ?? null;
  busy(false); render();
  notify(`${value === null ? 'El planificador s’ha reiniciat en una altra pestanya.' : 'S’han carregat els canvis desats en una altra pestanya.'}${searching ? ' S’ha aturat la cerca en curs sense aplicar-la.' : ''}`);
  checkSetup();
});
ensureMonth(); selectedId = state.participants[0]?.id ?? null; render();
if (storageBlocked) $('#save-status').textContent = 'No desat · error en llegir l’emmagatzematge';
else $('#save-status').textContent = 'Només dades anònimes';
if (migratedShiftPermissions) save();
if (window.matchMedia('(max-width: 800px)').matches) $('#participant-panel').open = false;

checkSetup();
