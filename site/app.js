import { LANGS, I18N, detectLang, applyI18n } from './i18n.js';
import { initPlayground } from './playground.js';
import { initWasm } from './wasm-compiler.js';
// Site wiring. Theme comes from the OS; colors come from Google's
// material-color-utilities (see m3.js). CDN failure degrades to CSS tokens.

async function start() {
  const lang = detectLang();
  const sel = document.getElementById('lang-select');

  function fillLanguages() {
    if (!sel) return;
    if (sel.tagName.toLowerCase() === 'md-outlined-select') {
      sel.innerHTML = LANGS.map(l => `<md-select-option value="${l}" ${l === lang ? 'selected' : ''}><div slot="headline">${l}</div></md-select-option>`).join('');
    } else {
      sel.innerHTML = '';
      LANGS.forEach(l => {
        const o = document.createElement('option'); o.value = l; o.textContent = l; sel.appendChild(o);
      });
      sel.value = lang;
    }
  }
  fillLanguages();
  applyI18n(lang);

  if (sel) sel.addEventListener('change', () => applyI18n(sel.value));

  const color = document.getElementById('theme-color');
  if (color) {
    color.value = localStorage.getItem('sinter-color') || '#0b57d0';
    color.addEventListener('input', async () => {
      localStorage.setItem('sinter-color', color.value);
      const m3 = await import('./m3.js');
      const seed = color.value;
      // Re-run dynamic color with the new seed while still following the OS scheme.
      const mod = await import('https://esm.sh/@material/material-color-utilities@0.3.0');
      const update = () => {
        const dark = matchMedia('(prefers-color-scheme: dark)').matches;
        const theme = mod.themeFromSourceColor(mod.argbFromHex(seed));
        const scheme = dark ? theme.schemes.dark : theme.schemes.light;
        const root = document.documentElement;
        Object.entries(scheme.toJSON()).forEach(([role, argb]) => {
          const k = role.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase();
          root.style.setProperty(`--md-sys-color-${k}`, mod.hexFromArgb(argb));
          root.style.setProperty(`--md-${k}`, mod.hexFromArgb(argb));
        });
      };
      update();
      m3.currentThemeInfo();
    });
  }

  const copy = document.getElementById('copy-install');
  if (copy) copy.addEventListener('click', async () => {
    const text = document.getElementById('install-cmd').textContent;
    try {
      await navigator.clipboard.writeText(text);
      const dict = I18N[sel.value] || I18N.en;
      copy.textContent = dict['install.copied'];
      setTimeout(() => { copy.textContent = dict['install.copy']; }, 1500);
    } catch (_) { /* clipboard may be unavailable on file:// */ }
  });

  const tabs = document.querySelectorAll('#guide-tabs .tab');
  tabs.forEach(tab => tab.addEventListener('click', () => {
    tabs.forEach(t => t.classList.remove('active'));
    tab.classList.add('active');
    document.querySelectorAll('#guide-panels .snippet').forEach(p => {
      p.hidden = p.dataset.panel !== tab.dataset.tab;
    });
  }));

  try { await initWasm(); } catch (_) { /* optional wasm backend */ }
  if (typeof initPlayground === 'function') {
    initPlayground((key) => (I18N[sel.value] || I18N.en)[key] || key);
  }
  sel.addEventListener('change', () => {
    if (typeof initPlayground === 'function') initPlayground((key) => (I18N[sel.value] || I18N.en)[key] || key);
  });
}

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", () => start());
else start();
