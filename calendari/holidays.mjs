import { HOLIDAY_DATA } from './holiday-data.mjs?v=65eb714c1bdb';
import { HOLIDAY_DATA_2027 } from './holiday-data-2027.mjs?v=9d518f6d56f6';

export { HOLIDAY_DATA };
const normalize = value => String(value).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim().replace(/\s+/g, ' ');
const nameCounts = new Map();
for (const entry of Object.values(HOLIDAY_DATA.cities)) nameCounts.set(entry.name, (nameCounts.get(entry.name) ?? 0) + 1);
// The municipality list comes from the generated open-data snapshot.
export const CITIES = Object.entries(HOLIDAY_DATA.cities).map(([id, entry]) => ({ id, name: entry.name, label: nameCounts.get(entry.name) > 1 ? `${entry.name} (${id})` : entry.name })).sort((a, b) => a.name.localeCompare(b.name, 'ca'));
const cityMap = new Map(CITIES.map(city => [city.id, city]));

// One entry per year with published official data. `complete` means every municipality's local
// dates are included; otherwise only the listed municipalities have local dates for that year.
// `aran` holds the year's published Aran substitution (one general date replaced by Aran Day).
const YEARS = new Map([
  [HOLIDAY_DATA.year, {
    general: new Set(HOLIDAY_DATA.general), complete: true,
    aran: { remove: `${HOLIDAY_DATA.year}-12-26`, add: `${HOLIDAY_DATA.year}-06-17` },
    cities: new Map(Object.entries(HOLIDAY_DATA.cities).map(([id, city]) => [id, new Set(city.dates)])),
    generalSource: HOLIDAY_DATA.generalSource, localSource: HOLIDAY_DATA.localSource,
  }],
  [HOLIDAY_DATA_2027.year, {
    general: new Set(HOLIDAY_DATA_2027.general), complete: false, aran: HOLIDAY_DATA_2027.aran,
    cities: new Map(Object.entries(HOLIDAY_DATA_2027.cities).map(([id, dates]) => [id, new Set(dates)])),
    generalSource: HOLIDAY_DATA_2027.generalSource, localSource: HOLIDAY_DATA_2027.localSource,
  }],
]);
export const OFFICIAL_YEARS = [...YEARS.keys()].sort();
// All settlements sharing these INE municipality prefixes are in Aran.
const ARAN = new Set(['25025', '25031', '25045', '25057', '25059', '25063', '25121', '25243', '25247']);
// Names by full date: Easter and weekend substitutions differ every year. A test checks that
// every general date of every year has a name.
export const PUBLIC_NAMES = {
  '2026-01-01': 'Cap d’Any', '2026-01-06': 'Reis', '2026-04-03': 'Divendres Sant',
  '2026-04-06': 'Dilluns de Pasqua Florida', '2026-05-01': 'Festa del Treball', '2026-06-17': 'Festa d’Aran',
  '2026-06-24': 'Sant Joan', '2026-08-15': 'L’Assumpció', '2026-09-11': 'Diada Nacional de Catalunya',
  '2026-10-12': 'Festa Nacional d’Espanya', '2026-12-08': 'La Immaculada', '2026-12-25': 'Nadal', '2026-12-26': 'Sant Esteve',
  '2027-01-01': 'Cap d’Any', '2027-01-06': 'Reis', '2027-03-26': 'Divendres Sant',
  '2027-03-29': 'Dilluns de Pasqua Florida', '2027-05-01': 'Festa del Treball', '2027-06-17': 'Festa d’Aran',
  '2027-06-24': 'Sant Joan', '2027-09-11': 'Diada Nacional de Catalunya', '2027-10-12': 'Festa Nacional d’Espanya',
  '2027-11-01': 'Tots Sants', '2027-12-06': 'Dia de la Constitució', '2027-12-08': 'La Immaculada', '2027-12-25': 'Nadal',
};
export function cityById(id) { return cityMap.get(id) ?? null; }
export function findCity(text) {
  const query = normalize(text);
  const exact = CITIES.filter(city => normalize(city.label) === query || normalize(city.id) === query);
  if (exact.length === 1) return exact[0];
  const byName = CITIES.filter(city => normalize(city.name) === query);
  return byName.length === 1 ? byName[0] : null;
}
const yearData = year => YEARS.get(String(year)) ?? null;
// Catalonia-wide dates are published for this year.
export function generalYearAvailable(cityId, year) { return Boolean(cityById(cityId)) && Boolean(yearData(year)); }
// This municipality's local dates are published for this year.
export function localYearAvailable(cityId, year) {
  const data = yearData(year);
  return Boolean(cityById(cityId)) && Boolean(data) && (data.complete || data.cities.has(cityId));
}
// Both general and local dates are available.
export function cityYearAvailable(cityId, year) { return generalYearAvailable(cityId, year) && localYearAvailable(cityId, year); }
export function localDatesFor(cityId, year) { return [...(yearData(year)?.cities.get(cityId) ?? [])].sort(); }
export function holidaySources(year) { const d = yearData(year); return d ? { general: d.generalSource, local: d.localSource } : null; }
export function isLocalHoliday(cityId, date) { return yearData(date.slice(0, 4))?.cities.get(cityId)?.has(date) ?? false; }
export function isGeneralHoliday(cityId, date) {
  if (!generalYearAvailable(cityId, date.slice(0, 4))) return false;
  const data = yearData(date.slice(0, 4));
  if (ARAN.has(cityId.slice(0, 5)) && data.aran) {
    if (date === data.aran.remove) return false;
    if (date === data.aran.add) return true;
  }
  return data.general.has(date);
}
export function isOfficialHoliday(cityId, date) { return isLocalHoliday(cityId, date) || isGeneralHoliday(cityId, date); }
export function holidayDetails(date, config) {
  const local = isLocalHoliday(config.cityId, date), general = isGeneralHoliday(config.cityId, date);
  const manual = config.holidays.includes(date);
  const weekend = [0, 6].includes(new Date(`${date}T12:00:00Z`).getUTCDay());
  return { local, general, manual, weekend,
    label: local ? 'Festa local' : general ? 'Festa oficial' : manual ? 'Festiu afegit' : weekend ? 'Cap de setmana' : '',
    name: local ? `Festa local · ${cityById(config.cityId).name}` : general ? PUBLIC_NAMES[date] ?? 'Festa oficial' : manual ? 'Festiu afegit manualment' : weekend ? 'Cap de setmana' : '',
  };
}
