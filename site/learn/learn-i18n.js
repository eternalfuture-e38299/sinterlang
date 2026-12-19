// Learn-page localization runtime: 19 languages, shared selection with the
// homepage, protected inline-HTML slots and page-specific meta text.
import { LANGS, LANG_NAMES, RTL_LANGS, detectLang, applyI18n } from '../i18n.js';
import { LEARN_SLOTS, LEARN_SOURCE_TEMPLATES } from './learn-templates.js';
import en from './locales/en.js';
import zhCN from './locales/zh-CN.js';
import zhTW from './locales/zh-TW.js';
import ja from './locales/ja.js';
import ko from './locales/ko.js';
import de from './locales/de.js';
import fr from './locales/fr.js';
import es from './locales/es.js';
import pt from './locales/pt.js';
import ru from './locales/ru.js';
import it from './locales/it.js';
import ar from './locales/ar.js';
import hi from './locales/hi.js';
import tr from './locales/tr.js';
import vi from './locales/vi.js';
import th from './locales/th.js';
import id from './locales/id.js';
import nl from './locales/nl.js';
import pl from './locales/pl.js';

const LEARN_LOCALES = {
  en, 'zh-CN': zhCN, 'zh-TW': zhTW, ja, ko, de, fr, es, pt, ru, it, ar, hi, tr, vi, th, id, nl, pl,
};

// Page-level metadata strings. They live outside the annotated course keys so
// the visible lesson templates stay translator-friendly.
const LEARN_EXTRA_EN = {
  'meta.index.desc': 'Learn the complete Sinter language in twenty short chapters, from your first program to a stable shared-library ABI.',
  'meta.guide.desc': 'A complete, self-contained Sinter course: types, control flow, classes, generics, errors, annotations, compile-time code, C interop, shared libraries, async, the standard library and tooling.',
};

function escapeHtml(s) {
  return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

function placeholderSignature(template) {
  return (String(template).match(/\{\d+\}/g) || []).slice().sort().join(',');
}

function renderLearnTemplate(template, slots = []) {
  const text = String(template);
  let out = '';
  let last = 0;
  const re = /\{(\d+)\}/g;
  let m;
  while ((m = re.exec(text))) {
    out += escapeHtml(text.slice(last, m.index));
    const idx = Number(m[1]);
    out += idx < slots.length ? slots[idx] : m[0];
    last = re.lastIndex;
  }
  out += escapeHtml(text.slice(last));
  return out;
}

function learnText(lang, key) {
  const table = LEARN_LOCALES[lang] || LEARN_LOCALES.en;
  const source = LEARN_SOURCE_TEMPLATES[key] ?? en[key] ?? LEARN_EXTRA_EN[key] ?? '';
  let value = table[key];
  if (typeof value !== 'string' || !value) value = en[key] ?? LEARN_EXTRA_EN[key] ?? source;
  // A translation with a broken placeholder set falls back to English rather
  // than dropping a code snippet or an inline link.
  if (placeholderSignature(value) !== placeholderSignature(source)) value = source;
  return value;
}

function applyLearnI18n(lang) {
  const safe = LANGS.includes(lang) ? lang : 'en';
  applyI18n(safe);
  const t = (key) => learnText(safe, key);

  document.querySelectorAll('[data-learn-key]').forEach(el => {
    const key = el.dataset.learnKey;
    if (!key) return;
    const slots = LEARN_SLOTS[key] || [];
    const attr = el.dataset.learnAttr;
    const rendered = renderLearnTemplate(t(key), slots);
    if (attr) {
      el.setAttribute(attr, rendered.replace(/<[^>]+>/g, ''));
    } else if (el.tagName === 'TITLE') {
      el.textContent = t(key).replace(/\{\d+\}/g, '');
    } else {
      el.innerHTML = rendered;
    }
  });

  document.querySelectorAll('[data-learn-aria]').forEach(el => {
    el.setAttribute('aria-label', t(el.dataset.learnAria));
  });
  document.querySelectorAll('[data-learn-file-key]').forEach(el => {
    el.setAttribute('data-file', t(el.dataset.learnFileKey));
  });

  const page = document.body?.dataset?.learnPage;
  const titleEl = document.querySelector('title[data-learn-key]');
  if (titleEl) document.title = titleEl.textContent;
  const descKey = page === 'guide' ? 'meta.guide.desc' : 'meta.index.desc';
  const desc = t(descKey);
  const metaDesc = document.querySelector('meta[name="description"]');
  if (metaDesc) metaDesc.setAttribute('content', desc);
  document.querySelectorAll('meta[property="og:title"]').forEach(el => el.setAttribute('content', document.title));
  document.querySelectorAll('meta[property="og:description"]').forEach(el => el.setAttribute('content', desc));

  return t;
}

export {
  LANGS, LANG_NAMES, RTL_LANGS, detectLang,
  LEARN_LOCALES, LEARN_EXTRA_EN, renderLearnTemplate, learnText, applyLearnI18n,
};
