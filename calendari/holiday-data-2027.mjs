// 2027 official holidays, entered by hand from published official pages (the Generalitat open
// data had no 2027 rows when checked). Only dates stated by these sources belong here; never
// predict or copy dates. Local holidays are listed only for municipalities whose 2027 dates were
// published; every other municipality has no 2027 local data yet.
export const HOLIDAY_DATA_2027 = {
  year: '2027',
  checkedOn: '2026-11-30',
  // Ordre EMT/52/2026, de 25 de març (DOGC 1.4.2026), as listed by the Departament d'Empresa i Treball.
  generalSource: 'https://treball.gencat.cat/ca/ambits/relacions_laborals/ci/calendari_laboral/calendari-festes-2027/',
  general: ['2027-01-01', '2027-01-06', '2027-03-26', '2027-03-29', '2027-05-01', '2027-06-24', '2027-09-11', '2027-10-12', '2027-11-01', '2027-12-06', '2027-12-08', '2027-12-25'],
  // "Al territori d'Aran, la festa del dia 29 de març (Pasqua Florida) queda substituïda per la de 17 de juny (Festa d'Aran)."
  aran: { remove: '2027-03-29', add: '2027-06-17' },
  // Ajuntament de Girona, Festes locals 2027 (acord del Ple de 13 de juliol).
  localSource: 'https://seu.girona.cat/portal/girona_ca/ajuntament/calendari/',
  cities: { '17079000': ['2027-07-26', '2027-10-29'] },
};
