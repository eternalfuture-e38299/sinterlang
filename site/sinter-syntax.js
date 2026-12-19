// Sinter language syntax highlighting and completion for the static website.
// Kept dependency-free so the homepage, playground and Learn pages can share it.

export const KEYWORDS = new Set([
  'module', 'import', 'pub', 'priv', 'fun', 'class', 'struct', 'interface', 'enum',
  'const', 'val', 'var', 'alias', 'typealias', 'type', 'comptime', 'embed', 'bind',
  'ext', 'data', 'if', 'else', 'while', 'for', 'in', 'do', 'break', 'continue',
  'return', 'ret', 'when', 'match', 'is', 'as', 'null', 'true', 'false', 'self',
  'this', 'super', 'override', 'must', 'inline', 'static', 'abstract', 'final',
  'extends', 'implements', 'del', 'default', 'from', 'try', 'catch', 'finally',
  'throw', 'new', 'sizeof', 'typeof', 'async', 'await', 'defer', 'errdefer',
  'operator', 'extern', 'use', 'yield',
]);

export const TYPES = new Set([
  'i8', 'i16', 'i32', 'i64', 'i128', 'u8', 'u16', 'u32', 'u64', 'u128',
  'f32', 'f64', 'bool', 'char', 'str', 'cstr', 'ptr', 'void', 'bytes', 'cint',
  'cchar', 'clong', 'cshort', 'csize', 'cfnptr', 'any', 'Any', 'Future',
]);

export const SINTER_KEYWORD_LIST = [...KEYWORDS];
export const SINTER_TYPE_LIST = [...TYPES];

const OPERATORS = [
  '<<=', '>>=', '===', '!==', '...', '..<', '..=', '?.', '??=', '??', '?:', '|>',
  '->', '=>', '==', '!=', '<=', '>=', '&&', '||', '<<', '>>', '+=', '-=', '*=',
  '/=', '%=', '&=', '|=', '^=', '!!', '++', '--', '::', ':=', '**',
];

