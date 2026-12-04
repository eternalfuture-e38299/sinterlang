# Sinter 1.1.0 发布说明 / Release Notes

> 发布日期 / Released: 2026-11-29
> 版本 / Version: `1.1.0`（标准库 `std` 1.6.0）

---

## 中文

### 一句话概括

Sinter 1.1.0 把 Sinter 从「能自举的编译器」推进到「整套可用的语言生态」：动态库支持全部
语言特性，C 互操作双向打通，标准库补齐动态加载与 MD5，编辑器插件成体系，官网与在线
Playground 运行的是**真正的编译器**，并提供 13 个平台的预编译包。

### 亮点

1. **动态库支持全部 Sinter 特性**
   `artifact = "shared"` 的包在构建后生成 `<包名>.sinterlib`——一个**只有声明**的 Sinter
   源文件，导出公开的 `class` / `struct` / `data class` / `enum`、构造签名、字段布局与方法。
   使用者 `import <包名>` 即可调用，编译器记录的 `<gen>/sinterlibs.txt` 会让 `sinter build`
   自动追加 `target_link_directories` / `target_link_libraries` / `BUILD_RPATH`。
   同一机制也能绑定原生库：手写 `m.sinterlib`（`// sinterlib lib=m` +
   `bind C fun sqrt(x: f64): f64`）即可 `import m` 并链接 `-lm`。

2. **C 互操作成为一等公民**
   - `embed C { ... }`：在模块中直接内联 C 代码；
   - `bind C fun name(...)`：**无函数体**时绑定外部 C 符号；
   - `bind C fun name(...) { ... }` 或 `=> expr`：**用 Sinter 实现该 C 符号**，导出与名字
     完全一致的函数，纯 C 工程可直接声明并调用；
   - `artifact = "header"`：面向纯 C 工程的单头文件库（`<包名>.h` + `<包名>.c` 载体 +
     `<MACRO>_IMPLEMENTATION` 宏）。

3. **标准库更完整**
   - `std.dl`：`dlOpen` / `dlSym` / `dlClose` / `dlError`（Windows 为 `LoadLibraryA` 等）；
   - `std.md5`：RFC 1321 MD5，`Md5` 增量摘要类与 `md5` / `md5Hex` / `md5Text` 一次性接口；
   - `std.vector` 等容器与算法补齐；`algo` / `json` / `net` / `toml` / `zip` 归并为
     `std.aes` / `std.json` / `std.net` / `std.toml` / `std.zip`，工程只依赖一个 `std`。

4. **官网与 Playground 运行真实编译器**
   `site/` 使用 Google 官方 `@material/web` 组件与 `@material/material-color-utilities`
   动态取色：统一 M3E 设计、默认 Material 蓝、跟随系统深浅色、可自定义主题色、7 种语言
   （en / zh-CN / ja / ko / de / fr / es，不含繁体中文）。
   Playground 不是手写子集翻译器：`src/wasm` 链接与原生 `sinter` **完全相同**的 `compiler`
   库，用 `zig cc -target wasm32-wasi` 编译成 WebAssembly，浏览器通过
   `@bjorn3/browser_wasi_shim` 提供 WASI 与内存文件系统，挂载用户源码与 `packages/std`，
   调用 `compiler.emitDir` 生成真正的 C 并原样显示诊断，代码不出浏览器。
   WASM 用 `llvm-strip --strip-all` 去掉 DWARF，体积 3.16 MB → 0.98 MB。

5. **编辑器支持**
   CLion 插件 1.1.0（C 代码注入、小写 `embed c`、14 种 IDE 语言本地化、动态库与头文件模板）
   与 Kate 插件 1.1.0；LSP 1.1.0 补齐 `embed C header`、`bind C impl` 等 27 条代码片段。

6. **可移植与可安装**
   导出工程不再写入本机绝对路径；`install.sh` 一条命令装好工具链与 std；
   发布包自带安装脚本与 `packages/std` 源码，离线可装。

### 下载

每个包解压后包含 `sinter`、`sinterd`、`sinter-lsp`、`install.sh`、`packages/std`、
`LICENSE`、`VERSION`、`README.txt`。

