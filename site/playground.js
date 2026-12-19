// Playground: drives the real Sinter compiler (WebAssembly) from the page.
import { compileSinter, warmCompiler } from './compiler.js';
import { attachSinterEditor } from './sinter-syntax.js';

const EXAMPLES = {
  hello: {
    label: 'ex.hello',
    source: `module demo

import std

fun main(): void {
    println("hello, sinter")
    println("1 + 2 = " + (1 + 2))
}
`,
  },
  types: {
    label: 'ex.types',
    source: `module demo

import std

fun main(): void {
    val answer: i64 = 42
    val pi: f64 = 3.14159
    val flag: bool = true
    println("answer = " + answer)
    println("pi = " + pi)
    println("flag = " + flag)
}
`,
  },
  loops: {
    label: 'ex.loops',
    source: `module demo

import std

fun main(): void {
    var sum: i64 = 0
    for (i in 1..10) {
        sum = sum + i
    }
    println("sum = " + sum)

    var n: i64 = 3
    while (n > 0) {
        println(n)
        n = n - 1
    }
}
`,
  },
  functions: {
    label: 'ex.functions',
    source: `module demo

import std

fun fib(n: i64): i64 {
    if (n < 2) {
        ret n
    }
    ret fib(n - 1) + fib(n - 2)
}

fun main(): void {
    for (i in 0..10) {
        println(fib(i))
    }
}
`,
  },
  classes: {
    label: 'ex.classes',
    source: `module demo

import std

class Counter(start: i64) {
    var value: i64

    Counter(start: i64) { self.value = start }

    pub fun inc(): void { self.value = self.value + 1 }
    pub fun get(): i64 => self.value
}

fun main(): void {
    val c = Counter(41)
    c.inc()
    println(c.get())
}
`,
  },
  interop: {
    label: 'ex.interop',
    source: `module demo

import std

embed C {
    #include <stdint.h>
    int64_t sinter_twice(int64_t x) { return x * 2; }
}

bind C fun sinter_twice(x: i64): i64

// A C function implemented in Sinter:
bind C fun sinter_c_add(a: i64, b: i64): i64 => a + b

fun main(): void {
    println(sinter_twice(21))
    println(sinter_c_add(20, 22))
}
`,
  },
  match: {
    label: 'Match & guards',
    source: `module demo

import std

class Point(val x: i64, val y: i64) {}

fun main(): void {
    val p = Point(3, 4)
    match (p) {
        Point(a, b) if a > 0 => { println("point " + a + "/" + b) }
        in 0..2 => { println("small") }
        _ => { println("other") }
    }
    val q = Point(-1, 2)
    match (q) {
        Point(a, b) if a > 0 => { println("positive") }
        _ => { println("other") }
    }
}
`,
  },
  if_expr: {
    label: 'if / when / try expressions',
    source: `module demo

import std

fun main(): void {
    val c = true
    println(if (c) "even" else "odd")
    val n = 7
    val label = if (n % 2 == 0) "even" else if (n > 5) "big odd" else "small odd"
    println(label)
    val t = try { 42 } catch (e: str) { -1 }
    println(t)
}
`,
  },
  lambda: {
    label: 'Lambdas & scope functions',
    source: `module demo

import std

data class Point(var x: i64, var y: i64)

fun compute(): i64 => 21

fun main(): void {
    val p = Point(0, 0).apply {
        x = 3
        y = 4
    }
    println(p.x + p.y)
    println(compute().also { println(it) })
    println(run { 40 + 2 })
    println(5.let { it * 2 })
}
`,
  },
  contract: {
    label: 'Contracts',
    source: `module demo

import std

@pre(b != 0)
@post(result: i64 => result * 2 == 10)
fun half(a: i64, b: i64): i64 => a / b

fun main(): void {
    println(half(10, 2))
    try {
        println(half(1, 0))
    } catch (e: str) {
        println("pre caught")
    }
}
`,
  },
  derive: {
    label: '@derive(Eq, Hash, Ord)',
    source: `module demo

import std

@derive(Eq, Hash, Ord, Debug)
data class P(val a: i64, val b: str)

fun main(): void {
    val p1 = P(1, "b")
    val p2 = P(2, "a")
    println(p1 == p2)
    println(p1.compare(p2) < 0)
    println(p1.hash() != 0)
    println(p1)
}
`,
  },
  fstring: {
    label: 'Formatted strings',
    source: `module demo

import std

fun main(): void {
    val x = 3.14159
    val n = 42
    println(f"pi=\${x:8.2f}")
    println(f"n=\${n:4d}")
    println(f"hex=\${n:04x}")
}
`,
  },
  compilation: {
    label: 'Compile-time branches',
    source: `module demo

import std

fun main(): void {
    if::compilation (os() == "definitely-not-a-target") {
        println("dead branch")
    } else {
        println("compiled-else")
    }
    if::not::compilation (os() == "definitely-not-a-target") {
        println("not-compiled")
    }
    when::compilation (arch()) {
        "x86_64" => { println("arch") }
        else => { println("other arch") }
    }
}
`,
  },
  c_interop: {
    label: 'C interop',
    source: `module demo

import std

embed C {
    #include <stdint.h>
    int64_t sinter_twice(int64_t x) { return x * 2; }
}

bind C fun sinter_twice(x: i64): i64
bind C fun sinter_c_add(a: i64, b: i64): i64 => a + b

fun main(): void {
    println(sinter_twice(21))
    println(sinter_c_add(20, 22))
}
`,
  },
  deprecated: {
    label: '@deprecated',
    source: `module demo

import std

@deprecated("use modern instead")
fun oldApi(): i64 => 1

fun modern(): i64 => 2

@allow_deprecated {
    fun quiet(): i64 => oldApi()
}

fun main(): void {
    println(modern())
    println(quiet())
}
`,
  },
  sinterlib: {
    label: '.sinterlib declaration',
    source: `module demo

import std

// A .sinterlib is a declaration-only file used for multi-file packages:
// // sinterlib lib=demo
// bind C fun demo_add(a: i64, b: i64): i64
//
// Playground compiles a single source file, so this example shows the
// declaration form and a normal executable body.

bind C fun demo_add(a: i64, b: i64): i64 => a + b

fun main(): void {
    println(demo_add(20, 22))
}
`,
  },
};

