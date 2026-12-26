(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  let documentUrl = null;
  const lockedTitle = document.title;
  function closeTree() {
    if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
    document.querySelector('.viewer-bar').hidden = false;
    $('tree').removeAttribute('src');
    if (documentUrl) URL.revokeObjectURL(documentUrl);
    documentUrl = null;
    $('viewer').hidden = true;
    $('login').hidden = false;
    $('password').value = '';
    $('password').type = 'password';
    $('toggle').textContent = 'Mostrar';
    $('toggle').setAttribute('aria-pressed', 'false');
    $('message').textContent = '';
    document.title = lockedTitle;
    $('password').focus();
  }
  $('toggle').addEventListener('click', () => {
    const show = $('password').type === 'password';
    $('password').type = show ? 'text' : 'password';
    $('toggle').textContent = show ? 'Amagar' : 'Mostrar';
    $('toggle').setAttribute('aria-pressed', String(show));
  });
  $('unlock').addEventListener('submit', async event => {
    event.preventDefault();
    if ($('submit').disabled) return;
    if (!window.crypto?.subtle || !window.DecompressionStream) {
      $('message').textContent = 'Obre aquesta pàgina amb HTTPS en un navegador actualitzat.';
      return;
    }
    const password = $('password').value;
    $('password').value = '';
    $('submit').disabled = true;
    $('message').textContent = 'Obrint l’arbre…';
    try {
      const response = await fetch('./dades.xifrades.bin', { cache: 'no-store', credentials: 'omit' });
      if (!response.ok) throw new Error('network');
      // Format de scripts/preparar.mjs: sal (16 bytes), IV (12), text xifrat amb l'etiqueta.
      const payload = new Uint8Array(await response.arrayBuffer());
      if (payload.length < 45) throw new Error('format');
      const material = await crypto.subtle.importKey('raw', new TextEncoder().encode(password), 'PBKDF2', false, ['deriveKey']);
      const key = await crypto.subtle.deriveKey({ name: 'PBKDF2', salt: payload.subarray(0, 16), iterations: 600000, hash: 'SHA-256' }, material,
        { name: 'AES-GCM', length: 256 }, false, ['decrypt']);
      const plaintext = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: payload.subarray(16, 28), additionalData: new TextEncoder().encode(`family-tree-v2:${document.body.dataset.family}`), tagLength: 128 }, key, payload.subarray(28));
      // El document va comprimit amb gzip; els fitxers preparats abans, no.
      const start = new Uint8Array(plaintext, 0, 2);
      const page = start[0] === 0x1f && start[1] === 0x8b
        ? await new Response(new Blob([plaintext]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer() : plaintext;
      documentUrl = URL.createObjectURL(new Blob([page], { type: 'text/html;charset=utf-8' }));
      $('tree').src = documentUrl;
      $('viewer').hidden = false;
      $('login').hidden = true;
      $('message').textContent = '';
      document.title = lockedTitle.replace('Accés protegit', 'Consulta');
      $('tree').focus();
    } catch (error) {
      $('message').textContent = error.name === 'OperationError'
        ? 'Contrasenya incorrecta. Torna-ho a provar.'
        : 'No s’ha pogut obrir l’arbre. Comprova la connexió i torna-ho a provar.';
      $('password').focus();
    } finally {
      $('submit').disabled = false;
    }
  });
  $('lock').addEventListener('click', closeTree);
  // L'arbre porta el botó de tancar a la seva capçalera i ho avisa: la barra només queda per als arbres preparats abans.
  window.addEventListener('message', event => {
    if (event.source !== $('tree').contentWindow || $('viewer').hidden) return;
    if (event.data === 'arbre-a-punt') document.querySelector('.viewer-bar').hidden = true;
    if (event.data === 'tancar-arbre') closeTree();
  });
  window.addEventListener('pagehide', () => { if (documentUrl) URL.revokeObjectURL(documentUrl); });
  window.addEventListener('pageshow', event => { if (event.persisted) closeTree(); });
})();
