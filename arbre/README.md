# Arbre familiar

Visor de consulta amb zoom per a GitHub Pages. Les dades i la fotografia es distribueixen xifrades; la contrasenya no s'inclou al repositori.

## Estructura

- `index.html`: menú públic per triar la família. Només en mostra el cognom.
- `llop/` i `agramunt/`: pantalla d'accés (`index.html`) i arbre xifrat (`dades.xifrades.bin`) de cada família. Els genera `scripts/preparar.mjs`; no s'editen a mà.
- `acces.js`, `acces.css` i `icon.svg`: desxifrat al navegador i estils, compartits.
- `scripts/preparar.mjs`: prepara la versió de consulta d'una família. `scripts/reduir.py` en redueix les imatges i `scripts/acces.template.html` és la plantilla de l'accés.
- `local/`: arbres editables, dades, fotos i generadors de cada família. Aquesta carpeta està exclosa de Git i no es publica.

Cada família té la seva contrasenya i es pot actualitzar sense tocar l'altra. El xifrat és AES-256-GCM amb clau derivada amb PBKDF2-SHA256, i cada fitxer queda lligat a la seva família.

## Editar i preparar una actualització

1. Corregeix les dades a `local/<família>/` i regenera l’arbre amb `python arbre/local/<família>/genera_arbre.py --overwrite`.
2. Des de l'arrel del repositori, executa `node arbre/scripts/preparar.mjs llop` o `node arbre/scripts/preparar.mjs agramunt`. Demana la contrasenya dues vegades i no la desa. Cal Python amb Pillow.
3. Revisa i prova els canvis abans de publicar-los. El programa només desa el document xifrat i la pantalla d'accés; no copia dades personals en clar al repositori.

Les imatges es redueixen a 1.600 px de costat, en WebP i amb una compressió més forta, només a la versió web; el document es comprimeix amb gzip abans de xifrar-lo. Si alguna necessita més detall, s'indica a `local/<família>/web.toml`.

Per automatitzar proves locals es pot utilitzar `--password-stdin`, passant la contrasenya per l'entrada estàndard. No la passis com a argument de línia d'ordres ni l'afegeixis a cap fitxer versionat.

`node arbre/tests/verificar.mjs` prepara els dos arbres a `tmp/` amb contrasenyes inventades i comprova el menú, la separació entre famílies, el xifrat, la integritat, les imatges, les exclusions de Git i el flux complet al navegador. No necessita cap contrasenya real. Utilitza Playwright amb Microsoft Edge; es pot seleccionar un altre navegador amb `BROWSER_EXECUTABLE`. `ARBRE_LOCAL` li fa provar els arbres d'una altra carpeta, com un worktree de `local/`.

GitHub Pages només publica els fitxers permesos a `tools/releases/pages.mjs`; una família nova s'ha d'afegir allà, a `FAMILIES` de `preparar.mjs` i al menú.

La publicació a GitHub es fa només després d'una petició explícita de push, d'acord amb `AGENTS.md`. El visor estarà disponible a `/ai-public-utils/arbre/` quan es publiqui el canvi.

## Protecció i límits

GitHub Pages només serveix fitxers estàtics. Per això l'accés protegeix el contingut amb xifrat, en lloc d'amagar dades en clar darrere d'un formulari. La contrasenya i la clau es mantenen en memòria mentre s'obre el document; no es guarden al navegador.

La versió pública no inclou controls d'edició ni cap servei d'escriptura. Qui coneix la contrasenya pot consultar i copiar el contingut desxifrat. El xifrat no impedeix provar contrasenyes fora de línia; una contrasenya llarga i imprevisible ofereix més protecció.
