// Real WebAssembly backend for the playground.
// The module is a tiny freestanding C translator compiled with
// `zig cc -target wasm32-freestanding` (see wasm/sinter_compile.c).
// If it cannot be loaded (offline / unsupported browser), the JS translator
// in playground.js takes over.

let exports = null;

export async function initWasm() {
  try {
    const res = await fetch('./wasm/sinter_compile.wasm');
    if (!res.ok) return false;
    const bytes = await res.arrayBuffer();
    const result = await WebAssembly.instantiate(bytes, {});
    exports = result.instance.exports;
    return typeof exports.sinter_compile === 'function';
  } catch (e) {
    console.warn('WASM compiler unavailable, falling back to JS', e);
    return false;
  }
}

export function hasWasm() { return !!exports; }

export function compileWithWasm(src) {
  if (!exports) return null;
  const data = new TextEncoder().encode(src);
  const IN = 1024, OUT = 65536, CAP = 60000;
  const mem = new Uint8Array(exports.memory.buffer);
  if (data.length > 60000 || mem.length < OUT + CAP) return null;
  mem.fill(0, IN, IN + data.length);
  mem.set(data, IN);
  const n = exports.sinter_compile(IN, data.length, OUT, CAP);
  if (n <= 0 || n >= CAP) return null;
  return new TextDecoder().decode(mem.subarray(OUT, OUT + n));
}
