// Site wiring: language, M3E theme color, dark mode, copy button, guide tabs.

function hexToHsl(hex) {
  const m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex.trim());
  if (!m) return [258, 48, 48];
  let r = parseInt(m[1],16)/255, g = parseInt(m[2],16)/255, b = parseInt(m[3],16)/255;
  const max = Math.max(r,g,b), min = Math.min(r,g,b), d = max-min;
  let h = 0, s = 0, l = (max+min)/2;
  if (d !== 0) {
    s = d / (1 - Math.abs(2*l-1));
    if (max === r) h = 60 * (((g-b)/d) % 6);
    else if (max === g) h = 60 * ((b-r)/d + 2);
    else h = 60 * ((r-g)/d + 4);
  }
  if (h < 0) h += 360;
  return [h, Math.round(s*100), Math.round(l*100)];
}

function applySeed(hex) {
  const [h, s] = hexToHsl(hex);
  const dark = document.documentElement.dataset.theme === 'dark';
  const root = document.documentElement.style;
  const set = (k, v) => root.setProperty(k, v);
  const cl = (x) => Math.max(0, Math.min(100, x));
  set('--md-primary', `hsl(${h} ${cl(s)}% ${dark ? 78 : 40}%)`);
  set('--md-on-primary', `hsl(${h} ${cl(s)}% ${dark ? 16 : 99}%)`);
  set('--md-primary-container', `hsl(${h} ${cl(s)}% ${dark ? 30 : 91}%)`);
  set('--md-on-primary-container', `hsl(${h} ${cl(s)}% ${dark ? 94 : 18}%)`);
  set('--md-secondary', `hsl(${(h+18)%360} ${cl(s*0.42)}% ${dark ? 78 : 43}%)`);
  set('--md-secondary-container', `hsl(${(h+18)%360} ${cl(s*0.42)}% ${dark ? 26 : 92}%)`);
  set('--md-tertiary', `hsl(${(h+48)%360} ${cl(s*0.65)}% ${dark ? 76 : 44}%)`);
}

document.addEventListener('DOMContentLoaded', () => {
  const lang = detectLang();
  applyI18n(lang);
  const sel = document.getElementById('lang-select');
  LANGS.forEach(l => {
    const o = document.createElement('option');
    o.value = l; o.textContent = l;
    sel.appendChild(o);
  });
  sel.value = lang;
  sel.addEventListener('change', () => applyI18n(sel.value));

  const themeBtn = document.getElementById('theme-toggle');
  const savedTheme = localStorage.getItem('sinter-theme') || 'light';
  document.documentElement.dataset.theme = savedTheme;
  function updateThemeBtn() {
    const dict = I18N[sel.value] || I18N.en;
    themeBtn.textContent = document.documentElement.dataset.theme === 'dark' ? dict['theme.light'] : dict['theme.dark'];
  }
  updateThemeBtn();
  themeBtn.addEventListener('click', () => {
    const next = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    localStorage.setItem('sinter-theme', next);
    applySeed(document.getElementById('theme-color').value);
    updateThemeBtn();
  });

  const color = document.getElementById('theme-color');
  const savedColor = localStorage.getItem('sinter-color') || '#6750a4';
  color.value = savedColor;
  applySeed(savedColor);
  color.addEventListener('input', () => {
    localStorage.setItem('sinter-color', color.value);
    applySeed(color.value);
  });

  const copy = document.getElementById('copy-install');
  copy.addEventListener('click', async () => {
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

  if (typeof initPlayground === 'function') {
    initPlayground((key) => (I18N[sel.value] || I18N.en)[key] || key);
  }
  // Re-apply translations on language change so playground runtime labels follow.
  sel.addEventListener('change', () => {
    if (typeof initPlayground === 'function') initPlayground((key) => (I18N[sel.value] || I18N.en)[key] || key);
  });
});
