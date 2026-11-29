// Runs the real Sinter compiler (compiled to wasm32-wasi) inside a Web Worker.
//
// The compiler is the same `compiler` library that powers the native `sinter`
// binary: lexer, parser, semantic model and C code generator. The worker mounts
// the user's program plus the standard library in an in-memory WASI filesystem,
// invokes the compiler's `emit-c` pipeline, and returns the generated C and the
// diagnostics it produced. Nothing leaves the browser.
import { WASI, File, Directory, OpenFile, PreopenDirectory, WASIProcExit }
  from './vendor/browser_wasi_shim.js';
import { STD_FILES } from './std-sources.js';

const WASM_URL = './wasm/sinter_wasm.wasm';
const OUT_DIR = '/out';
const WORK_DIR = '/work';
const STD_ROOT = '/std/src';

let modulePromise = null;
let wasmInfo = { size: 0 };

function loadModule() {
  if (!modulePromise) {
    modulePromise = fetch(WASM_URL)
      .then(r => { if (!r.ok) throw new Error(`compiler wasm ${r.status}`); return r.arrayBuffer(); })
      .then(bytes => { wasmInfo.size = bytes.byteLength; return WebAssembly.compile(bytes); });
  }
  return modulePromise;
}

// Build the nested Directory tree from a flat map of posix paths.
function buildTree(files) {
  const root = new Map();
  for (const [path, text] of Object.entries(files)) {
    const parts = path.split('/');
    let dir = root;
    for (let i = 0; i < parts.length - 1; i++) {
      let next = dir.get(parts[i]);
      if (!(next instanceof Directory)) {
        next = new Directory(new Map());
        dir.set(parts[i], next);
      }
      dir = next.contents;
    }
    dir.set(parts[parts.length - 1], new File(new TextEncoder().encode(text)));
  }
  return root;
}

function readFile(dir, path) {
  const parts = path.split('/').filter(Boolean);
  let node = dir;
  for (let i = 0; i < parts.length; i++) {
    if (!(node instanceof Directory)) return null;
    const next = node.contents.get(parts[i]);
    if (!next) return null;
    if (i === parts.length - 1) return next;
    node = next;
  }
  return null;
}

function decode(file) {
  if (!file || !file.data) return '';
  return new TextDecoder().decode(file.data);
}

function describeError(err) {
  if (err instanceof WASIProcExit) return null;
  return err && err.message ? err.message : String(err);
}

async function compile(source) {
  const mod = await loadModule();

  const stdout = new File([]);
  const stderr = new File([]);
  const stdin = new File([]);
  const outDir = new Directory(new Map());
  const root = buildTree({
    'work/main.sinter': source,
    ...Object.fromEntries(Object.entries(STD_FILES).map(([k, v]) => [`std/src/${k}`, v])),
  });
  root.set('out', outDir);

  const fds = [
    new OpenFile(stdin),
    new OpenFile(stdout),
    new OpenFile(stderr),
    new PreopenDirectory('/', root),
  ];
  const wasi = new WASI(
    ['sinter-wasm', `${WORK_DIR}/main.sinter`, OUT_DIR, STD_ROOT],
    ['SINTER_PLAYGROUND=1'],
    fds,
    { debug: false },
  );

  const instance = await WebAssembly.instantiate(mod, {
    wasi_snapshot_preview1: wasi.wasiImport,
  });

  let exitCode = 0;
  try {
    exitCode = wasi.start(instance) ?? 0;
  } catch (err) {
    if (err instanceof WASIProcExit) exitCode = err.code;
    else throw err;
  }

  // Collect every generated source file (one .c per module plus the runtime).
  const sources = [];
  const headers = [];
  for (const [name, node] of outDir.contents) {
    if (node instanceof File) {
      const text = decode(node);
      if (name.endsWith('.c')) sources.push({ name, text });
      else if (name.endsWith('.h')) headers.push({ name, text });
    }
  }
  sources.sort((a, b) => a.name.localeCompare(b.name));

  return {
    ok: exitCode === 0 && sources.length > 0,
    exitCode,
    sources,
    headers,
    diagnostics: decode(stderr),
    log: decode(stdout),
    wasmBytes: wasmInfo.size,
  };
}

self.onmessage = async (event) => {
  const { id, source } = event.data || {};
  try {
    const result = await compile(String(source ?? ''));
    self.postMessage({ id, ...result });
  } catch (err) {
    self.postMessage({ id, ok: false, exitCode: -1, error: describeError(err) || String(err) });
  }
};
