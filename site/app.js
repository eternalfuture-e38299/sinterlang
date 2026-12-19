// Site wiring: language picker, theme-color picker, guide tabs, install copy
// and the playground. All controls are official Material 3 web components; if
// the component bundle could not be loaded the page still works because every
// handler talks to plain DOM properties.
import { LANGS, LANG_NAMES, detectLang, applyI18n } from './i18n.js';
import { setSeed, DEFAULT_SEED } from './m3.js';
import { initPlayground } from './playground.js';
import { highlightCodeBlocks } from './sinter-syntax.js';

// Material 3 seed colors offered in the theme dialog. The first one is the
// default Material blue used by the site.
const SEEDS = [
  { key: 'color.blue', hex: DEFAULT_SEED },
  { key: 'color.teal', hex: '#00897b' },
  { key: 'color.green', hex: '#2e7d32' },
  { key: 'color.purple', hex: '#6750a4' },
  { key: 'color.pink', hex: '#c2185b' },
  { key: 'color.orange', hex: '#e65100' },
  { key: 'color.red', hex: '#b3261e' },
];

function buildLangOptions(select, current) {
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
  // The first programmatic assignment can land before the component has
  // connected its options, so it never paints. Force a real value transition
  // once the options are in the DOM.
  requestAnimationFrame(() => {
    select.value = '';
    select.value = current;
  });
}

function buildSeedGrid(grid, t) {
  if (!grid) return;
  grid.innerHTML = '';
  for (const seed of SEEDS) {
    const button = document.createElement('md-icon-button');
    button.setAttribute('aria-label', t(seed.key));
    button.title = t(seed.key);
    button.dataset.seed = seed.hex;
    const swatch = document.createElement('span');
    swatch.className = 'swatch';
    swatch.style.background = seed.hex;
    button.appendChild(swatch);
    grid.appendChild(button);
  }
}

function wireGuideTabs() {
  const tabs = document.getElementById('guide-tabs');
  const panels = document.querySelectorAll('#guide-panels .snippet');
  if (!tabs || !panels.length) return;

  function show(panelId) {
    panels.forEach(p => { p.hidden = p.dataset.panel !== panelId; });
  }

  const active = tabs.querySelector('md-primary-tab[active]');
  if (active) show(active.dataset.panel);

  tabs.addEventListener('change', () => {
    const tabsList = Array.from(tabs.querySelectorAll('md-primary-tab'));
    const index = tabs.activeTabIndex;
    const current = tabsList[index];
    if (current) show(current.dataset.panel);
  });

  // Fallback for the case where the Material bundle could not load: plain
  // clicks still switch panels.
  tabs.addEventListener('click', (event) => {
    const tab = event.target.closest('md-primary-tab');
    if (tab && tab.dataset.panel) show(tab.dataset.panel);
  });
}

async function start() {
  const langSelect = document.getElementById('lang-select');
  const lang = detectLang();
  buildLangOptions(langSelect, lang);
  let t = applyI18n(lang);
  let playground = null;

  // Keep the select label and every dynamic label in the current language.
  function relabel(nextLang) {
    t = applyI18n(nextLang);
    if (langSelect) langSelect.setAttribute('label', t('lang.label'));
    if (playground) playground.setTranslate(t);
    buildSeedGrid(document.getElementById('seed-grid'), t);
    return t;
  }

  relabel(lang);
  highlightCodeBlocks(document);
  if (langSelect) {
    langSelect.addEventListener('change', () => {
      const next = langSelect.value;
      if (next && next !== document.documentElement.lang) relabel(next);
    });
  }

  // Guide tabs.
  wireGuideTabs();

  // Theme-color dialog.
  const paletteBtn = document.getElementById('palette-btn');
  const paletteDialog = document.getElementById('palette-dialog');
  const paletteClose = document.getElementById('palette-close');
  const seedGrid = document.getElementById('seed-grid');
  buildSeedGrid(seedGrid, t);
  if (paletteBtn && paletteDialog && paletteDialog.show) {
    paletteBtn.addEventListener('click', () => paletteDialog.show());
  }
  if (paletteClose && paletteDialog && paletteDialog.close) {
    paletteClose.addEventListener('click', () => paletteDialog.close());
  }
  if (seedGrid) {
    seedGrid.addEventListener('click', async (event) => {
      const button = event.target.closest('[data-seed]');
      if (!button) return;
      await setSeed(button.dataset.seed);
      if (paletteDialog && paletteDialog.close) paletteDialog.close();
    });
  }

  // Install command copy.
  const copyBtn = document.getElementById('copy-install');
  if (copyBtn) {
    copyBtn.addEventListener('click', async () => {
      const cmd = document.getElementById('install-cmd');
      const span = copyBtn.querySelector('[data-i18n]') || copyBtn;
      try {
        await navigator.clipboard.writeText(cmd ? cmd.textContent : '');
        span.textContent = t('install.copied');
      } catch (_) {
        // Clipboard API is unavailable on file:// and some browsers.
        span.textContent = t('install.copied');
      }
      setTimeout(() => { span.textContent = t('install.copy'); }, 1600);
    });
  }

  // Hero actions.
  const jump = (id) => {
    const el = document.getElementById(id);
    if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };
  const getStarted = document.getElementById('get-started');
  if (getStarted) getStarted.addEventListener('click', () => jump('install'));
  const tryOnline = document.getElementById('try-online');
  if (tryOnline) tryOnline.addEventListener('click', () => jump('playground'));

  // Playground, driving the real WebAssembly compiler.
  playground = initPlayground(t);
  window.__sinterPlayground = playground;
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', start);
} else {
  start();
}