function isIdentStart(ch) {
  if (!ch) return false;
  const c = ch.charCodeAt(0);
  return (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 95 || c >= 128;
}
function isIdentChar(ch) {
  if (!ch) return false;
  const c = ch.charCodeAt(0);
  return isIdentStart(ch) || (c >= 48 && c <= 57);
}
function isDigit(ch) {
  if (!ch) return false;
  const c = ch.charCodeAt(0);
  return c >= 48 && c <= 57;
}
function nextNonSpace(source, from) {
  let i = from;
  while (i < source.length && /\s/.test(source[i])) i++;
  return source[i] || '';
}

export function tokenizeSinter(source) {
  const tokens = [];
  const n = source.length;
  let i = 0;
  let line = 1;

  function skipTo(end) {
    while (i < end && i < n) {
      if (source[i] === '\n') line++;
      i++;
    }
  }
  function push(type, start, end, startLine) {
    tokens.push({ type, text: source.slice(start, end), start, end, line: startLine });
  }

  while (i < n) {
    const ch = source[i];
    if (ch === '\n') { line++; i++; continue; }
    if (ch === ' ' || ch === '\t' || ch === '\r') { i++; continue; }

    if (ch === '/' && source[i + 1] === '/') {
      const start = i, ln = line;
      while (i < n && source[i] !== '\n' && source[i] !== '\r') i++;
      push('comment', start, i, ln);
      continue;
    }
    if (ch === '/' && source[i + 1] === '*') {
      const start = i, ln = line;
      i += 2;
      let depth = 1;
      while (i < n && depth > 0) {
        if (source[i] === '/' && source[i + 1] === '*') { depth++; i += 2; }
        else if (source[i] === '*' && source[i + 1] === '/') { depth--; i += 2; }
        else { if (source[i] === '\n') line++; i++; }
      }
      push('comment', start, i, ln);
      continue;
    }
    if (ch === '"' || ch === "'") {
      const start = i, ln = line;
      const triple = source[i + 1] === ch && source[i + 2] === ch;
      if (triple) {
        i += 3;
        while (i < n) {
          if (source[i] === ch && source[i + 1] === ch && source[i + 2] === ch) { i += 3; break; }
          if (source[i] === '\n') line++;
          i++;
        }
      } else {
        i++;
        while (i < n) {
          const c = source[i];
          if (c === '\\') { i += 2; continue; }
          if (c === ch) { i++; break; }
          if (c === '$' && source[i + 1] === '{') {
            i += 2;
            let depth = 1;
            while (i < n && depth > 0) {
              const d = source[i];
              if (d === '"' || d === "'") {
                const q = d;
                i++;
                while (i < n) {
                  if (source[i] === '\\') { i += 2; continue; }
                  if (source[i] === q) { i++; break; }
                  if (source[i] === '\n') line++;
                  i++;
                }
              } else if (d === '{') { depth++; i++; }
              else if (d === '}') { depth--; i++; }
              else { if (d === '\n') line++; i++; }
            }
            continue;
          }
          if (c === '\n') { line++; i++; continue; }
          i++;
        }
      }
      push(ch === "'" && !triple && i - start <= 4 ? 'char' : 'string', start, i, ln);
      continue;
    }
    if (ch === '@' && isIdentStart(source[i + 1])) {
      const start = i, ln = line;
      i += 2;
      while (i < n && isIdentChar(source[i])) i++;
      push('annotation', start, i, ln);
      continue;
    }
    if (isDigit(ch)) {
      const start = i, ln = line;
      const rest = source.slice(i);
      const m = /^(?:0[xX][0-9a-fA-F_]+|0[bB][01_]+|0[oO][0-7_]+|(?:[0-9][0-9_]*)(?:\.[0-9][0-9_]*)?(?:[eE][+-]?[0-9]+)?)(?:[iu](?:8|16|32|64|128)|f(?:32|64))?(?![\w])/.exec(rest);
      if (m) { i += m[0].length; } else { i++; }
      push('number', start, i, ln);
      continue;
    }
    if (isIdentStart(ch)) {
      const start = i, ln = line;
      i++;
      while (i < n && isIdentChar(source[i])) i++;
      const text = source.slice(start, i);
      let type = 'ident';
      if (KEYWORDS.has(text)) type = 'keyword';
      else if (TYPES.has(text)) type = 'type';
      else {
        const prev = tokens.length ? tokens[tokens.length - 1] : null;
        const prevText = prev && prev.type !== 'comment' ? prev.text : '';
        const next = nextNonSpace(source, i);
        if (prevText === 'fun' || prevText === 'class' || prevText === 'struct' ||
            prevText === 'interface' || prevText === 'enum' || prevText === 'typealias' ||
            prevText === 'alias') type = 'function';
        else if (next === '(') type = 'function';
      }
      push(type, start, i, ln);
      continue;
    }
    let matched = '';
    for (const op of OPERATORS) {
      if (source.startsWith(op, i)) { matched = op; break; }
    }
    if (matched) {
      const start = i, ln = line;
      i += matched.length;
      push('operator', start, i, ln);
      continue;
    }
    if ('(){}[],;:.'.includes(ch)) {
      push('punct', i, i + 1, line);
      i++;
      continue;
    }
    push('operator', i, i + 1, line);
    i++;
  }
  return tokens;
}

const TOKEN_CLASS = {
  keyword: 'tok-kw', type: 'tok-type', function: 'tok-fn', string: 'tok-str',
  char: 'tok-str', number: 'tok-num', comment: 'tok-comment',
  annotation: 'tok-annotation', operator: 'tok-op', punct: 'tok-punct', ident: 'tok-ident',
};

function escapeHtml(s) {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

export function highlightSinter(source) {
  const tokens = tokenizeSinter(source);
  let out = '';
  let pos = 0;
  for (const tok of tokens) {
    if (tok.start > pos) out += escapeHtml(source.slice(pos, tok.start));
    const cls = TOKEN_CLASS[tok.type];
    out += cls ? '<span class="' + cls + '">' + escapeHtml(tok.text) + '</span>' : escapeHtml(tok.text);
    pos = tok.end;
  }
  if (pos < source.length) out += escapeHtml(source.slice(pos));
  return out;
}

export function highlightCodeBlocks(root = (typeof document !== 'undefined' ? document : null)) {
  if (!root) return;
  root.querySelectorAll('pre > code').forEach(code => {
    if (code.dataset.highlighted) return;
    const pre = code.parentElement;
    const file = pre && pre.dataset ? pre.dataset.file : '';
    if (file && !/\.sinter$/.test(file) && !file.startsWith('src/')) return;
    if (pre && pre.closest && pre.closest('.sinter-editor')) return;
    const text = code.textContent || '';
    if (!text.trim()) return;
    code.innerHTML = highlightSinter(text);
    code.dataset.highlighted = '1';
  });
}

// ---------------------------------------------------------------- analysis

function computePairs(code) {
  const pairs = new Map();
  const stack = [];
  const open = { '(': ')', '[': ']', '{': '}' };
  const close = { ')': '(', ']': '[', '}': '{' };
  for (let i = 0; i < code.length; i++) {
    const t = code[i].text;
    if (open[t]) stack.push({ t, i });
    else if (close[t]) {
      for (let k = stack.length - 1; k >= 0; k--) {
        if (stack[k].t === close[t]) {
          pairs.set(stack[k].i, i);
          pairs.set(i, stack[k].i);
          stack.length = k;
          break;
        }
      }
    }
  }
  return pairs;
}

function parseTypeTokens(ts) {
  let out = '';
  for (const t of ts) out += t.text;
  return out;
}

function skipAngle(code, i) {
  if (code[i] && code[i].text === '<') {
    let depth = 0;
    while (i < code.length) {
      if (code[i].text === '<') depth++;
      else if (code[i].text === '>' || code[i].text === '>>') {
        depth -= code[i].text === '>>' ? 2 : 1;
        if (depth <= 0) return i + 1;
      }
      i++;
    }
  }
  return i;
}

function splitTopLevel(code, from, to) {
  const parts = [];
  let start = from;
  let depth = 0;
  let angle = 0;
  for (let i = from; i < to; i++) {
    const t = code[i].text;
    if (t === '(' || t === '[' || t === '{') depth++;
    else if (t === ')' || t === ']' || t === '}') depth--;
    else if (t === '<') angle++;
    else if (t === '>') { if (angle > 0) angle--; }
    else if (t === '>>') { angle = Math.max(0, angle - 2); }
    else if (t === ',' && depth === 0 && angle === 0) {
      parts.push([start, i]);
      start = i + 1;
    }
  }
  if (start < to) parts.push([start, to]);
  return parts;
}

function parseParamSegment(code, from, to) {
  let end = to;
  let depth = 0;
  for (let i = from; i < to; i++) {
    const t = code[i].text;
    if (t === '(' || t === '[' || t === '{' || t === '<') depth++;
    else if (t === ')' || t === ']' || t === '}' || t === '>') { if (depth > 0) depth--; }
    else if (t === '=' && depth === 0) { end = i; break; }
  }
  let isField = false;
  for (let i = from; i < end; i++) {
    if (code[i].text === 'val' || code[i].text === 'var') { isField = true; break; }
  }
  let colon = -1;
  depth = 0;
  for (let i = from; i < end; i++) {
    const t = code[i].text;
    if (t === '(' || t === '[' || t === '{') depth++;
    else if (t === ')' || t === ']' || t === '}') { if (depth > 0) depth--; }
    else if (t === ':' && depth === 0) { colon = i; break; }
  }
  let name = '';
  let type = '';
  if (colon > 0) {
    for (let i = colon - 1; i >= from; i--) {
      if (code[i].type === 'ident' || code[i].type === 'type' || code[i].type === 'keyword') { name = code[i].text; break; }
    }
    type = parseTypeTokens(code.slice(colon + 1, end));
  } else {
    for (let i = from; i < end; i++) {
      if (code[i].type === 'ident') { name = code[i].text; break; }
      if (code[i].type !== 'annotation' && code[i].text !== 'val' && code[i].text !== 'var' && code[i].text !== 'borrow') break;
    }
  }
  return { name, type, isField };
}

function parseParamsAt(code, i, pairs) {
  const params = [];
  if (!code[i] || code[i].text !== '(') return { params, next: i };
  const close = pairs.get(i) ?? i;
  for (const [a, b] of splitTopLevel(code, i + 1, close)) {
    const p = parseParamSegment(code, a, b);
    if (p.name) params.push(p);
  }
  return { params, next: close + 1 };
}

function parseReturnType(code, i) {
  if (!code[i] || code[i].text !== ':') return { ret: 'void', next: i };
  let j = i + 1;
  const start = j;
  let depth = 0;
  const startLine = code[start] ? code[start].line : 0;
  let lastLine = startLine;
  while (j < code.length) {
    const t = code[j];
    if (depth === 0 && (t.text === '{' || t.text === '=>' || t.text === ';' || t.text === ')')) break;
    if (depth === 0 && j > start && t.line > lastLine) break;
    if (t.text === '(' || t.text === '[' || t.text === '<') depth++;
    else if (t.text === ')' || t.text === ']' || t.text === '>') { if (depth > 0) depth--; }
    else if (t.text === '>>') depth = Math.max(0, depth - 2);
    lastLine = t.line;
    j++;
  }
  return { ret: parseTypeTokens(code.slice(start, j)) || 'void', next: j };
}

function inferInitType(ts, doc) {
  if (!ts.length) return '';
  const first = ts[0];
  if (first.type === 'string') return 'str';
  if (first.type === 'char') return 'char';
  if (first.type === 'number') return /[.eE]/.test(first.text) || /f(?:32|64)/.test(first.text) ? 'f64' : 'i64';
  if (first.text === 'true' || first.text === 'false') return 'bool';
  if (first.text === 'null') return '';
  if (first.type === 'ident' || first.type === 'type' || first.type === 'function') {
    if (ts[1] && ts[1].text === '(') {
      if (first.text === 'bytes') return 'bytes';
      if (first.text === 'str') return 'str';
      return first.text;
    }
    return first.text;
  }
  return '';
}

function parseVarDecl(code, i, pairs, doc, scopeStart, scopeEnd, kind) {
  const startTok = code[i];
  let j = i + 1;
  if (!code[j] || code[j].type !== 'ident') return { next: i + 1, decl: null };
  const name = code[j].text;
  j++;
  let type = '';
  if (code[j] && code[j].text === ':') {
    j++;
    const start = j;
    let depth = 0;
    while (j < code.length) {
      const t = code[j];
      if (depth === 0 && (t.text === '=' || t.text === ';' || t.text === ',' || t.text === '}' || t.text === ')')) break;
      if (depth === 0 && j > start && t.line > code[j - 1].line) break;
      if (t.text === '(' || t.text === '[' || t.text === '{' || t.text === '<') depth++;
      else if (t.text === ')' || t.text === ']' || t.text === '}' || t.text === '>') { if (depth > 0) depth--; }
      j++;
    }
    type = parseTypeTokens(code.slice(start, j));
  }
  let next = j;
  if (code[j] && code[j].text === '=') {
    next = j + 1;
    let depth = 0;
    const init = [];
    while (next < code.length) {
      const t = code[next];
      if (depth === 0 && (t.text === ';' || t.text === '}' || t.text === ')')) break;
      if (depth === 0 && init.length > 0 && t.line > code[next - 1].line) break;
      if (t.text === '(' || t.text === '[' || t.text === '{') depth++;
      else if (t.text === ')' || t.text === ']' || t.text === '}') { if (depth > 0) depth--; }
      init.push(t);
      next++;
    }
    if (!type) type = inferInitType(init, doc);
  }
  const decl = { name, type, start: startTok.start, end: scopeEnd, kind };
  // Infer variable type after doc/functions are available lazily below.
  decl.initTokens = (code[j] && code[j].text === '=') ? code.slice(j + 1, next) : [];
  if (kind === 'global' || kind === 'field') decl.end = Infinity;
  return { next, decl };
}

function skipAnnotationsAndModifiers(code, i) {
  const mods = new Set(['pub', 'priv', 'static', 'async', 'inline', 'override', 'must',
    'final', 'abstract', 'extern', 'new', 'const', 'data', 'export']);
  while (i < code.length) {
    const t = code[i];
    if (t.type === 'annotation') {
      i++;
      if (code[i] && code[i].text === '(') {
        // skip balanced annotation args
        let depth = 0;
        while (i < code.length) {
          if (code[i].text === '(') depth++;
          else if (code[i].text === ')') { depth--; i++; if (depth <= 0) break; continue; }
          i++;
        }
      }
      continue;
    }
    if (mods.has(t.text)) { i++; continue; }
    break;
  }
  return i;
}

function resolveChainType(type) {
  if (!type) return '';
  let t = type.trim();
  while (t && (t.endsWith('?') || t.startsWith('*') || t.startsWith('&'))) {
    if (t.endsWith('?')) t = t.slice(0, -1);
    if (t.startsWith('*') || t.startsWith('&')) t = t.slice(1);
    t = t.trim();
  }
  const lt = t.indexOf('<');
  if (lt >= 0) t = t.slice(0, lt);
  const lb = t.indexOf('[');
  if (lb >= 0) t = t.slice(0, lb);
  const dot = t.lastIndexOf('.');
  if (dot >= 0) t = t.slice(dot + 1);
  return t.trim();
}

function findEnclosingClass(doc, pos) {
  let best = null;
  for (const r of doc.classRanges) {
    if (r.start <= pos && pos <= r.end) {
      if (!best || r.start > best.start) best = r;
    }
  }
  return best ? best.name : '';
}

function scanFunctionLocals(code, from, to, scopeStart, scopeEnd, doc) {
  for (let i = from; i < to; i++) {
    const t = code[i];
    if (t.text === 'val' || t.text === 'var' || t.text === 'const') {
      const r = parseVarDecl(code, i, new Map(), doc, scopeStart, scopeEnd, 'local');
      if (r.decl) doc.variables.push(r.decl);
      i = Math.max(i, r.next - 1);
    } else if (t.text === 'for' && code[i + 1] && code[i + 1].text === '(') {
      let k = i + 2;
      if (code[k] && code[k].type === 'ident') {
        const name = code[k].text;
        let type = '';
        let j = k + 1;
        if (code[j] && code[j].text === ':') {
          j++;
          const st = j;
          while (j < to && code[j].text !== 'in' && code[j].text !== ')') j++;
          type = parseTypeTokens(code.slice(st, j));
        }
        if (j < to && code[j].text === 'in' && code[j + 1]) {
          // element type for arrays/lists/strings
          const base = resolveChainType(type);
          if (!type) {
            const d = code[j + 1];
            if (d.type === 'string') type = 'char';
          }
        }
        doc.variables.push({ name, type, start: t.start, end: scopeEnd, kind: 'local', initTokens: [] });
      }
    }
  }
}

function parseFunctionHeader(code, i, pairs, doc, scopeStart, scopeEnd, stats) {
  // i points at `fun`
  let j = i + 1;
  if (!code[j] || (code[j].type !== 'ident' && code[j].type !== 'function' && code[j].type !== 'type')) return { next: i + 1 };
  const name = code[j].text;
  j++;
  j = skipAngle(code, j);
  let params = [];
  if (code[j] && code[j].text === '(') {
    const pr = parseParamsAt(code, j, pairs);
    params = pr.params;
    j = pr.next;
  }
  let ret = 'void';
  if (code[j] && code[j].text === ':') {
    const rr = parseReturnType(code, j);
    ret = rr.ret;
    j = rr.next;
  }
  const startOffset = code[i] ? code[i].start : 0;
  let endOffset = scopeEnd || Infinity;
  if (code[j] && code[j].text === '{') {
    const close = pairs.get(j) ?? j;
    endOffset = code[close].end;
    scanFunctionLocals(code, j + 1, close, startOffset, endOffset, doc);
    j = close + 1;
  } else if (code[j] && code[j].text === '=>') {
    let k = j + 1;
    while (k < code.length) {
      const t = code[k];
      if (t.text === ';' || t.text === '}') break;
      if (t.line > code[k - 1].line) break;
      k++;
    }
    endOffset = k < code.length ? code[k].start : code[code.length - 1].end;
    j = k;
  }
  for (const p of params) {
    if (p.name) {
      doc.variables.push({ name: p.name, type: p.type, start: startOffset, end: endOffset, kind: 'param', initTokens: [] });
    }
  }
  const entry = { name, params, ret: ret || 'void', start: startOffset, end: endOffset, owner: scopeStart && doc._owner ? doc._owner : '' };
  doc.allFunctions.push(entry);
  return { entry, ret, params, next: j };
}

function parseClassDecl(code, i, pairs, doc, mods) {
  const kw = code[i].text;
  let j = i + 1;
  if (!code[j] || (code[j].type !== 'ident' && code[j].type !== 'function')) return { next: i + 1 };
  if (kw === 'enum' && code[j].text === 'class') { j++; if (!code[j]) return { next: j }; }
  const name = code[j].text;
  j++;
  j = skipAngle(code, j);
  const info = {
    name, kind: kw === 'enum' ? 'enum' : kw === 'interface' ? 'interface' : kw === 'struct' ? 'struct' : 'class',
    fields: new Map(), methods: new Map(), cases: [], ctorParams: [],
  };
  if (code[j] && code[j].text === '(') {
    const pr = parseParamsAt(code, j, pairs);
    info.ctorParams = pr.params;
    for (const p of pr.params) if (p.isField && p.name) info.fields.set(p.name, p.type);
    j = pr.next;
  }
  if (code[j] && code[j].text === ':') {
    // base types until `{`
    j++;
    while (j < code.length && code[j].text !== '{' && code[j].text !== ';') j++;
  }
  let bodyOpen = -1;
  if (code[j] && code[j].text === '{') bodyOpen = j;
  if (bodyOpen < 0) { doc.classes.set(name, info); return { next: j }; }
  const bodyClose = pairs.get(bodyOpen) ?? bodyOpen;
  const startOffset = code[i].start;
  const endOffset = code[bodyClose].end;
  doc.classRanges.push({ name, start: startOffset, end: endOffset });
  doc.classes.set(name, info);
  if (info.kind === 'enum') doc.enums.set(name, info);
  if (info.kind === 'interface') doc.interfaces.set(name, info);

  let k = bodyOpen + 1;
  while (k < bodyClose) {
    const startK = k;
    const sk = skipAnnotationsAndModifiers(code, k);
    if (sk >= bodyClose) break;
    const t = code[sk];
    if (t.text === 'fun') {
      doc._owner = name;
      const pr = parseFunctionHeader(code, sk, pairs, doc, 0, endOffset, doc);
      const entry = pr.entry;
      if (entry) {
        entry.owner = name;
        entry.kind = 'method';
        if (!info.methods.has(entry.name)) info.methods.set(entry.name, entry);
      }
      doc._owner = '';
      k = Math.max(sk + 1, pr.next);
      continue;
    }
    if (t.text === '~' && code[sk + 1]) {
      // destructor: skip body if present
      let x = sk + 2;
      while (x < bodyClose && code[x].text !== '{' && code[x].text !== ';') x++;
      if (code[x] && code[x].text === '{') x = (pairs.get(x) ?? x) + 1;
      k = Math.max(sk + 2, x);
      continue;
    }
    if ((t.type === 'ident' || t.type === 'function') && t.text === name && code[sk + 1] && code[sk + 1].text === '(') {
      let x = sk + 1;
      const pr = parseParamsAt(code, x, pairs);
      info.ctorParams = pr.params;
      for (const p of pr.params) if (p.isField && p.name) info.fields.set(p.name, p.type);
      x = pr.next;
      if (code[x] && code[x].text === ':') x = parseReturnType(code, x).next;
      let end = x;
      if (code[x] && code[x].text === '{') {
        const close = pairs.get(x) ?? x;
        scanFunctionLocals(code, x + 1, close, t.start, code[close].end, doc);
        end = close + 1;
      }
      for (const p of pr.params) if (p.name) doc.variables.push({ name: p.name, type: p.type, start: code[sk].start, end: code[Math.min(end, bodyClose)]?.end ?? endOffset, kind: 'param', initTokens: [] });
      k = Math.max(sk + 1, end);
      continue;
    }
    if (t.text === 'val' || t.text === 'var') {
      const r = parseVarDecl(code, sk, pairs, doc, startOffset, endOffset, 'field');
      if (r.decl) {
        info.fields.set(r.decl.name, r.decl.type);
        doc.variables.push({ name: r.decl.name, type: r.decl.type, start: r.decl.start, end: endOffset, kind: 'field', initTokens: r.decl.initTokens || [] });
      }
      k = Math.max(sk + 1, r.next);
      continue;
    }
    if (t.text === 'enum' || (t.text === 'data' && code[sk + 1] && code[sk + 1].text === 'class')) {
      const sub = parseClassDecl(code, sk + (t.text === 'data' ? 1 : 0), pairs, doc, []);
      k = Math.max(sk + 1, sub.next);
      continue;
    }
    if (info.kind === 'enum') {
      // enum case identifier
      if (t.type === 'ident') {
        info.cases.push(t.text);
        if (code[sk + 1] && code[sk + 1].text === '(') {
          const pr = parseParamsAt(code, sk + 1, pairs);
          k = Math.max(sk + 1, pr.next);
          continue;
        }
      }
    }
    k = Math.max(k + 1, startK + 1);
  }
  return { next: bodyClose + 1 };
}

export function analyzeSinter(source) {
  const tokens = tokenizeSinter(source);
  const code = tokens.filter(t => t.type !== 'comment');
  const pairs = computePairs(code);
  const doc = {
    source, tokens, code, pairs, moduleName: '', imports: [], functions: [], allFunctions: [],
    variables: [], classes: new Map(), enums: new Map(), interfaces: new Map(),
    extensions: new Map(), types: new Map(), classRanges: [], topVariables: [], _owner: '',
  };
  let i = 0;
  while (i < code.length) {
    const startI = i;
    const sk = skipAnnotationsAndModifiers(code, i);
    const t = code[sk];
    if (!t) break;
    if (t.text === 'module') {
      let name = '';
      let j = sk + 1;
      while (j < code.length) {
        const w = code[j];
        if (w.text === '.') { name += '.'; j++; continue; }
        if (name.length === 0 || name.endsWith('.')) {
          if (['ident', 'keyword', 'type', 'function'].includes(w.type)) { name += w.text; j++; continue; }
        }
        break;
      }
      doc.moduleName = name;
      i = j;
      continue;
    }
    if (t.text === 'import') {
      let name = '';
      let j = sk + 1;
      const line = t.line;
      let expectPart = true;
      while (j < code.length && code[j].line === line) {
        const w = code[j];
        if (w.text === '.') { if (name.length === 0) break; name += '.'; expectPart = true; j++; continue; }
        if (expectPart && ['ident', 'keyword', 'type', 'function'].includes(w.type)) {
          name += w.text; expectPart = false; j++; continue;
        }
        if (w.text === '{' || w.text === '}') { j++; continue; }
        break;
      }
      if (name) doc.imports.push(name);
      i = j;
      continue;
    }
    if (t.text === 'ext' && code[sk + 1] && code[sk + 1].text === 'fun') {
      let j = sk + 2;
      let recv = '';
      // receiver tokens until `.` at angle depth 0
      while (j < code.length && code[j].text !== '.' && code[j].type !== 'ident' && code[j].type !== 'type') { recv += code[j].text; j++; }
      if (code[j] && (code[j].type === 'ident' || code[j].type === 'type')) { recv += code[j].text; j++; }
      if (code[j] && code[j].text === '.') j++;
      // allow generic receiver after ident
      if (code[j] && code[j].text === '<') { const st = j; const nx = skipAngle(code, j); recv += parseTypeTokens(code.slice(st, nx)); j = nx; }
      if (!code[j]) { i = j; continue; }
      const name = code[j].text;
      j++;
      j = skipAngle(code, j);
      let params = [];
      if (code[j] && code[j].text === '(') { const pr = parseParamsAt(code, j, pairs); params = pr.params; j = pr.next; }
      let ret = 'void';
      if (code[j] && code[j].text === ':') { const rr = parseReturnType(code, j); ret = rr.ret; j = rr.next; }
      let end = j;
      if (code[j] && code[j].text === '{') { const close = pairs.get(j) ?? j; end = close + 1; j = close + 1; }
      else if (code[j] && code[j].text === '=>') { j++; while (j < code.length && code[j].line === code[j - 1]?.line) j++; end = j; }
      const base = resolveChainType(recv);
      if (!doc.extensions.has(base)) doc.extensions.set(base, new Map());
      doc.extensions.get(base).set(name, { name, params, ret, receiver: base });
      i = Math.max(sk + 1, end);
      continue;
    }
    if (t.text === 'fun') {
      doc._owner = '';
      const r = parseFunctionHeader(code, sk, pairs, doc, 0, Infinity, doc);
      if (r.entry) {
        r.entry.kind = 'function';
        doc.functions.push(r.entry);
      }
      i = Math.max(sk + 1, r.next);
      continue;
    }
    if (t.text === 'class' || t.text === 'struct' || t.text === 'interface' || t.text === 'enum') {
      const r = parseClassDecl(code, sk, pairs, doc, []);
      i = Math.max(sk + 1, r.next);
      continue;
    }
    if (t.text === 'typealias' || t.text === 'alias' || t.text === 'type') {
      if (code[sk + 1] && code[sk + 1].type === 'ident') {
        let type = '';
        if (code[sk + 2] && code[sk + 2].text === '=') { const line = t.line; let j = sk + 3; const st = j; while (j < code.length && code[j].line === line) j++; type = parseTypeTokens(code.slice(st, j)); }
        doc.types.set(code[sk + 1].text, type);
      }
      let j = sk + 1;
      while (j < code.length && code[j].line === t.line) j++;
      i = j;
      continue;
    }
    if (t.text === 'val' || t.text === 'var' || t.text === 'const') {
      const r = parseVarDecl(code, sk, pairs, doc, 0, Infinity, 'global');
      if (r.decl) { doc.topVariables.push(r.decl); doc.variables.push(r.decl); }
      i = Math.max(sk + 1, r.next);
      continue;
    }
    i = Math.max(sk + 1, startI + 1);
  }
  // Resolve simple inferred variable types after functions/classes exist.
  return doc;
}

function chainTypeFromDoc(type, doc) {
  const base = resolveChainType(type);
  if (!base) return '';
  if (doc.classes.has(base)) return base;
  if (doc.enums.has(base) || doc.interfaces.has(base)) return base;
  if (doc.types.has(base)) return doc.types.get(base);
  if (stdIndex) {
    if (stdIndex.classes.has(base)) return base;
    if (stdIndex.enums.has(base)) return base;
  }
  return base;
}

function findVarType(doc, name, pos) {
  let best = null;
  for (const v of doc.variables) {
    if (v.name !== name) continue;
    if (v.start > pos) continue;
    if (v.end !== Infinity && pos > v.end) continue;
    if (!best || v.start >= best.start) best = v;
  }
  if (!best) return '';
  if (best.type) return best.type;
  if (best.initTokens && best.initTokens.length) {
    const inferred = inferInitType(best.initTokens, doc);
    if (inferred) return inferred;
  }
  return '';
}

function findClassInfo(type, doc) {
  const base = resolveChainType(type);
  if (!base) return null;
  if (doc.classes.has(base)) return doc.classes.get(base);
  if (doc.enums.has(base)) return doc.enums.get(base);
  if (doc.interfaces.has(base)) return doc.interfaces.get(base);
  if (stdIndex) {
    if (stdIndex.classes.has(base)) return stdIndex.classes.get(base);
    if (stdIndex.enums.has(base)) return stdIndex.enums.get(base);
    if (stdIndex.interfaces.has(base)) return stdIndex.interfaces.get(base);
  }
  return null;
}

function findFunctionInfo(name, doc) {
  for (const f of doc.allFunctions) if (f.name === name && !f.owner) return f;
  if (doc.functions) for (const f of doc.functions) if (f.name === name) return f;
  if (stdIndex && stdIndex.functions.has(name)) return stdIndex.functions.get(name);
  return null;
}

function lookupMember(type, name, doc) {
  const base = resolveChainType(type);
  const ci = findClassInfo(base, doc);
  if (ci) {
    if (ci.fields.has(name)) return ci.fields.get(name);
    if (ci.methods.has(name)) return ci.methods.get(name).ret || '';
    if (name === 'self' || name === 'this') return base;
  }
  const exts = [];
  if (doc.extensions.has(base)) exts.push(doc.extensions.get(base));
  if (stdIndex && stdIndex.extensions.has(base)) exts.push(stdIndex.extensions.get(base));
  for (const m of exts) if (m.has(name)) return m.get(name).ret || '';
  const bm = BUILTIN_METHODS[base];
  if (bm) for (const [n, sig] of bm) if (n === name) { const m = /\)\s*:\s*([^\s]+)/.exec(sig) || /^\([^)]*\)\s*:\s*([^\s]+)/.exec(sig); if (m) return m[1]; }
  return '';
}

