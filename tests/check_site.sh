#!/bin/sh
# Static site validation: 19-language dictionaries, syntax highlighting and completion.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
command -v node >/dev/null 2>&1 || { echo "skip: node not found"; exit 0; }
cd "$ROOT" || exit 1
node --input-type=module <<'JS'
import fs from 'node:fs';
import { LANGS, LANG_NAMES, RTL_LANGS, I18N, translate } from './site/i18n.js';
import { tokenizeSinter, highlightSinter, getCompletions, preloadStdIndex, analyzeSinter } from './site/sinter-syntax.js';
import { LEARN_LOCALES, LEARN_EXTRA_EN, learnText, renderLearnTemplate } from './site/learn/learn-i18n.js';
import { LEARN_SLOTS, LEARN_SOURCE_TEMPLATES } from './site/learn/learn-templates.js';
function ok(cond, name) { if (!cond) { console.error('FAIL site:', name); process.exit(1); } }
ok(LANGS.length >= 19, 'languages count');
const enKeys = Object.keys(I18N.en).sort();
for (const l of LANGS) {
  ok(LANG_NAMES[l], 'native name ' + l);
  const keys = Object.keys(I18N[l]).sort();
  ok(JSON.stringify(keys) === JSON.stringify(enKeys), 'keys ' + l);
  for (const k of enKeys) ok(typeof I18N[l][k] === 'string', l + '.' + k);
}
ok(RTL_LANGS.includes('ar'), 'RTL arabic');
const html = fs.readFileSync('site/index.html', 'utf8');
ok(html.includes('id="code-editor"') && html.includes('class="sinter-input"'), 'editor markup');
ok(fs.readFileSync('site/learn/guide.html', 'utf8').includes('sinter-highlight.js'), 'guide highlight script');
const sample = "module demo\nimport std\n@derive(Eq)\nclass Point {\n    var x: i64\n    fun bump(): i64 => self.x + 1\n}\nfun main(): void {\n    val p = Point()\n    println(p.bump())\n}\n";
const toks = tokenizeSinter(sample);
ok(toks.some(t => t.type === 'keyword' && t.text === 'module'), 'keyword token');
ok(toks.some(t => t.type === 'type' && t.text === 'i64'), 'type token');
ok(toks.some(t => t.type === 'function' && t.text === 'bump'), 'function token');
ok(toks.some(t => t.type === 'annotation' && t.text === '@derive'), 'annotation token');
ok(highlightSinter(sample).includes('tok-kw'), 'highlight html');
ok(highlightSinter('"a < b"').includes('&lt;'), 'html escape');
const doc = analyzeSinter(sample);
ok(doc.moduleName === 'demo' && doc.imports.includes('std'), 'module/import parse');
ok(doc.functions.some(f => f.name === 'main'), 'function parse');
const pdot = sample.indexOf('p.bump') + 2;
ok(getCompletions(sample, pdot).some(x => x.label === 'bump' && x.kind === 'method'), 'member method completion');
ok(getCompletions(sample, pdot).some(x => x.label === 'x' && x.kind === 'field'), 'member field completion');
const imp = 'import std.';
ok(getCompletions(imp, imp.length).some(x => x.label === 'std.text'), 'import module completion');
const kw = 'fun main(): void {\n    wh\n}\n';
ok(getCompletions(kw, kw.indexOf('wh') + 2).some(x => x.label === 'while'), 'keyword completion');
const loc = 'fun main(): void {\n    val answer: i64 = 42\n    an\n}\n';
ok(getCompletions(loc, loc.lastIndexOf('an') + 2).some(x => x.label === 'answer'), 'local completion');
ok(getCompletions('@dep', 4).some(x => x.label === '@deprecated'), 'annotation completion');
const idx = await preloadStdIndex();
ok(idx.moduleNames.length > 100 && idx.moduleNames.some(m => m === 'std.async'), 'std index');
const strSrc = 'import std\nfun f(s: str): void {\n    s.contains\n}\n';
ok(getCompletions(strSrc, strSrc.indexOf('s.contains') + 10).some(x => x.label === 'contains'), 'str extension completion');
const listSrc = 'import std\nfun f(xs: List<i64>): void {\n    xs.\n}\n';
ok(getCompletions(listSrc, listSrc.indexOf('xs.') + 3).some(x => x.label === 'add'), 'List method completion');

// Learn pages: all 19 locales, placeholder parity and rendered HTML safety.
{
  const sourceKeys = Object.keys(LEARN_SOURCE_TEMPLATES).sort();
  const extraKeys = Object.keys(LEARN_EXTRA_EN).sort();
  const allKeys = [...sourceKeys, ...extraKeys];
  ok(Object.keys(LEARN_LOCALES).length === LANGS.length, 'learn locale count');
  const sig = (t) => (String(t).match(/\{\d+\}/g) || []).slice().sort().join(',');
  for (const lang of LANGS) {
    const table = LEARN_LOCALES[lang];
    ok(table && typeof table === 'object', 'learn locale exists ' + lang);
    const keys = Object.keys(table).sort();
    for (const k of sourceKeys) ok(typeof table[k] === 'string' && table[k].length > 0, `learn ${lang}.${k}`);
    for (const k of extraKeys) ok(typeof table[k] === 'string' && table[k].length > 0, `learn ${lang}.${k}`);
    for (const k of allKeys) ok(sig(table[k]) === sig(learnText('en', k)), `learn placeholders ${lang}.${k}`);
    for (const k of allKeys) ok(learnText(lang, k).length > 0, `learn text ${lang}.${k}`);
    ok(keys.length === allKeys.length, `learn key count ${lang}`);
  }
  const sample = renderLearnTemplate(learnText('zh-CN', 'k015'), LEARN_SLOTS.k015);
  ok(sample.includes('<a href="../index.html#playground">') && sample.includes('<code>sinter build --run</code>'), 'learn slots restored');
  ok(renderLearnTemplate('a < b {0}', ['<code>x</code>']) === 'a &lt; b <code>x</code>', 'learn template escaping');
  const indexHtml = fs.readFileSync('site/learn/index.html', 'utf8');
  const guideHtml = fs.readFileSync('site/learn/guide.html', 'utf8');
  for (const [name, html] of [['index', indexHtml], ['guide', guideHtml]]) {
    ok(html.includes('<md-outlined-select id="lang-select"') && html.includes('data-i18n-label="lang.label"') && !html.includes('<select id="lang-select"'), 'learn M3E picker ' + name);
    ok(html.includes('src="learn.js"') && html.includes('sinter-highlight.js'), 'learn scripts ' + name);
    ok(html.includes('data-i18n="nav.learn"') && html.includes('data-learn-page="' + name + '"'), 'learn nav/page ' + name);
    ok(!html.includes("btn.textContent = 'Copy'"), 'learn inline copy script removed ' + name);
    for (const m of html.matchAll(/data-learn-key="([^"]+)"/g)) {
      ok(sourceKeys.includes(m[1]) || extraKeys.includes(m[1]), 'learn html key ' + name + ':' + m[1]);
    }
  }
  ok(indexHtml.includes('data-learn-key="meta.index.desc"'), 'learn index meta key');
  ok(guideHtml.includes('data-learn-key="meta.guide.desc"'), 'learn guide meta key');
}
console.log('site ok:', LANGS.length + ' languages, syntax highlighting, completion and localized Learn pages');
JS
