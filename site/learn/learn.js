// Learn pages: language picker, translations, guide table of contents and
// copy buttons. Shared language choice is stored by applyI18n().
import {
  LANGS, LANG_NAMES, detectLang, applyLearnI18n,
} from './learn-i18n.js';

let currentLang = 'en';
let currentT = (k) => k;
const copyButtons = [];

function buildLangSelect(select, current) {
  if (!select) return;
  select.innerHTML = '';
  for (const code of LANGS) {
    const opt = document.createElement('md-select-option');
    opt.value = code;
    opt.selected = code === current;
    const headline = document.createElement('div');
    headline.slot = 'headline';
    headline.textContent = LANG_NAMES[code] || code;
    opt.appendChild(headline);
    select.appendChild(opt);
  }
  select.value = current;
  // As on the home page, force a real value transition after the options have
  // connected so the Material select paints the detected language.
  requestAnimationFrame(() => {
    select.value = '';
    select.value = current;
  });
}

function updateCopyButtons() {
  for (const entry of copyButtons) {
    if (entry.busy) continue;
    entry.button.textContent = currentT('ui.copy');
  }
}

function setLang(lang) {
  currentT = applyLearnI18n(lang);
  currentLang = lang;
  updateCopyButtons();
}

function wireSidebar() {
  const links = [...document.querySelectorAll('.learn-sidebar a[href^="#"]')];
  if (!links.length) return;
  const byId = new Map(links.map(a => [a.getAttribute('href').slice(1), a]));
  const sections = links.map(a => document.getElementById(a.getAttribute('href').slice(1))).filter(Boolean);
  const setActive = () => {
    let current = sections[0];
    for (const s of sections) {
      if (s.getBoundingClientRect().top <= 120) current = s;
    }
    links.forEach(a => a.classList.toggle('active', current && a === byId.get(current.id)));
  };
  addEventListener('scroll', setActive, { passive: true });
  setActive();
}

function wireCopyButtons() {
  for (const pre of document.querySelectorAll('.lesson pre')) {
    const btn = document.createElement('button');
    btn.className = 'copy';
    btn.type = 'button';
    btn.textContent = currentT('ui.copy');
    const entry = { button: btn, busy: false };
    copyButtons.push(entry);
    btn.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(pre.querySelector('code')?.textContent || pre.textContent);
        entry.busy = true;
        btn.textContent = currentT('ui.copied');
        setTimeout(() => {
          entry.busy = false;
          btn.textContent = currentT('ui.copy');
        }, 1200);
      } catch (_) {
        entry.busy = true;
        btn.textContent = currentT('ui.select');
        setTimeout(() => {
          entry.busy = false;
          btn.textContent = currentT('ui.copy');
        }, 1200);
      }
    });
    pre.appendChild(btn);
  }
}

function initLearn() {
  const select = document.getElementById('lang-select');
  const lang = detectLang();
  buildLangSelect(select, lang);
  setLang(lang);
  if (select) {
    select.addEventListener('change', () => {
      const next = select.value;
      if (next && next !== currentLang) setLang(next);
    });
  }
  wireSidebar();
  wireCopyButtons();
  updateCopyButtons();
}

async function boot() {
  // Use the same official Material 3 Expressive components and dynamic color
  // theme as the home page. Failures leave the CSS fallback usable offline.
  try { await import('https://esm.sh/@material/web@2.3.0/all.js'); }
  catch (_) { /* offline: CSS fallback keeps the page usable */ }
  try {
    const { initMaterial } = await import('../m3.js');
    await initMaterial();
  } catch (_) { /* theme utilities unavailable; keep static tokens */ }
  initLearn();
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', boot, { once: true });
} else {
  boot();
}