function resolvePath(path, pos, doc) {
  if (!path) return { kind: 'unknown', type: '' };
  const segs = path.split('.').filter(Boolean);
  if (!segs.length) return { kind: 'unknown', type: '' };
  // longests module prefix
  const modules = new Map();
  if (stdIndex) for (const [k, v] of stdIndex.modules) modules.set(k, v);
  if (doc.moduleName) modules.set(doc.moduleName, { name: doc.moduleName, functions: [], classes: new Map(), enums: new Map(), topVariables: [], types: new Map() });
  for (const imp of doc.imports) if (!modules.has(imp)) modules.set(imp, { name: imp, functions: [], classes: new Map(), enums: new Map(), topVariables: [], types: new Map() });
  if (!modules.has('std')) modules.set('std', { name: 'std', functions: [], classes: new Map(), enums: new Map(), topVariables: [], types: new Map() });
  for (let k = segs.length; k >= 1; k--) {
    const mp = segs.slice(0, k).join('.');
    if (modules.has(mp)) {
      const info = modules.get(mp);
      if (k === segs.length) return { kind: 'module', module: info, moduleName: mp };
      let cur = info;
      let type = '';
      for (let r = k; r < segs.length; r++) {
        const nm = segs[r];
        let found = false;
        if (r === k) {
          for (const f of info.functions || []) if (f.name === nm) { type = f.ret || ''; found = true; break; }
          if (!found && info.classes && info.classes.has(nm)) { type = nm; found = true; }
          if (!found && info.enums && info.enums.has(nm)) { type = nm; found = true; }
          if (!found && info.topVariables) for (const v of info.topVariables) if (v.name === nm) { type = v.type || ''; found = true; break; }
        } else {
          type = lookupMember(type, nm, doc);
          found = !!type;
        }
        if (!found) return { kind: 'unknown', type: '' };
      }
      return { kind: 'type', type };
    }
  }
  // variable / self / class / function path
  let type = '';
  let first = segs[0];
  if (first === 'self' || first === 'this') type = findEnclosingClass(doc, pos);
  if (!type) type = findVarType(doc, first, pos);
  if (!type && doc.classes.has(first)) type = first;
  if (!type && doc.enums.has(first)) type = first;
  if (!type && stdIndex && stdIndex.classes.has(first)) type = first;
  if (!type && stdIndex && stdIndex.enums.has(first)) type = first;
  if (!type) {
    const fn = findFunctionInfo(first, doc);
    if (fn) type = fn.ret || '';
  }
  if (!type && (first === 'str' || first === 'i64' || first === 'f64' || first === 'bool' || first === 'bytes' || first === 'char')) type = first;
  if (!type) return { kind: 'unknown', type: '' };
  for (let r = 1; r < segs.length; r++) {
    type = lookupMember(type, segs[r], doc);
    if (!type) return { kind: 'unknown', type: '' };
  }
  return { kind: 'type', type };
}

