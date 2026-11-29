// Main-thread client for the real Sinter compiler running in a Web Worker.
let worker = null;
let seq = 0;
const pending = new Map();

function startWorker() {
  if (worker) return worker;
  worker = new Worker(new URL('./compiler-worker.js', import.meta.url), { type: 'module' });
  worker.onmessage = (event) => {
    const msg = event.data || {};
    const entry = pending.get(msg.id);
    if (!entry) return;
    pending.delete(msg.id);
    entry.resolve(msg);
  };
  worker.onerror = (event) => {
    const err = new Error(event.message || 'compiler worker failed');
    for (const { reject } of pending.values()) reject(err);
    pending.clear();
  };
  return worker;
}

export function compileSinter(source) {
  const w = startWorker();
  const id = ++seq;
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject });
    w.postMessage({ id, source });
  });
}

// Warm the module cache (fetch + WebAssembly.compile) without blocking paint.
export async function warmCompiler() {
  try {
    const w = startWorker();
    const id = ++seq;
    await new Promise((resolve) => {
      pending.set(id, { resolve, reject: resolve });
      w.postMessage({ id, source: 'module warm\nimport std\nfun main(): void { println("ok") }\n' });
    });
  } catch (_) { /* warm-up is best effort */ }
}