| 平台 | 架构 | 文件 | 说明 |
| --- | --- | --- | --- |
| Linux | x86_64 | `linux.x64.zip` | glibc |
| Linux | x86 | `linux.x86.zip` | glibc 32 位 |
| Linux | arm64 | `linux.arm64.zip` | aarch64 |
| Linux | arm | `linux.arm.zip` | armv7 hard-float |
| Windows | x86_64 | `windows.x64.zip` | 仅依赖系统 CRT |
| Windows | x86 | `windows.x86.zip` | 仅依赖系统 CRT |
| Windows | arm64 | `windows.arm64.zip` | 仅依赖系统 CRT |
| macOS | x86_64 | `macos.x86.zip` | Intel |
| macOS | arm64 | `macos.arm64.zip` | Apple Silicon |
| Android / Termux | arm64 | `android.arm64.zip` | 推荐，现代 64 位手机 |
| Android / Termux | arm | `android.arm.zip` | 32 位设备 |
| Android / Termux | x86_64 | `android.x64.zip` | 模拟器 |
| Android / Termux | x86 | `android.x86.zip` | 旧模拟器 |

校验：同目录的 `SHA256SUMS` 可用 `sha256sum -c SHA256SUMS` 验证。完整哈希见
`SHA256SUMS`，下表仅展示前缀。

实际产物体积（1.1.0）：

| 文件 | 大小 | SHA-256（前 16 位） |
| --- | --- | --- |
| `android.arm64.zip` | 613 KB | `12aa653606bb4237` |
| `android.arm.zip` | 1266 KB | `e35c62677623614f` |
| `android.x64.zip` | 651 KB | `499ebe06343acb79` |
| `android.x86.zip` | 774 KB | `d4c28ebc12b0ded6` |
| `linux.arm64.zip` | 609 KB | `1408cf5174eabf8a` |
| `linux.arm.zip` | 1262 KB | `916d0677ac6fb838` |
| `linux.x64.zip` | 636 KB | `4f7ea80d172514ac` |
| `linux.x86.zip` | 789 KB | `649e0209a48b55c2` |
| `macos.arm64.zip` | 616 KB | `ce3b95f7738e5170` |
| `macos.x86.zip` | 713 KB | `0db5778fb933e087` |
| `windows.arm64.zip` | 1099 KB | `448055a144e1f779` |
| `windows.x64.zip` | 1279 KB | `69d9559d60f62a57` |
| `windows.x86.zip` | 1533 KB | `cd146802ccee3077` |

Android 包是标准 PIE 可执行文件，仅依赖 bionic 的 `libc.so` / `libm.so` / `libdl.so`
（解释器 `/system/bin/linker64`），因此可直接在 Termux 中运行。

### 安装

```sh
# 桌面平台
unzip linux.x64.zip -d sinter && cd sinter
sh install.sh --prefix "$HOME/.sinter"
export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.6.0"
sinter --version        # sinter 1.1.0
```

```sh
# Termux（Android）
unzip android.arm64.zip -d sinter && cd sinter
sh install.sh --prefix "$PREFIX"
export PATH="$PREFIX/bin:$PATH"
sinter --version
```

或从源码安装：

```sh
git clone https://github.com/eternalfuture-e38299/sinterlang.git
cd sinterlang
sh install.sh
```

### 升级注意

- `algo`、`json`、`net`、`toml`、`zip` 不再是独立包，改为 `std` 的子模块
  （`std.aes`、`std.json`、`std.net`、`std.toml`、`std.zip`）。把 `sinter.toml` 里这些
  依赖删掉，只保留 `std`。
- `.sinterlib` 只对 `artifact = "shared"` 且确有可导出入口的包生成；纯绑定
  （无函数体的 `bind C fun`）不再写入导出列表，过期的 `exports.sinterlib` 会被清理。
- 仅字面量默认值会保留在 `.sinterlib` 中，其余默认参数需要显式传参。

### 其它

