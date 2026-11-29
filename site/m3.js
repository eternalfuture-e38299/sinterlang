// Material 3 Expressive theming with Google's official libraries.
// - @material/material-color-utilities: real tonal palettes / dynamic color
// - @material/web: official M3 web components (buttons, selects, switches…)
// Theme follows the OS preference; the seed color defaults to Google Blue and
// can be changed in the app bar. Everything degrades gracefully offline.

const DEFAULT_SEED = '#0b57d0'; // Material 3 blue
let MCU = null;
let schemeCache = null;

const kebab = (s) => s.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase();

export async function initMaterial(seedFromStorage) {
  try {
    MCU = await import('https://esm.sh/@material/material-color-utilities@0.3.0');
  } catch (e) {
    console.warn('material-color-utilities unavailable, using CSS fallback', e);
    return false;
  }
  const seed = seedFromStorage || DEFAULT_SEED;
  const update = () => {
    const dark = window.matchMedia('(prefers-color-scheme: dark)').matches;
    const theme = MCU.themeFromSourceColor(MCU.argbFromHex(seed));
    const scheme = dark ? theme.schemes.dark : theme.schemes.light;
    schemeCache = { dark, seed };
    const root = document.documentElement;
    root.dataset.theme = dark ? 'dark' : 'light';
    scheme.toJSON && Object.entries(scheme.toJSON()).forEach(([role, argb]) => {
      root.style.setProperty(`--md-sys-color-${kebab(role)}`, MCU.hexFromArgb(argb));
    });
    // Expressive shapes
    root.style.setProperty('--md-sys-shape-corner-extra-large', '32px');
    root.style.setProperty('--md-sys-shape-corner-large', '24px');
    root.style.setProperty('--md-sys-shape-corner-medium', '16px');
    root.style.setProperty('--md-sys-shape-corner-small', '8px');
    root.style.setProperty('--md-sys-shape-corner-full', '999px');
    // Map utility roles to the names used by the site stylesheet
    const map = {
      surface: 'surface', 'surface-container': 'surface-container',
      'surface-container-high': 'surface-container-high',
      'on-surface': 'on-surface', 'on-surface-variant': 'on-surface-variant',
      primary: 'primary', 'on-primary': 'on-primary',
      'primary-container': 'primary-container', 'on-primary-container': 'on-primary-container',
      secondary: 'secondary', 'secondary-container': 'secondary-container',
      tertiary: 'tertiary', outline: 'outline', error: 'error',
    };
    for (const [role, varName] of Object.entries(map)) {
      const v = root.style.getPropertyValue(`--md-sys-color-${role}`);
      if (v) root.style.setProperty(`--md-${varName}`, v.trim());
    }
  };
  update();
  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', update);
  return true;
}

export function currentThemeInfo() { return schemeCache; }
