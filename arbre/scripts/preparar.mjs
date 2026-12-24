import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { randomBytes, pbkdf2Sync, createCipheriv, createDecipheriv, createHash } from 'node:crypto';
import { gzipSync, gunzipSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { resolve, dirname } from 'node:path';

const directory = resolve(dirname(fileURLToPath(import.meta.url)), '..');
export const ITERATIONS = 600_000;
export const FAMILIES = { llop: 'Llop', agramunt: 'Agramunt' };
// Cada fitxer queda lligat a la seva família: no es pot servir un arbre en lloc d'un altre.
export const aad = family => Buffer.from(`family-tree-v2:${family}`);

function replaceRange(source, start, end, replacement = '') {
  const first = source.indexOf(start);
  const last = source.indexOf(end, first + start.length);
  if (first < 0 || last < 0 || source.indexOf(start, first + 1) >= 0) {
    throw new Error(`El format de l'editor ha canviat. Cal revisar la conversió de consulta: ${start}`);
  }
  return source.slice(0, first) + replacement + source.slice(last);
}

export function readOnlyDocument(source) {
  if (!source.includes('id="tree-data"')) throw new Error('El document no conté un arbre amb zoom.');
  // El navegador normalitza els salts de línia abans de calcular el hash CSP.
  let result = source.replace(/\r\n?/g, '\n');
  result = result.replace('<span class="status" id="status" aria-live="polite"></span>', '');
  result = result.replace('<button class="primary" id="save">Desar còpia</button>', '');
  result = result.replaceAll('Clica una persona per editar', 'Clica una persona per consultar');
  result = result.replaceAll('Clica per editar', 'Clica per consultar');
  result = result.replaceAll('. Editar.', '. Consultar.');
  result = result.replace('aria-label="Editar persona"', 'aria-label="Consultar persona"');
  result = result.replace('<h2>Editar persona</h2>', '<h2>Fitxa familiar</h2>');
  // Dins d'un iframe el navegador bloqueja autofocus; el visor ja dona el focus quan obre la fitxa.
  result = result.replace('aria-label="Tancar" autofocus>', 'aria-label="Tancar">');
  // Els arbres generats amb la plantilla actual ja són de consulta: llavors només es comprova.
  if (result.includes('id="applyEdit"') || result.includes('id="save"')) {
    if (result.includes('<details id="personEdit">')) {
      result = replaceRange(result, '    <details id="personEdit">', '    <div id="relations"></div>');
      result = replaceRange(result, "    $('personEdit').open=false;", '    const relations=');
    } else {
      result = replaceRange(result, '    <label for="personName">', '    <div id="relations"></div>',
        '    <h3 id="detailName"></h3><p id="detailDate"></p><p id="detailNote"></p>\n');
      result = replaceRange(result, '    const p=people.get(id);selected=id;', '    const relations=',
        "    const p=people.get(id);selected=id;$('detailName').textContent=p.name;$('detailDate').textContent=p.date||'Sense data transcrita';$('detailNote').textContent=p.note;\n");
    }
    result = result.replace(', dirty=false', '');
    result = replaceRange(result, '  function markDirty(){', '  function updateCamera(){');
    result = result.replace(";$('cancelEdit').onclick=closeDrawer", '');
    result = replaceRange(result, "  $('applyEdit').onclick=()=>{", "  $('minus').onclick=");
    result = replaceRange(result, "  $('save').onclick=()=>{", '  const observer=');
  }
  const forbidden = ['id="save"', 'applyEdit', 'personName', 'personDate', 'personNote',
    'cancelEdit', 'markDirty', 'contenteditable', 'Desar còpia', 'a.download', 'beforeunload'];
  if (forbidden.some(value => result.includes(value))) {
    throw new Error('La conversió encara conté controls o instruccions d’edició.');
  }
  return result;
}

// Format binari: sal (16 bytes), IV (12), text xifrat i etiqueta d'autenticació (16).
export function encryptDocument(html, password, family) {
  if (!password) throw new Error('Cal una contrasenya no buida.');
  const salt = randomBytes(16), iv = randomBytes(12);
  const key = pbkdf2Sync(password, salt, ITERATIONS, 32, 'sha256');
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  cipher.setAAD(aad(family));
  const result = Buffer.concat([salt, iv, cipher.update(gzipSync(html, { level: 9 })), cipher.final(), cipher.getAuthTag()]);
  key.fill(0);
  return result;
}

export function decryptDocument(bytes, password, family) {
  const key = pbkdf2Sync(password, bytes.subarray(0, 16), ITERATIONS, 32, 'sha256');
  const decipher = createDecipheriv('aes-256-gcm', key, bytes.subarray(16, 28));
  decipher.setAAD(aad(family));
  decipher.setAuthTag(bytes.subarray(-16));
  try {
    // El document va comprimit amb gzip; els fitxers preparats abans, no.
    const text = Buffer.concat([decipher.update(bytes.subarray(28, -16)), decipher.final()]);
    return (text[0] === 0x1f && text[1] === 0x8b ? gunzipSync(text) : text).toString('utf8');
  }
  finally { key.fill(0); }
}

export function scriptHashes(html) {
  return [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)]
    .map(match => "'sha256-" + createHash('sha256').update(match[1]).digest('base64') + "'");
}