- 版本号统一为 1.1.0（`VERSION`、`src/version.txt`、自举脚本、LSP、CLion/Kate 插件）。
- 运行时新增 `__wasi__` / `__EMSCRIPTEN__` 守卫，WASM 目标不再需要 `execinfo`。
- Windows 目标修复：`src/sinter/src/main.sinter` 的 `pwd.h` / `getpwuid` 仅在非 Windows
  编译，Windows 下改用 `USERPROFILE` 与 `_getcwd`。

---

## English

### In one sentence

Sinter 1.1.0 turns Sinter from "a self-hosting compiler" into "a complete language ecosystem":
dynamic libraries expose the full language surface, C interoperability works in both directions,
the standard library gains a dynamic loader and MD5, editor plugins ship, the website and its
playground run the **real compiler**, and prebuilt packages cover 13 platforms.

### Highlights

1. **Dynamic libraries with the full Sinter feature set**
   A package with `artifact = "shared"` publishes `<name>.sinterlib` — a **declaration-only**
   Sinter module that exports public `class` / `struct` / `data class` / `enum` declarations with
   constructor signatures, field layouts and methods. Consumers just `import <name>`; the
   compiler records the hit in `<gen>/sinterlibs.txt` and `sinter build` adds
   `target_link_directories` / `target_link_libraries` / `BUILD_RPATH` automatically. The same
   file format binds native libraries: a hand-written `m.sinterlib`
   (`// sinterlib lib=m` plus `bind C fun sqrt(x: f64): f64`) makes `import m` link `-lm`.

2. **C interoperability as a first-class feature**
   - `embed C { ... }` inlines C into a module;
   - `bind C fun name(...)` without a body binds an external C symbol;
   - `bind C fun name(...) { ... }` or `=> expr` **implements that C symbol in Sinter**,
     exporting a function under the exact name that plain C can declare and call;
   - `artifact = "header"` produces a single-header library for pure C projects
     (`<name>.h`, a `<name>.c` carrier, and a `<MACRO>_IMPLEMENTATION` switch).

3. **A fuller standard library**
   - `std.dl`: `dlOpen` / `dlSym` / `dlClose` / `dlError` (`LoadLibraryA` and friends on Windows);
   - `std.md5`: RFC 1321 MD5 with an incremental `Md5` class and `md5` / `md5Hex` / `md5Text`;
   - `std.vector` and more containers/algorithms; `algo`, `json`, `net`, `toml`, `zip` are
     folded into `std.aes`, `std.json`, `std.net`, `std.toml`, `std.zip`, so a project needs
     only one `std` dependency.

4. **Website and playground run the real compiler**
   `site/` uses Google's official `@material/web` components and
   `@material/material-color-utilities` dynamic color: one unified M3E design, Material blue by
   default, light/dark following the operating system, a custom theme-color picker, and 7
   languages (en / zh-CN / ja / ko / de / fr / es — no Traditional Chinese).
   The playground is not a hand-written subset translator: `src/wasm` links the **exact same**
   `compiler` library as the native `sinter` binary and is built to WebAssembly with
   `zig cc -target wasm32-wasi`; the page provides WASI and an in-memory filesystem through
   `@bjorn3/browser_wasi_shim`, mounts the user's source plus `packages/std`, and calls
   `compiler.emitDir` to produce genuine C and the real diagnostics. Nothing is uploaded.
   The module is run through `llvm-strip --strip-all`, dropping DWARF (3.16 MB → 0.98 MB).

5. **Editor support**
   CLion plugin 1.1.0 (C injection, lowercase `embed c`, 14 IDE-language localizations, shared
   library and header templates) and Kate plugin 1.1.0; the language server reports 1.1.0 and
   adds snippets for `embed C header` and `bind C impl` (27 snippets kept in sync).

6. **Portable and installable**
   Exported projects contain only relative paths; `install.sh` installs the toolchain and std in
   one step; release bundles carry the installer and the `packages/std` sources, so they install
   offline.

### Downloads

Each archive contains `sinter`, `sinterd`, `sinter-lsp`, `install.sh`, `packages/std`,
`LICENSE`, `VERSION` and `README.txt`.

