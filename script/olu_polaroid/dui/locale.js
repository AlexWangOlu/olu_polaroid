'use strict';
(() => {
  const modules = document.currentScript.dataset.modules.split(' ');
  const pending = [];
  function buffer(event) {
    pending.push(event.data);
    event.stopImmediatePropagation();
  }
  window.addEventListener('message', buffer, true);
  async function load() {
    let locale = location.hash.slice(1);
    if (!locale) {
      const response = await fetch('https://' + GetParentResourceName() + '/cameraLocale', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}'
      });
      locale = (await response.json()).locale;
    }
    locale = locale === 'zh-CN' ? locale : 'en';
    const response = await fetch('../locales/' + locale + '.json');
    if (!response.ok) throw new Error('Cannot load camera locale ' + locale);
    const messages = await response.json();
    window.PolaroidText = key => messages[key] ?? key;
    window.PolaroidMarkup = key => PolaroidText(key).replace(/[&<>"']/g, char => (
      { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]
    ));
    document.documentElement.lang = locale;
    if (document.title) document.title = PolaroidText('handheld_album');
    await Promise.all(modules.map(name => new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.async = false;
      script.src = name;
      script.onload = resolve;
      script.onerror = () => reject(new Error('Cannot load ' + name));
      document.head.append(script);
    })));
  }
  load().then(() => {
    window.removeEventListener('message', buffer, true);
    for (const data of pending) window.dispatchEvent(new MessageEvent('message', { data }));
  }).catch(error => {
    console.error('[olu_polaroid]', error);
    window.removeEventListener('message', buffer, true);
  });
})();
