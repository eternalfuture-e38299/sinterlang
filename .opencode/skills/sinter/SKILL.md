---
name: sinter
description: Learn, write, review, debug, and extend Sinter (the statically typed, no-GC language that compiles to readable C) quickly and safely. Use when working with .sinter files, sinter.toml, std / std-lite, the self-hosted sinter compiler, sinterd, sinter-lsp, C interop / .sinterlib, or the official static site.
---

# Sinter quick-start skill

Start with `docs/AI_SKILL.md` (full AI-oriented guide) in this repository; it contains the mental model, compile-safe syntax cheat sheet, ownership/RAII rules, std module map, CLI, testing gates, platform verification status and pitfalls. Authoritative references: `docs/LANGUAGE.md`, `docs/EXTENSIONS.md`, `docs/STD.md`, `docs/SELFHOST_PACKAGES.md`, `docs/PLATFORM.md`, `docs/RELEASE_1.4.0.md`.

## Non-negotiables

- Sinter compiles `.sinter` to readable C (`sinter_<module>.c/.h` + runtime); one `sinter` binary is compiler + package manager; no VM/GC.
- `import std` only provides a minimal prelude. `List`, `Map`, `HashMap`, `arrayOf`, string extensions, math, files, etc. need their explicit `import std.<module>`.
- Check `docs/EXTENSIONS.md` before using annotations/syntax: only use implemented features; parsed-but-unimplemented syntax must error `E_NOT_IMPLEMENTED` or warn `W_IGNORED`.
- Ownership is explicit: `copy()` deep copies, `move()` transfers and nulls the source, `~Type()` / `del` release resources, `defer`/`errdefer` run LIFO before destructors. Avoid duplicate `del`, escaping pointers, and dangling temporaries.
- `a..b` is inclusive; `try/catch (e: str)` catches string throws; `@sync` is implemented, but `@nosync`, `@bounds`, `@reflect`, `span<T>`, `?->`, extension properties, `break value`, etc. are not.
- Shared libraries: `.sinterlib` defaults to runtime dlopen (errors `E_DL_OPEN` / `E_DL_SYMBOL`), `// sinterlib link` restores link mode; generics and async cannot cross the shared-library ABI.
- Never weaken tests or skip failing cases. Compiler changes need a minimal repro + regression case and doc updates.

## Typical workflow

```sh
# build/bootstrap the compiler (inside the Sinter repo)
BOOT=$PWD/src/sinter/build/cmake/sinter OUT=/tmp/opencode/bin/sinter sh tool/rebuild.sh

# project commands
sinter init myapp && sinter build --run
sinter check
sinter fmt src/
sinter emit-c out/
```

## Validation gates (run from repo root with your rebuilt compiler)

```sh
CC=clang SINTER_TEST_JOBS=8 sh tests/check.sh /tmp/opencode/bin/sinter      # main regression
CC=clang sh tests/check_sinter.sh /tmp/opencode/bin/sinter                 # self-host + fixpoint + tools
CC=clang sh tests/check_sinter_lsp.sh /tmp/opencode/bin/sinter             # LSP protocol
sh tests/check_site.sh                                                     # static site
git diff --check
```

## Minimal valid program

```sinter
module hello
import std
import std.string

fun main(): void {
    println("hello, sinter")
    println("upper = ${"sinter".uppercase()}")
}
```

Read `docs/AI_SKILL.md` before making non-trivial language, ownership, C-interop or compiler changes.