| Platform | Arch | File | Notes |
| --- | --- | --- | --- |
| Linux | x86_64 | `linux.x64.zip` | glibc |
| Linux | x86 | `linux.x86.zip` | 32-bit glibc |
| Linux | arm64 | `linux.arm64.zip` | aarch64 |
| Linux | arm | `linux.arm.zip` | armv7 hard-float |
| Windows | x86_64 | `windows.x64.zip` | system CRT only |
| Windows | x86 | `windows.x86.zip` | system CRT only |
| Windows | arm64 | `windows.arm64.zip` | system CRT only |
| macOS | x86_64 | `macos.x86.zip` | Intel |
| macOS | arm64 | `macos.arm64.zip` | Apple Silicon |
| Android / Termux | arm64 | `android.arm64.zip` | recommended for modern phones |
| Android / Termux | arm | `android.arm.zip` | 32-bit devices |
| Android / Termux | x86_64 | `android.x64.zip` | emulators |
| Android / Termux | x86 | `android.x86.zip` | older emulators |

Verify with the `SHA256SUMS` file shipped beside the archives:
`sha256sum -c SHA256SUMS`. Full hashes are in `SHA256SUMS`; the table shows prefixes only.

Actual artifact sizes (1.1.0):

| File | Size | SHA-256 (first 16) |
| --- | --- | --- |
| `android.arm64.zip` | 613 KB | `12aa653606bb4237` |
| `android.arm.zip` | 1266 KB | `e35c62677623614f` |
| `android.x64.zip` | 651 KB | `499ebe06343acb79` |
| `android.x86.zip` | 774 KB | `d4c28ebc12b0ded6` |
| `linux.arm64.zip` | 609 KB | `1408cf5174eabf8a` |
| `linux.arm.zip` | 1262 KB | `916d0677ac6fb838` |
| `linux.x64.zip` | 636 KB | `4f7ea80d172514ac` |
| `linux.x86.zip` | 789 KB | `649e0209a48b55c2` |
| `macos.arm64.zip` | 616 KB | `ce3b95f7738e5170` |
| `macos.x86.zip` | 713 KB | `0db5778fb933e087` |
| `windows.arm64.zip` | 1099 KB | `448055a144e1f779` |
| `windows.x64.zip` | 1279 KB | `69d9559d60f62a57` |
| `windows.x86.zip` | 1533 KB | `cd146802ccee3077` |

The Android archives are ordinary PIE executables that link only bionic's
`libc.so` / `libm.so` / `libdl.so` (interpreter `/system/bin/linker64`), so they
run directly in Termux.

### Install

```sh
# Desktop
unzip linux.x64.zip -d sinter && cd sinter
sh install.sh --prefix "$HOME/.sinter"
export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.6.0"
sinter --version        # sinter 1.1.0
```

```sh
# Termux (Android)
unzip android.arm64.zip -d sinter && cd sinter
sh install.sh --prefix "$PREFIX"
export PATH="$PREFIX/bin:$PATH"
sinter --version
```

Or build from source:

```sh
git clone https://github.com/eternalfuture-e38299/sinterlang.git
cd sinterlang
sh install.sh
```

### Upgrade notes

- `algo`, `json`, `net`, `toml` and `zip` are no longer separate packages; they are `std`
  submodules (`std.aes`, `std.json`, `std.net`, `std.toml`, `std.zip`). Remove those
  dependencies from `sinter.toml` and keep only `std`.
- A `.sinterlib` is generated only for `artifact = "shared"` packages that actually export
  something; bodyless `bind C fun` bindings are no longer advertised, and stale
  `exports.sinterlib` files are removed.
- Only literal defaults are preserved in `.sinterlib`; other default arguments must be passed
  explicitly.

### Other

- Versions are aligned on 1.1.0 (`VERSION`, `src/version.txt`, the bootstrap script, the language
  server, the CLion and Kate plugins).
- The runtime gained `__wasi__` / `__EMSCRIPTEN__` guards, so the WASM target no longer needs
  `execinfo`.
- Windows fix: the embedded C in `src/sinter/src/main.sinter` now compiles `pwd.h` / `getpwuid`
  only off Windows and uses `USERPROFILE` plus `_getcwd` there.