function splitExprAtLastDot(expr) {
  let depth = 0;
  let inStr = '';
  let last = -1;
  for (let i = 0; i < expr.length; i++) {
    const c = expr[i];
    if (inStr) { if (c === '\\') i++; else if (c === inStr) inStr = ''; continue; }
    if (c === '"' || c === "'") { inStr = c; continue; }
    if (c === '(' || c === '[') depth++;
    else if (c === ')' || c === ']') depth--;
    else if (c === '.' && depth === 0) last = i;
  }
  if (last < 0) return null;
  let base = expr.slice(0, last).trim();
  if (base.endsWith('?')) base = base.slice(0, -1).trim();
  return { base, member: expr.slice(last + 1).trim() };
}
function findMatchingOpenParen(expr, close) {
  let depth = 0;
  let inStr = '';
  for (let i = close; i >= 0; i--) {
    const c = expr[i];
    if (inStr) { if (c === inStr) inStr = ''; continue; }
    if (c === '"' || c === "'") { inStr = c; continue; }
    if (c === ')') depth++;
    else if (c === '(') { depth--; if (depth === 0) return i; }
  }
  return -1;
}

function extractReceiverExpression(text) {
  const s = (text || '').replace(/\s+$/, '');
  if (!s) return '';
  let i = s.length - 1;
  let paren = 0, bracket = 0;
  while (i >= 0) {
    const ch = s[i];
    if (ch === ')') { paren++; i--; continue; }
    if (ch === '(') {
      if (paren > 0) { paren--; i--; continue; }
      break;
    }
    if (ch === ']') { bracket++; i--; continue; }
    if (ch === '[') {
      if (bracket > 0) { bracket--; i--; continue; }
      break;
    }
    if (paren === 0 && bracket === 0) {
      if (/[A-Za-z0-9_.$]/.test(ch)) { i--; continue; }
      if (ch === '"' || ch === "'") {
        const q = ch;
        i--;
        while (i >= 0) {
          if (s[i] === '\\') { i -= 2; continue; }
          if (s[i] === q) { i--; break; }
          i--;
        }
        continue;
      }
      if (/\s/.test(ch)) break;
      break;
    }
    i--;
  }
  return s.slice(i + 1).trim();
}