async function readStdin() {
  let input = '';
  for await (const chunk of process.stdin) input += chunk;
  return input.replace(/\r?\n$/, '');
}

function askHidden(label) {
  if (!process.stdin.isTTY) throw new Error('Utilitza --password-stdin quan no hi ha terminal interactiu.');
  process.stderr.write(label);
  process.stdin.setRawMode(true);
  process.stdin.setEncoding('utf8');
  process.stdin.resume();
  return new Promise((resolvePassword, reject) => {
    let password = '';
    const cleanup = () => { process.stdin.setRawMode(false); process.stdin.pause(); process.stdin.off('data', onData); process.stderr.write('\n'); };
    const onData = chunk => {
      for (const character of chunk) {
        if (character === '\u0003') { cleanup(); reject(new Error('Operació cancel·lada.')); return; }
        if (character === '\r' || character === '\n') { cleanup(); resolvePassword(password); return; }
        if (character === '\u007f' || character === '\b') password = password.slice(0, -1);
        else if (character >= ' ') password += character;
      }
    };
    process.stdin.on('data', onData);
  });
}

async function getPassword(family) {
  const password = await askHidden(`Contrasenya de la família ${FAMILIES[family]} (entrada oculta): `);
  if (!password) throw new Error('Cal una contrasenya no buida.');
  if (await askHidden('Torna-la a escriure: ') !== password) {
    throw new Error('Les dues contrasenyes no coincideixen. No s’ha canviat res.');
  }
  return password;
}

async function reducedDocument(source, family) {
  const { stdout, stderr } = await promisify(execFile)('python', ['-I', resolve(directory, 'scripts/reduir.py'), source,
    resolve(directory, 'local', family, 'web.toml')],
  { encoding: 'utf8', maxBuffer: 512 * 1024 * 1024, windowsHide: true });
  process.stderr.write(stderr);
  return stdout;
}

export async function prepare(family, password, { source, output } = {}) {
  const html = readOnlyDocument(await reducedDocument(
    source ?? resolve(directory, 'local', family, 'arbre-genealogic.html'), family));
  const bytes = encryptDocument(html, password, family);
  if (decryptDocument(bytes, password, family) !== html) throw new Error('El fitxer xifrat no s’ha pogut verificar.');
  const template = await readFile(resolve(directory, 'scripts/acces.template.html'), 'utf8');
  const index = template.replace('@@SCRIPT_HASHES@@', scriptHashes(html).join(' '))
    .replaceAll('@@FAMILY@@', family).replaceAll('@@NAME@@', FAMILIES[family]);
  const destination = resolve(output ?? directory, family);
  await mkdir(destination, { recursive: true });
  await writeFile(resolve(destination, 'dades.xifrades.bin'), bytes);
  await writeFile(resolve(destination, 'index.html'), index, 'utf8');
  return { html, size: bytes.length };
}

async function main() {
  const args = process.argv.slice(2), family = args[0];
  if (!Object.hasOwn(FAMILIES, family ?? '')) {
    throw new Error(`Ús: node arbre/scripts/preparar.mjs <${Object.keys(FAMILIES).join('|')}> [--password-stdin]`);
  }
  const password = args.includes('--password-stdin') ? await readStdin() : await getPassword(family);
  const { size } = await prepare(family, password);
  console.log(`Arbre ${FAMILIES[family]} preparat i verificat a arbre/${family}/ (${(size / 1e6).toFixed(1)} MB). No s’ha publicat res.`);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