let currentExample = 'hello';
let lastC = '';
let t = (k) => k;

function pickMainSource(sources) {
  const own = sources.filter(s =>
    s.name !== 'sinter_runtime.c' && !s.name.startsWith('sinter_std'));
  return (own[0] || sources[0] || { text: '' }).text;
}

function formatStatus(result) {
  const kb = (result.wasmBytes / (1024 * 1024)).toFixed(1);
  if (result.ok) {
    const n = result.sources.length;
    return `${t('play.success')} · ${n} C ${n === 1 ? 'file' : 'files'} · ${t('play.binary')} ${kb} MB`;
  }
  const lines = (result.diagnostics || '').trim().split('\n').filter(Boolean).length;
  if (lines > 0) return `${t('play.failed')} · ${lines}`;
  return t('play.failed');
}

export function initPlayground(translate) {
  t = translate;
  const editor = document.getElementById('code');
  const exampleSelect = document.getElementById('example-select');
  const compileBtn = document.getElementById('compile-btn');
  const downloadBtn = document.getElementById('download-btn');
  const progress = document.getElementById('compile-progress');
  const generated = document.getElementById('generated-c');
  const diagnostics = document.getElementById('diagnostics');
  const status = document.getElementById('status');
  const outputTabs = document.getElementById('output-tabs');
  const editorControl = editor ? attachSinterEditor(editor) : null;

  // Examples. Rebuilt whenever the interface language changes.
  function fillExamples() {
    if (!exampleSelect) return;
    exampleSelect.innerHTML = '';
    for (const [key, ex] of Object.entries(EXAMPLES)) {
      const opt = document.createElement('md-select-option');
      opt.value = key;
      opt.selected = key === currentExample;
      const headline = document.createElement('div');
      headline.slot = 'headline';
      headline.textContent = t(ex.label);
      opt.appendChild(headline);
      exampleSelect.appendChild(opt);
    }
    exampleSelect.value = currentExample;
    // The select only paints the selected headline once its options are
    // connected, so re-assert the value on the next frame.
    requestAnimationFrame(() => { exampleSelect.value = currentExample; });
  }
  fillExamples();
  if (exampleSelect) {
    exampleSelect.addEventListener('change', () => {
      currentExample = exampleSelect.value;
      editor.value = EXAMPLES[currentExample].source;
      if (editorControl) editorControl.refresh();
      runCompile();
    });
  }
  if (editor) {
    editor.value = EXAMPLES[currentExample].source;
    if (editorControl) editorControl.refresh();
  }

  // Output tabs.
  function selectTab(index) {
    if (outputTabs) outputTabs.activeTabIndex = index;
    if (generated) generated.hidden = index !== 0;
    if (diagnostics) diagnostics.hidden = index !== 1;
  }
  if (outputTabs) {
    outputTabs.addEventListener('change', () => selectTab(outputTabs.activeTabIndex));
    // Fallback when the Material bundle is unavailable.
    outputTabs.addEventListener('click', (event) => {
      const tab = event.target.closest('md-primary-tab');
      if (!tab) return;
      selectTab(tab.id === 'tab-diag' ? 1 : 0);
    });
  }

  let busy = false;
  let hasCompiled = false;
  async function runCompile() {
    if (busy) return;
    busy = true;
    hasCompiled = true;
    if (compileBtn) compileBtn.disabled = true;
    if (progress) progress.hidden = false;
    if (status) {
      status.textContent = t('play.compiling');
      status.className = 'output-status';
    }
    try {
      const result = await compileSinter(editor.value);
      if (result.error) throw new Error(result.error);
      lastC = pickMainSource(result.sources);
      if (generated) generated.textContent = lastC || t('play.empty');
      const diagText = (result.diagnostics || '').trim();
      if (diagnostics) diagnostics.textContent = diagText || t('play.empty');
      if (downloadBtn) downloadBtn.disabled = !lastC;
      if (status) {
        status.textContent = formatStatus(result);
        status.className = 'output-status ' + (result.ok ? 'ok' : 'fail');
      }
      selectTab(result.ok || !diagText ? 0 : 1);
    } catch (err) {
      lastC = '';
      if (generated) generated.textContent = t('play.empty');
      if (diagnostics) diagnostics.textContent = String(err && err.message || err);
      if (status) {
        status.textContent = t('play.failed');
        status.className = 'output-status fail';
      }
      selectTab(1);
    } finally {
      busy = false;
      if (compileBtn) compileBtn.disabled = false;
      if (progress) progress.hidden = true;
    }
  }

  if (compileBtn) compileBtn.addEventListener('click', runCompile);

  if (downloadBtn) {
    downloadBtn.addEventListener('click', () => {
      if (!lastC) return;
      const blob = new Blob([lastC], { type: 'text/x-csrc' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'sinter_demo.c';
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
    });
  }

  // Ctrl/Cmd+Enter compiles.
  if (editor) {
    editor.addEventListener('keydown', (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
        e.preventDefault();
        runCompile();
      }
    });
  }

  if (status) status.textContent = t('play.ready');

  // Warm the compiler in the background, then compile the first example so the
  // page demonstrates real output without any click.
  const boot = () => warmCompiler().then(runCompile);
  if ('requestIdleCallback' in window) requestIdleCallback(boot, { timeout: 2500 });
  else setTimeout(boot, 1200);

  return {
    compile: runCompile,
    // Called when the UI language changes: refresh labels without re-binding.
    setTranslate(translate) {
      t = translate;
      fillExamples();
      if (status && !hasCompiled) status.textContent = t('play.ready');
    },
  };
}

export { EXAMPLES };
