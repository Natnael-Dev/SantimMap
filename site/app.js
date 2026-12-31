/* The real app, built from lib/ by demo/build.sh. Nothing of it loads until someone asks. */
{
const $ = i => document.getElementById(i), box = $('phone'), got = $('got'), pop = $('pop'), start = $('start'), size = $('size');
const PARTS = { 'main.dart.js': .3, 'canvaskit.wasm': .5, 'sqlite3.wasm': .15 }; let minutes = 0, opened = 0, popT = 0, watch = 0, wait = 0;
const say = (title, text, ms = 7000) => { pop.querySelector('b').textContent = title; pop.querySelector('span').textContent = text; pop.classList.add('on'); clearTimeout(popT); popT = setTimeout(() => pop.classList.remove('on'), ms); };
const clock = () => { const t = Math.floor(860 + minutes + (Date.now() - opened) / 6e4); $('time').textContent = `${String(Math.floor(t / 60) % 24).padStart(2, '0')}:${String(t % 60).padStart(2, '0')}`; };

window.santimDatabase = 'app/sqlite3.wasm';
window.santimSay = (kind, title, text) => { // what the app tells the phone it runs on
  if (kind === 'ready') { clearInterval(watch); clearTimeout(wait); box.classList.remove('busy'); box.classList.add('live'); opened = Date.now(); clock(); setInterval(clock, 15000); todo.splice(0).forEach(f => f()); }
  else if (kind === 'sms') { got.querySelector('b').textContent = title === '127' ? 'Telebirr' : title; got.querySelector('p').textContent = text.replace(/\s+/g, ' '); }
  else if (kind === 'phone') say('Only on a phone', 'This part needs the installed app.', 4000);
  else say(title, text);
};
const fail = () => { clearInterval(watch); clearTimeout(wait); box.classList.remove('busy'); start.disabled = false; start.textContent = 'Try again'; size.textContent = 'It did not open. Check your connection.'; };

/* A phone screen is at least 340 wide; in a narrower frame the whole app is made smaller, not squeezed. */
const calmly = matchMedia('(prefers-reduced-motion:reduce)'), host = $('host'), fit = () => { const w = host.parentNode.clientWidth, h = host.parentNode.clientHeight, k = Math.min(1, w / 340); host.style.cssText = `width:${w / k}px;height:${h / k}px;transform:scale(${k})`; };
new ResizeObserver(fit).observe(host.parentNode); fit();
const todo = [], app = f => { if (innerWidth <= 860) box.scrollIntoView({ block: box.offsetHeight + 80 > innerHeight ? 'start' : 'nearest', behavior: calmly.matches ? 'auto' : 'smooth' }); if (box.classList.contains('live')) return f(); todo.push(f); if (!start.disabled) start.click(); }; // pressing any key also starts the app
start.onclick = async () => {
  start.disabled = true; start.textContent = 'Starting…'; size.textContent = 'Loading the app'; box.classList.add('busy'); box.style.setProperty('--k', .05);
  watch = setInterval(() => { let k = .05; const done = performance.getEntriesByType('resource').map(e => e.name); for (const p in PARTS) if (done.some(n => n.endsWith(p))) k += PARTS[p]; box.style.setProperty('--k', k); }, 250);
  wait = setTimeout(fail, 90000);
  try {
    if (!window._flutter?.loader) await new Promise((ok, no) => document.head.append(Object.assign(document.createElement('script'), { src: 'app/flutter.js', onload: ok, onerror: no })));
    _flutter.buildConfig = { engineRevision: 'local', builds: [{ compileTarget: 'dart2js', renderer: 'canvaskit', mainJsPath: 'main.dart.js' }], useLocalCanvasKit: true };
    await _flutter.loader.load({ config: { renderer: 'canvaskit', hostElement: $('host'), assetBase: 'app/', entrypointBaseUrl: 'app/', canvasKitBaseUrl: 'app/canvaskit/', fontFallbackBaseUrl: 'app/' },
      onEntrypointLoaded: async e => { try { await (await e.initializeEngine({ renderer: 'canvaskit', hostElement: $('host'), assetBase: 'app/', canvasKitBaseUrl: 'app/canvaskit/', fontFallbackBaseUrl: 'app/' })).runApp(); } catch (x) { console.error(x); fail(); } } });
  } catch (x) { console.error(x); fail(); }
};
for (const b of document.querySelectorAll('[data-sms]')) b.onclick = () => app(() => santimApp.message(b.dataset.sms));
$('late').onclick = () => app(() => { minutes = Math.max(minutes, 1081 - 860 - Math.floor((Date.now() - opened) / 6e4)); clock(); santimApp.evening(); });
const flip = (b, f) => b.onclick = () => { const on = b.getAttribute('aria-pressed') !== 'true'; b.setAttribute('aria-pressed', on); app(() => f(on)); };
flip($('am'), on => santimApp.set('lang', on ? 'am' : 'en'));
flip($('dark'), on => { santimApp.set('theme', on ? 'dark' : 'light'); box.classList.toggle('night', on); });
}
