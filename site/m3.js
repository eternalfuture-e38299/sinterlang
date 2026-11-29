// Material 3 Expressive theming built on Google's official
// `@material/material-color-utilities`. The seed color defaults to Material
// blue; the light/dark scheme always follows the operating system.
const DEFAULT_SEED = '#0b57d0';
const STORAGE_KEY = 'sinter-seed';

let mcu = null;
let currentSeed = DEFAULT_SEED;
let scheme = null;

const kebab = (s) => s.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase();

async function loadUtilities() {
  if (!mcu) {
    mcu = await import('https://esm.sh/@material/material-color-utilities@0.3.0');
  }
  return mcu;
}

function applyScheme(seed, dark) {
  const theme = mcu.themeFromSourceColor(mcu.argbFromHex(seed));
  const s = dark ? theme.schemes.dark : theme.schemes.light;
  scheme = s;
  const root = document.documentElement;
  root.dataset.theme = dark ? 'dark' : 'light';
  root.style.colorScheme = dark ? 'dark' : 'light';
  const json = s.toJSON ? s.toJSON() : {};
  for (const [role, argb] of Object.entries(json)) {
    root.style.setProperty(`--md-sys-color-${kebab(role)}`, mcu.hexFromArgb(argb));
  }
}

const media = window.matchMedia('(prefers-color-scheme: dark)');

export async function initMaterial() {
  const saved = localStorage.getItem(STORAGE_KEY);
  currentSeed = saved || DEFAULT_SEED;
  try {
    await loadUtilities();
    applyScheme(currentSeed, media.matches);
    media.addEventListener('change', (e) => applyScheme(currentSeed, e.matches));
    return true;
  } catch (err) {
    console.warn('material-color-utilities unavailable; using CSS fallback', err);
    document.documentElement.dataset.theme = media.matches ? 'dark' : 'light';
    return false;
  }
}

export async function setSeed(seed) {
  currentSeed = seed;
  localStorage.setItem(STORAGE_KEY, seed);
  await loadUtilities();
  applyScheme(currentSeed, media.matches);
}

export function getSeed() { return currentSeed; }
export function isDark() { return document.documentElement.dataset.theme === 'dark'; }
export function getScheme() { return scheme; }
export { DEFAULT_SEED };