function resolveExprType(expr, pos, doc) {
  let s = extractReceiverExpression(expr);
  if (!s) s = (expr || '').trim();
  if (!s) return '';
  // A plain identifier / dotted path: variable, module symbol, class or function.
  if (/^[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*$/.test(s)) {
    const p = resolvePath(s, pos, doc);
    if (p.kind === 'type') return p.type;
    return '';
  }
  if (s.startsWith('"') || s.startsWith("'")) return 'str';
  if (/^(true|false)$/.test(s)) return 'bool';
  if (/^[0-9][0-9_]*$/.test(s)) return 'i64';
  if (/^[0-9][0-9_]*\.[0-9]/.test(s) || /^[0-9][0-9_]*[fF]/.test(s)) return 'f64';
  const split = splitExprAtLastDot(s);
  if (split) {
    const callM = /^([A-Za-z_]\w*)\s*\(/.exec(split.member);
    if (callM) {
      const bt = resolveExprType(split.base, pos, doc);
      if (bt) {
        const rt = lookupMember(bt, callM[1], doc);
        if (rt) return rt;
      }
      const p = resolvePath(split.base + '.' + callM[1], pos, doc);
      if (p.kind === 'type') return p.type;
      return '';
    }
    const bt = resolveExprType(split.base, pos, doc);
    if (bt) {
      const ft = lookupMember(bt, split.member, doc);
      if (ft) return ft;
    }
    const p = resolvePath(s, pos, doc);
    if (p.kind === 'type') return p.type;
    return '';
  }
  if (s.endsWith(')')) {
    const open = findMatchingOpenParen(s, s.length - 1);
    if (open > 0) {
      const callee = s.slice(0, open).trim();
      if (/^[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*$/.test(callee)) {
        const p = resolvePath(callee, pos, doc);
        if (p.kind === 'type') return p.type;
        const fn = findFunctionInfo(callee, doc);
        if (fn) return fn.ret || '';
        if (doc.classes.has(callee) || (stdIndex && stdIndex.classes.has(callee))) return callee;
      }
      if (BUILTIN_RETURNS[callee]) return BUILTIN_RETURNS[callee];
    }
  }
  return '';
}

function baseTypeName(t) {
  const r = resolveChainType(t);
  return r === 'Array' || r === 'array' ? 'Array' : r;
}

const BUILTIN_METHODS = {
  str: [
    ['length', '(): i64'], ['isEmpty', '(): bool'], ['at', '(index: i64): i64'],
    ['contains', '(needle: str): bool'], ['startsWith', '(prefix: str): bool'],
    ['endsWith', '(suffix: str): bool'], ['indexOf', '(needle: str): i64'],
    ['indexOfFrom', '(needle: str, start: i64): i64'], ['lastIndexOf', '(needle: str): i64'],
    ['substring', '(start: i64, end: i64): str'], ['uppercase', '(): str'],
    ['lowercase', '(): str'], ['trim', '(): str'], ['repeat', '(n: i64): str'],
    ['replace', '(target: str, replacement: str): str'], ['toInt', '(): i64'],
    ['toFloat', '(): f64'], ['toBytes', '(): bytes'], ['toCStr', '(): cstr'],
    ['split', '(sep: str): List<str>'], ['hashCode', '(): i64'],
    ['toString', '(): str'], ['clone', '(): str'],
  ],
  List: [['add', '(value: T): void'], ['get', '(index: i64): T'], ['set', '(index: i64, value: T): void'],
    ['size', '(): i64'], ['clear', '(): void'], ['isEmpty', '(): bool'], ['removeLast', '(): T'],
    ['removeAt', '(index: i64): T'], ['contains', '(value: T): bool'], ['indexOf', '(value: T): i64'],
    ['clone', '(): List<T>']],
  Array: [['size', '(): i64'], ['get', '(index: i64): T'], ['set', '(index: i64, value: T): void'],
    ['clone', '(): Array<T>'], ['copyOf', '(): Array<T>'], ['sort', '(): void'], ['join', '(sep: str): str'],
    ['slice', '(start: i64, end: i64): Array<T>']],
  HashMap: [['get', '(key: K): V'], ['put', '(key: K, value: V): void'], ['containsKey', '(key: K): bool'],
    ['remove', '(key: K): bool'], ['size', '(): i64'], ['clear', '(): void']],
  Map: [['get', '(key: K): V'], ['put', '(key: K, value: V): void'], ['containsKey', '(key: K): bool'],
    ['remove', '(key: K): bool'], ['size', '(): i64'], ['keys', '(): List<K>'], ['values', '(): List<V>']],
  i64: [['toString', '(): str'], ['clone', '(): i64']],
  f64: [['toString', '(): str'], ['clone', '(): f64']],
  bool: [['toString', '(): str'], ['clone', '(): bool']],
  bytes: [['len', ': i64'], ['slice', '(start: i64, end: i64): bytes'], ['clone', '(): bytes'],
    ['toString', '(encoding: str): str']],
};

const BUILTIN_FUNCTIONS = [
  ['println', '(value: any): void'], ['print', '(value: any): void'],
  ['eprintln', '(value: any): void'], ['eprint', '(value: any): void'],
  ['readLine', '(): str'], ['readAll', '(): str'], ['readByte', '(): i64'],
  ['write', '(s: str): void'], ['writeLine', '(s: str): void'], ['writeErr', '(s: str): void'],
  ['fromInt', '(v: i64): str'], ['fromFloat', '(v: f64): str'], ['fromBool', '(v: bool): str'],
  ['fromCStr', '(s: cstr): str'], ['toCStr', '(s: str): cstr'], ['cloneText', '(s: str): str'],
  ['parseInt', '(s: str): i64'], ['parseFloat', '(s: str): f64'],
  ['minOf', '(a: T, b: T): T'], ['maxOf', '(a: T, b: T): T'], ['abs', '(x: T): T'],
  ['sqrt', '(x: f64): f64'], ['pow', '(x: f64, y: f64): f64'], ['floor', '(x: f64): f64'],
  ['ceil', '(x: f64): f64'], ['round', '(x: f64): f64'],
  ['panic', '(message: str): void'], ['assert', '(cond: bool, message: str): void'],
  ['typeName', '(value: any): str'], ['clone', '(value: T): T'], ['move', '(value: T): T'],
  ['del', '(value: T): void'], ['ptrFromInt', '(v: i64): ptr'], ['intFromPtr', '(p: ptr): i64'],
  ['sleepMs', '(ms: i64): void'], ['yieldThread', '(): void'], ['currentThreadId', '(): i64'],
  ['bytes', '(len: i64): bytes'], ['str', '(value: any): str'],
];

const BUILTIN_RETURNS = {
  println: 'void', print: 'void', eprintln: 'void', eprint: 'void',
  readLine: 'str', readAll: 'str', readByte: 'i64', fromInt: 'str', fromFloat: 'str',
  fromBool: 'str', fromCStr: 'str', toCStr: 'cstr', cloneText: 'str', parseInt: 'i64',
  parseFloat: 'f64', sqrt: 'f64', pow: 'f64', floor: 'f64', ceil: 'f64', round: 'f64',
  typeName: 'str', bytes: 'bytes', str: 'str', ptrFromInt: 'ptr', intFromPtr: 'i64',
  currentThreadId: 'i64', yieldThread: 'void', sleepMs: 'void', panic: 'void', assert: 'void',
};

export const BUILTIN_FUNCTION_LIST = BUILTIN_FUNCTIONS.map(([name, detail]) => ({ name, detail }));
export const BUILTIN_METHOD_MAP = BUILTIN_METHODS;

const ANNOTATIONS = [
  '@derive', '@deprecated', '@inline', '@noinline', '@no_raii', '@stack', '@arena',
  '@sync', '@nosync', '@bounds', '@no_bounds', '@tailcall', '@operator', '@test',
  '@export', '@link_name', '@packed', '@align', '@used', '@weak', '@constructor',
  '@destructor', '@section', '@ct_only', '@require_uring',
];

export const STD_MODULES_FALLBACK = [
  'std.algo', 'std.arrays', 'std.async', 'std.box', 'std.core', 'std.crypto',
  'std.dl', 'std.env', 'std.file', 'std.filesystem', 'std.generic', 'std.hashmap',
  'std.io', 'std.json', 'std.list', 'std.map', 'std.math', 'std.md5', 'std.memory',
  'std.net', 'std.option', 'std.path', 'std.platform', 'std.random', 'std.result',
  'std.set', 'std.string', 'std.sys', 'std.task', 'std.test', 'std.text', 'std.thread',
  'std.time', 'std.zip',
];

let stdIndex = null;
let stdLoading = null;

export async function preloadStdIndex() {
  if (stdIndex) return stdIndex;
  if (stdLoading) return stdLoading;
  stdLoading = import('./std-sources.js').then(({ STD_FILES }) => {
    const modules = new Map();
    const moduleNames = [];
    const functions = new Map();
    const classes = new Map();
    const enums = new Map();
    const interfaces = new Map();
    const extensions = new Map();
    for (const [path, src] of Object.entries(STD_FILES)) {
      let info;
      try { info = analyzeSinter(src); } catch (_) { continue; }
      let mod = info.moduleName;
      if (!mod) mod = path.replace(/^std\//, '').replace(/\.sinter$/, '').replace(/\//g, '.');
      if (mod.startsWith('std/')) mod = mod.replace(/\//g, '.');
      info.moduleName = mod;
      modules.set(mod, info);
      if (!moduleNames.includes(mod)) moduleNames.push(mod);
      for (const f of info.functions) { if (!f.owner && !functions.has(f.name)) functions.set(f.name, f); }
      for (const [n, c] of info.classes) { if (!classes.has(n)) classes.set(n, c); }
      for (const [n, e] of info.enums) { if (!enums.has(n)) enums.set(n, e); }
      for (const [n, c] of info.interfaces) { if (!interfaces.has(n)) interfaces.set(n, c); }
      for (const [base, m] of info.extensions) {
        if (!extensions.has(base)) extensions.set(base, new Map());
        const target = extensions.get(base);
        for (const [n, e] of m) if (!target.has(n)) target.set(n, e);
      }
    }
    moduleNames.sort();
    stdIndex = { modules, moduleNames, functions, classes, enums, interfaces, extensions };
    return stdIndex;
  });
  return stdLoading;
}

function moduleItems(info, doc, baseOffset, replaceStart) {
  const items = [];
  const push = (label, kind, detail, insertText, priority, extra = {}) => {
    items.push({ label, kind, detail, insertText: insertText ?? label, priority, ...extra });
  };
  for (const f of info.functions || []) push(f.name, 'function', `fun ${f.name}(${(f.params || []).map(p => p.name + (p.type ? ': ' + p.type : '')).join(', ')}): ${f.ret || 'void'}`, f.name + '()', 1, { cursorBack: 1 });
  for (const [n, c] of info.classes || []) {
    if (c && c.kind === 'enum') push(n, 'enum', 'enum ' + n, n, 1);
    else if (c && c.kind === 'interface') push(n, 'interface', 'interface ' + n, n, 1);
    else push(n, 'class', (c && c.kind === 'struct' ? 'struct ' : 'class ') + n, n, 1);
  }
  for (const [n] of info.enums || []) push(n, 'enum', 'enum ' + n, n, 1);
  for (const [n] of info.interfaces || []) push(n, 'interface', 'interface ' + n, n, 1);
  for (const [n, t] of info.types || []) push(n, 'type', 'typealias ' + n + ' = ' + t, n, 2);
  for (const v of info.topVariables || []) push(v.name, 'variable', v.type ? v.name + ': ' + v.type : v.name, v.name, 2);
  for (const c of info.cases || []) push(c, 'enumMember', 'case', c, 1);
  return items;
}

function memberItemsForType(type, doc) {
  const base = resolveChainType(type);
  const items = [];
  const seen = new Set();
  const add = (label, kind, detail, insertText, priority, extra = {}) => {
    if (!label || seen.has(label)) return;
    seen.add(label);
    items.push({ label, kind, detail: detail || label, insertText: insertText ?? label, priority, ...extra });
  };
  const ci = findClassInfo(base, doc);
  if (ci) {
    for (const [n, t] of ci.fields) add(n, 'field', n + ': ' + t, n, 1);
    for (const [n, m] of ci.methods) {
      const ps = (m.params || []).map(p => p.name + (p.type ? ': ' + p.type : '')).join(', ');
      add(n, 'method', `fun ${n}(${ps}): ${m.ret || 'void'}`, n + '()', 1, { cursorBack: 1 });
    }
    for (const c of ci.cases || []) add(c, 'enumMember', 'case', c, 1);
  }
  const exts = [];
  if (doc.extensions.has(base)) exts.push(doc.extensions.get(base));
  if (stdIndex && stdIndex.extensions.has(base)) exts.push(stdIndex.extensions.get(base));
  for (const m of exts) {
    for (const [n, e] of m) {
      const ps = (e.params || []).map(p => p.name + (p.type ? ': ' + p.type : '')).join(', ');
      add(n, 'method', `fun ${n}(${ps}): ${e.ret || 'void'}`, n + '()', 1, { cursorBack: 1 });
    }
  }
  const bm = BUILTIN_METHODS[base];
  if (bm) for (const [n, sig] of bm) {
    if (sig.startsWith(': ')) add(n, 'field', n + sig, n, 2);
    else add(n, 'method', 'fun ' + n + sig, n + '()', 2, { cursorBack: 1 });
  }
  return items;
}

function memberCompletions(recvExpr, dotPos, doc) {
  const expr = extractReceiverExpression(recvExpr);
  if (!expr) return [];
  // Direct module/type path at the end
  const p = resolvePath(expr, dotPos, doc);
  if (p.kind === 'module') {
    const mod = p.module;
    const modName = p.moduleName || '';
    let items = moduleItems(mod, doc, 0, 0);
    // submodules under std / current module prefix
    if (modName) {
      const prefix = modName + '.';
      const names = new Set([...(stdIndex ? stdIndex.moduleNames : []), ...STD_MODULES_FALLBACK]);
      for (const name of names) {
        if (name.startsWith(prefix)) {
          const rest = name.slice(prefix.length);
          const seg = rest.split('.')[0];
          items.push({
            label: name, kind: 'module', detail: 'module ' + name,
            insertText: seg, cursorBack: 0, filterText: seg, priority: 0, replaceStart: dotPos + 1,
          });
        }
      }
    }
    return items;
  }
  const t = resolveExprType(expr, dotPos, doc);
  if (t) return memberItemsForType(t, doc);
  // fallback: direct class path maybe
  if (p.kind === 'type') return memberItemsForType(p.type, doc);
  return [];
}

function filterAndSort(items, prefix, replaceStart) {
  const p = (prefix || '').toLowerCase();
  const filtered = [];
  for (const it of items) {
    if (!it || !it.label) continue;
    const key = (it.filterText ?? it.label).toLowerCase();
    if (p && !key.startsWith(p) && !it.label.toLowerCase().startsWith(p)) continue;
    if (replaceStart != null && it.replaceStart == null) it.replaceStart = replaceStart;
    filtered.push(it);
  }
  filtered.forEach((it, idx) => { it._i = idx; });
  filtered.sort((a, b) => {
    const pa = a.priority ?? 5, pb = b.priority ?? 5;
    if (pa !== pb) return pa - pb;
    if (a.label.length !== b.label.length) return a.label.length - b.label.length;
    return a.label.localeCompare(b.label);
  });
  const out = [];
  const seen = new Set();
  for (const it of filtered) {
    if (seen.has(it.label)) continue;
    seen.add(it.label);
    const copy = { ...it };
    delete copy.priority; delete copy.filterText; delete copy._i;
    out.push(copy);
  }
  return out;
}

export function getCompletions(source, cursor, options = {}) {
  cursor = Math.max(0, Math.min(source.length, cursor || 0));
  const doc = analyzeSinter(source);
  const before = source.slice(0, cursor);
  const lineStart = before.lastIndexOf('\n') + 1;
  const lineBefore = before.slice(lineStart);

  // import module path completion
  const impM = /^(\s*import\s+)([A-Za-z0-9_.]*)$/.exec(lineBefore);
  if (impM) {
    const typed = impM[2];
    const replaceStart = lineStart + impM[1].length;
    const mods = new Set(['std', ...STD_MODULES_FALLBACK]);
    if (stdIndex) for (const m of stdIndex.moduleNames) mods.add(m);
    const items = [];
    for (const m of [...mods].sort()) {
      items.push({ label: m, kind: 'module', detail: 'module ' + m, insertText: m, priority: 0 });
    }
    return filterAndSort(items, typed, replaceStart);
  }

  // annotation completion after @
  const atM = /@([A-Za-z_]\w*)?$/.exec(before);
  if (atM && !/\w@/.test(before)) {
    const prefix = '@' + (atM[1] || '');
    const replaceStart = cursor - prefix.length;
    const items = ANNOTATIONS.map(a => ({ label: a, kind: 'annotation', detail: 'annotation', insertText: a, priority: 0 }));
    return filterAndSort(items, prefix, replaceStart);
  }

  // current word
  let wordStart = cursor;
  while (wordStart > 0 && isIdentChar(source[wordStart - 1])) wordStart--;
  const prefix = source.slice(wordStart, cursor);

  // member access after `.` / `?.`
  let dotIndex = wordStart - 1;
  while (dotIndex >= 0 && (source[dotIndex] === ' ' || source[dotIndex] === '\t')) dotIndex--;
  if (dotIndex >= 0 && source[dotIndex] === '.') {
    let recvEnd = dotIndex;
    if (recvEnd > 0 && source[recvEnd - 1] === '?') recvEnd--;
    const recvText = source.slice(0, recvEnd);
    const items = memberCompletions(recvText, dotIndex, doc);
    return filterAndSort(items, prefix, wordStart);
  }

  const items = [];
  const seen = new Set();
  const add = (label, kind, detail, insertText, priority, extra = {}) => {
    if (!label) return;
    const key = kind === 'keyword' ? 'kw:' + label : label;
    if (seen.has(key)) return;
    seen.add(key);
    items.push({ label, kind, detail: detail || label, insertText: insertText ?? label, priority, ...extra });
  };

  // locals/params/globals visible at cursor
  for (const v of doc.variables) {
    if (v.start > cursor) continue;
    if (v.end !== Infinity && cursor > v.end) continue;
    if (v.kind === 'field') continue;
    add(v.name, v.kind === 'param' ? 'parameter' : 'variable', v.type ? v.name + ': ' + v.type : v.name, v.name, 0);
  }
  const encClass = findEnclosingClass(doc, cursor);
  if (encClass) add('self', 'keyword', 'self: ' + encClass, 'self', 0);

  // declarations in the current module
  for (const f of doc.functions) {
    const ps = (f.params || []).map(p => p.name + (p.type ? ': ' + p.type : '')).join(', ');
    add(f.name, 'function', `fun ${f.name}(${ps}): ${f.ret || 'void'}`, f.name + '()', 1, { cursorBack: 1 });
  }
  for (const [n, c] of doc.classes) {
    if (c.kind === 'enum') add(n, 'enum', 'enum ' + n, n, 1);
    else if (c.kind === 'interface') add(n, 'interface', 'interface ' + n, n, 1);
    else add(n, 'class', (c.kind === 'struct' ? 'struct ' : 'class ') + n, n, 1);
  }
  for (const [n, t] of doc.types) add(n, 'type', 'typealias ' + n + ' = ' + t, n, 2);
  for (const v of doc.topVariables) add(v.name, 'variable', v.type ? v.name + ': ' + v.type : v.name, v.name, 1);

  // imported module symbols
  const imports = [...doc.imports, 'std'];
  const addedMods = new Set();
  for (const imp of imports) {
    if (addedMods.has(imp)) continue;
    addedMods.add(imp);
    const info = stdIndex && stdIndex.modules.get(imp);
    if (info) {
      for (const it of moduleItems(info, doc, 0, 0)) {
        add(it.label, it.kind, it.detail, it.insertText, (it.priority ?? 2) + 2, it.cursorBack ? { cursorBack: it.cursorBack } : {});
      }
    }
  }
  // unimported std modules still present in standard prelude? only add a small builtin floor below

  for (const [name, detail] of BUILTIN_FUNCTIONS) add(name, 'function', 'fun ' + name + detail, name + '()', 3, { cursorBack: 1 });
  for (const t of SINTER_TYPE_LIST) add(t, 'type', 'builtin type', t, 4);
  for (const k of SINTER_KEYWORD_LIST) add(k, 'keyword', 'keyword', k, 5);

  return filterAndSort(items, prefix, wordStart);
}

// ------------------------------------------------------------- editor UI

export function attachSinterEditor(editor, options = {}) {
  if (!editor) return { refresh() {}, closeCompletions() {}, updateCompletions() {} };
  const container = editor.closest('.sinter-editor') || editor.parentElement;
  const highlightPre = container ? container.querySelector('.sinter-highlight') : null;
  const highlightCode = container ? container.querySelector('.sinter-highlight code') : null;
  let menu = container ? container.querySelector('.sinter-completions') : null;
  if (!menu && container) {
    menu = document.createElement('div');
    menu.className = 'sinter-completions';
    menu.id = 'code-completions';
    menu.setAttribute('role', 'listbox');
      menu.hidden = true;
    container.appendChild(menu);
  }
  if (container) container.classList.add('enhanced');
  let items = [];
  let selected = 0;
  let replaceStart = null;
  let menuOpen = false;
  let mirror = null;

  editor.spellcheck = false;
  editor.setAttribute('autocapitalize', 'off');
  editor.setAttribute('autocomplete', 'off');

  function updateHighlight() {
    if (!highlightPre || !highlightCode) return;
    const src = editor.value;
    highlightCode.innerHTML = highlightSinter(src.endsWith('\n') ? src + ' ' : src);
    highlightPre.scrollTop = editor.scrollTop;
    highlightPre.scrollLeft = editor.scrollLeft;
  }
  function syncScroll() {
    if (!highlightPre) return;
    highlightPre.scrollTop = editor.scrollTop;
    highlightPre.scrollLeft = editor.scrollLeft;
  }
  function closeCompletions() {
    menuOpen = false;
    items = [];
    if (menu) { menu.hidden = true; menu.innerHTML = ''; }
  }
  function positionMenu() {
    if (!menu || !container) return;
    if (!mirror) {
      mirror = document.createElement('div');
      mirror.className = 'sinter-caret-mirror';
      mirror.style.cssText = 'position:absolute;visibility:hidden;white-space:pre-wrap;overflow-wrap:break-word;pointer-events:none;top:0;left:0;';
      container.appendChild(mirror);
    }
    const cs = getComputedStyle(editor);
    for (const prop of ['fontFamily', 'fontSize', 'lineHeight', 'paddingTop', 'paddingLeft',
      'paddingRight', 'borderTopWidth', 'borderLeftWidth', 'letterSpacing', 'tabSize']) {
      mirror.style[prop] = cs[prop];
    }
    mirror.style.width = editor.clientWidth + 'px';
    const pos = editor.selectionStart || 0;
    const text = editor.value.slice(0, pos);
    mirror.innerHTML = escapeHtml(text).replace(/\n/g, '<br>') + '<span id="sinter-caret-marker">\u200b</span>';
    const marker = mirror.querySelector('#sinter-caret-marker');
    const lineH = parseFloat(cs.lineHeight) || 20;
    let top = marker ? marker.offsetTop : 0;
    let left = marker ? marker.offsetLeft : 0;
    top = Math.min(Math.max(top - editor.scrollTop + lineH, 4), Math.max(4, container.clientHeight - 70));
    left = Math.min(Math.max(left - editor.scrollLeft, 4), Math.max(4, container.clientWidth - 260));
    menu.style.left = left + 'px';
    menu.style.top = top + 'px';
  }
  function renderMenu() {
    if (!menu) return;
    if (!items.length) { closeCompletions(); return; }
    if (selected >= items.length) selected = 0;
    if (selected < 0) selected = items.length - 1;
    menu.innerHTML = '';
    const list = document.createElement('div');
    list.className = 'sinter-completion-list';
    menu.appendChild(list);
    items.forEach((it, idx) => {
      const row = document.createElement('div');
      row.className = 'sinter-completion-item' + (idx === selected ? ' selected' : '');
      row.setAttribute('role', 'option');
      row.setAttribute('aria-selected', idx === selected ? 'true' : 'false');
      const kind = document.createElement('span');
      kind.className = 'sinter-completion-kind kind-' + (it.kind || 'item');
      kind.textContent = (it.kind || '').slice(0, 2).toUpperCase();
      const label = document.createElement('span');
      label.className = 'sinter-completion-label';
      label.textContent = it.label;
      const detail = document.createElement('span');
      detail.className = 'sinter-completion-detail';
      detail.textContent = it.detail && it.detail !== it.label ? it.detail : '';
      row.appendChild(kind); row.appendChild(label); row.appendChild(detail);
      row.addEventListener('mousedown', (ev) => { ev.preventDefault(); accept(idx); });
      list.appendChild(row);
    });
    menu.hidden = false;
    menuOpen = true;
    const sel = menu.querySelector('.selected');
    if (sel && sel.scrollIntoView) sel.scrollIntoView({ block: 'nearest' });
    positionMenu();
  }
  function wordStartAt(pos) {
    let s = pos;
    while (s > 0 && isIdentChar(editor.value[s - 1])) s--;
    return s;
  }
  function accept(idx) {
    if (idx < 0 || idx >= items.length) return;
    const it = items[idx];
    const src = editor.value;
    const cursor = editor.selectionStart;
    let start = it.replaceStart != null ? it.replaceStart : wordStartAt(cursor);
    const end = editor.selectionEnd;
    const ins = it.insertText != null ? it.insertText : it.label;
    const back = it.cursorBack || 0;
    editor.setRangeText(ins, start, Math.max(cursor, end), 'end');
    const nextPos = start + ins.length - back;
    editor.setSelectionRange(nextPos, nextPos);
    closeCompletions();
    updateHighlight();
    editor.focus();
    if (options.onAccept) options.onAccept(it);
  }
  function updateCompletions(force = false) {
    if (editor.selectionStart !== editor.selectionEnd) { closeCompletions(); return; }
    const src = editor.value;
    const cursor = editor.selectionStart;
    const before = src.slice(0, cursor);
    const lineStart = before.lastIndexOf('\n') + 1;
    const lineBefore = before.slice(lineStart);
    const wordMatch = /[A-Za-z_][A-Za-z0-9_]*$/.exec(before);
    const afterWord = before.slice(0, cursor - (wordMatch ? wordMatch[0].length : 0));
    const last = before.slice(-1);
    const importMode = /^\s*import\s+[\w.]*$/.test(lineBefore);
    const dotMode = last === '.' || /[A-Za-z0-9_)\]]\.[A-Za-z_][A-Za-z0-9_]*$/.test(lineBefore);
    const atMode = /@[A-Za-z0-9_]*$/.test(before);
    const trigger = force || importMode || dotMode || atMode || (wordMatch && wordMatch[0].length >= 1);
    if (!trigger) { closeCompletions(); return; }
    items = getCompletions(src, cursor, { force });
    selected = 0;
    if (!items.length) { closeCompletions(); return; }
    renderMenu();
  }

  editor.addEventListener('input', () => {
    updateHighlight();
    updateCompletions(false);
  });
  editor.addEventListener('scroll', syncScroll);
  editor.addEventListener('keydown', (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.code === 'Space') {
      ev.preventDefault(); updateCompletions(true); return;
    }
    if ((ev.ctrlKey || ev.metaKey) && ev.key === 'Enter') return;
    if (menuOpen) {
      if (ev.key === 'ArrowDown') { ev.preventDefault(); selected = (selected + 1) % items.length; renderMenu(); return; }
      if (ev.key === 'ArrowUp') { ev.preventDefault(); selected = (selected - 1 + items.length) % items.length; renderMenu(); return; }
      if (ev.key === 'Enter' || ev.key === 'Tab') { ev.preventDefault(); accept(selected); return; }
      if (ev.key === 'Escape') { ev.preventDefault(); closeCompletions(); return; }
    }
  });
  editor.addEventListener('keyup', (ev) => {
    if (['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(ev.key)) closeCompletions();
  });
  editor.addEventListener('blur', () => setTimeout(closeCompletions, 120));
  editor.addEventListener('click', () => closeCompletions());

  updateHighlight();
  preloadStdIndex().then(() => {
    if (document.activeElement === editor) updateCompletions(true);
  }).catch(() => {});
  return {
    refresh() { updateHighlight(); if (menuOpen) updateCompletions(false); },
    updateHighlight,
    updateCompletions,
    closeCompletions,
    preload: preloadStdIndex,
  };
}

export const __internal = { resolveChainType, resolveExprType, resolvePath, analyzeSinter };
