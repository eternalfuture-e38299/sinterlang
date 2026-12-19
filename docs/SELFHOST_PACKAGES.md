# 自举包管理器与构建前端

> 中文在前，英文在后。本文描述 [`../src/sinter/`](../src/sinter/) —— 用 Sinter 自己实现的
> 包管理器与构建前端。原初 C++ 实现只存在于历史分支：
> <https://github.com/eternalfuture-e38299/sinterlang/tree/bootstrap-compiler>。

## 中文

### 1. 准备

本机已验证的二进制位于 `/home/eternalfuture/bin/sinter/`：

```sh
BIN=/home/eternalfuture/bin/sinter
export CC=clang

"$BIN/sinter" --version     # sinter 1.4.0
"$BIN/sinter" --help
```

环境变量：

| 变量 | 用途 |
| --- | --- |
| `SINTER_CC` | 显式指定宿主 C 编译器；**留空则交给 CMake 自己选**（CLion 工具链 / 系统默认） |
| `CC` | 同上，`SINTER_CC` 未设置时的备选（Autotools 惯例） |
| `SINTER_CMAKE` | 显式指定可用 cmake；未设置时自动探测 |
| `SINTER_TARGET` | 交叉目标三元组，使用 `zig cc -target` |
| `SINTER_ZIG` | 指定 Zig 可执行文件 |
| `SINTER_BUILD_DIR` | 覆盖构建目录，默认 `build/cmake` |
| `SINTER_HOME` | 已安装包根目录，默认 `~/.sinter/packages` |
| `SINTER_CSTD` / `SINTER_OPT` / `SINTER_JOBS` | 覆盖清单中的 C 标准、优化级别与并行数 |

CMake 探测顺序：`SINTER_CMAKE` → `~/.local/bin/cmake` → CLion 自带 cmake →
`/usr/local/bin/cmake` → PATH。候选必须输出 `cmake version ...` 且不能包含 `CMAKE_ROOT`
错误，因此本机坏掉的 `/usr/bin/cmake` 会被自动跳过。

### 2. 快速开始

```sh
BIN=/home/eternalfuture/bin/sinter
REPO=/home/eternalfuture/CLionProjects/cinder/Sinter

cd "$REPO/examples/hello"
CC=clang "$BIN/sinter" build --run -j8
```

新建工程：

```sh
"$BIN/sinter" init myapp
cd myapp
"$BIN/sinter" build --run -j8
```

`init` 生成 `sinter.toml`、`src/main.sinter` 和 `version.txt`。模板中的 `std = "*"` 需要
`SINTER_HOME` 中已安装 std；本仓库自己的工程全部使用相对 `path:` 依赖，不依赖全局安装。

### 3. 命令

| 命令 | 说明 |
| --- | --- |
| `init [名字]` | 创建最小工程，默认名 `myapp` |
| `build [--run] [--debug\|--release] [--opt 0..3\|s\|z\|g] [-jN] [--cstd <std>]` | 生成 C 与 CMake 并构建；`--run` 随后运行；`-j8`、`-j 8`、`--jobs 8` 等价 |
| `emit-c [目录]` | 只生成 runtime、每模块 `.c/.h` 与源文件清单 |
| `emit-cmake [目录]` | 生成 `CMakeLists.txt` 与全部 C 源文件，供导出 |
| `tree` | 打印递归依赖树 |
| `install` | 解析版本并写 `sinter.lock`（不下载） |
| `add <包>[@版本]` / `remove <包>` | 在清单中增删依赖 |
| `list` / `search <关键词>` | 列出/搜索 `SINTER_HOME` 中的本地包 |
| `info` | 打印解析后的清单与 include 路径 |
| `clean` | 删除 `build/`，保留 `sinter.lock` |
| `fmt <文件>...` | 原地格式化 Sinter 源码 |
| `--version` / `-V` / `--help` / `-h` / `help` | 版本与帮助 |

`build` 流程：读清单 → 解析 `path:` / 已安装依赖 → 进程内调用编译器生成 C → 生成可移植
CMake → 选择可用 cmake 并并行构建。

### 4. `sinter.toml`

#### 4.1 示例

```toml
[package]
name = "demo"
version = "file:../version.txt"
entry = "src/main.sinter"
artifact = "exe"
description = "示例工程"

[dependencies]
std = { version = "1.9.0", source = "path:../../packages/std" }
syntax = { version = "1.4.0", source = "path:../libs/syntax" }

[build]
opt = "2"
cstd = "c99"

[link]
subdirs = ["libs/greet"]
libs = ["greet"]
includes = ["${CMAKE_CURRENT_SOURCE_DIR}/libs/greet/include"]
defs = ["DEMO_LINUX=1"]
options = ["-static-libgcc"]
```

- `artifact = "exe"` 产出可执行文件；`static` 产出 `lib<name>.a`；`shared` 产出动态库
  （Linux `lib<name>.so`、macOS `lib<name>.dylib`、Windows `<name>.dll`），并在清单旁生成
  `<name>.sinterlib` 声明模块；`header` 不产二进制。`sinter build` 会据此生成
  `add_executable` / `add_library(... STATIC)` / `add_library(... SHARED)`，所以库包不需要
  `main`。只有 `exe`（或省略 `artifact`）才会被 `--run` 执行。
- `source = "path:..."` 相对清单所在目录解析，绝对路径也支持。本仓库实际相对路径：
  - `src/<tool>/sinter.toml` → `../../packages/<pkg>` 与 `../libs/<lib>`
  - `src/libs/<lib>/sinter.toml` → `../../../packages/std` 与 `../<lib>`
  - `examples/<name>/sinter.toml` → `../../packages/std`
  - `tests/cases/<name>/sinter.toml` → `../../../packages/<pkg>`
- `target` 只在 `path:` 依赖本身带 CMake 工程时用于 `target_link_libraries`；省略则用依赖名。
- `[link]` 的 `subdirs` / `libs` / `includes` / `defs` / `options` 会写入生成的 CMake；
  `defs` 按名字去重，`options` 支持逗号参数如 `"-Wl,--gc-sections"`。
- `[link.android]`、`[link.mingw]`、`[[link.condition]]` 等条件块也支持。

#### 4.2 版本与文件引用

`version` 支持 `file:`，路径相对清单目录解析。自举工具统一指向 `src/version.txt`，例如
`src/sinter/sinter.toml` 写 `file:../version.txt`，`src/libs/syntax/sinter.toml` 写
`file:../../version.txt`。仓库根 `VERSION` 是脚本读取的副本；两者内容均为 `1.4.0`。
若文件缺失，会回退到根 `VERSION`，再回退到 `SINTER_VERSION`。`build` 会把解析结果以
`-DSINTER_VERSION_STRING="..."` 传给生成的 C。

### 5. 依赖与包目录

```text
.
├── packages/             统一标准库：std（含 json/toml/zip/aes/net 模块）
│   └── std/src/std/      std.string / std.list / std.hashmap / std.arrays / …
├── src/libs/             编译器自身库：syntax、sem、codegen、cfront、sfmt、sver
└── src/<tool>/           sinter、sinterd、sinter-lsp
```

`collectIncludes` 会同时把每个 `path:` 依赖的根目录与 `src/` 加入 include 路径，所以
`import json` 与 `import algo.aes` 这类不同布局都能解析。`std` 只是 prelude，
`std.string`、`std.list` 等非 prelude 模块必须显式导入。

#### 5.1 动态库与 `.sinterlib`

`.sinterlib` 是**只有声明**的 Sinter 源文件：`module <名字>` 加若干
`bind C fun <名字>[<C 符号>](a0: <类型>, ...): <返回>`，没有函数体。两种来源：

1. **Sinter 动态库**：`artifact = "shared"` 的包在构建后，只有当入口模块确实导出了
   `pub` 类型 / 函数，或实现了带函数体的 `bind C fun` 时，才会在 `sinter.toml` 旁写出
   `<包名>.sinterlib`。其它 artifact 不生成；纯绑定外部符号的无函数体 `bind C fun` 也不算导出项。
   文件列出公开类型与函数：类 / 结构体 / 枚举带构造签名、字段与方法声明，自由函数带
   `[<C 符号>]` 别名（如 `sh_mlib_add`）。使用方的 C 后端据此再生出**布局一致**的结构体定义与外部原型。
2. **原生动态库**：手写一份，用首行 `// sinterlib lib=<名字>` 指定库名（省略则用文件名），
   例如 `m.sinterlib` 里写 `bind C fun sqrt(x: f64): f64` 可在运行时加载 `libm.so`/`libm.dylib`/`m.dll`。

使用方只需要：

```sinter
import mlib
```

`import` 会在 `src/` 和 include 路径里找 `.sinter`，找不到再找 `.sinterlib`。编译器把命中的
库记到 `<gen>/sinterlibs.txt`（`目录<TAB>库名<TAB>dlopen` 表示运行时加载；`// sinterlib link`
时省略第三列）。

**运行时 `dlopen`（默认）**：导入 `.sinterlib` 不再强制链接 `-l<lib>` 或在 ELF 中产生
`DT_NEEDED` 依赖。编译后端为该模块每个导出符号生成同名 C wrapper，首次调用时通过
`dlopen`/`dlsym`（Windows 为 `LoadLibraryA`/`GetProcAddress`，macOS 为 `.dylib`，Linux/Android
为 `.so`）惰性解析真实符号；类构造/析构/拷贝、结构体、载荷枚举、方法、`data` 辅助与
`__to_str`/`__type_name` 都按同一 ABI 生成 wrapper。模块级 `pub var` 全局由 dlopen 模块生成
`T* __sdl_g_<module>_<symbol>(void)` 访问器：首次访问经 `dlsym` 取得库中真实变量并缓存，
消费者生成代码里的读取、赋值/复合赋值、成员访问、`&`、`del` 清理和字符串/值结构体操作都
发出 `(*accessor())` 左值，不直接生成 `extern` 变量；共享库构建会把 `pub var` 写入
`.sinterlib`，手写 `.sinterlib` 也可声明全局并用 `@export("c_symbol")` 指定真实符号。查找顺序覆盖：`dlopen=<路径或 soname>` /
`path=` / `file=` 显式候选、`.sinterlib` 所在目录、`<目录>/build/cmake/`、以及系统加载器搜索
路径（如 `lib<库名>.so`）。加载失败抛 `error[E_DL_OPEN]`，缺符号抛 `error[E_DL_SYMBOL]`，
可被 Sinter `try`/`catch` 捕获；生成 CMake 需要时链接 `${CMAKE_DL_LIBS}`。

**显式链接模式**：在 `.sinterlib` 开头写 `// sinterlib link`（可与 `lib=<名字>` 同用）恢复
link-time 绑定：`sinter build` 在 CMake 中追加 `target_link_directories` /
`target_link_libraries(<name> PRIVATE <lib>)` 与 `BUILD_RPATH`，与旧行为一致。`dlopen` 与
`link` 都是首部注释指令，可多行书写。依赖包也可以直接提供 `sinter.toml` 和一个
`artifact = "shared"` 的工程；`collectIncludes` 已把它的根目录加进搜索路径。

> `pub class` / `struct` / `data class` / `enum`（含带载荷枚举）会带完整字段与公开方法导出，
> 构造参数顺序与字段顺序保持一致，因此布局与库构建完全相同。默认值只有字面量会被保留，
> 其余默认参数需要在调用方显式传入。动态库还会生成 `sinter_<module>_abi.h`：固定布局、
> 析构守卫、按声明顺序的方法表序号、枚举 tag 常量与 case 名字符串表；字符串 `str` 按
> `sinter_string` 胖指针传值，`cstr` 是调用期有效的 `const char*`。
> 泛型仍是语言特性，但**不能跨动态库 ABI 导出**：泛型声明或 `Box<i32>` 这类实例出现在
> `pub` 导出集合中会报 `E_EXPORT_GENERIC`；请改用非泛型类型，或在本模块内定义具名单态
> 别名后再导出。带载荷枚举的新 case 只能追加到末尾，不能插入中间。

`artifact = "header"` 面向纯 C 工程：构建会在包根写出 `<包名>.h`（只有 C 声明）、
`<包名>.c`（定义 `SINTER_<包名大写>_IMPLEMENTATION` 后包含头文件）以及 `<包名>_gen/`
（生成的 C 与头文件）。只包含 `<包名>.h` 得到声明；编译 `<包名>.c` 或自行定义该宏即得到实现。
包内手写 `.c` 文件也会一起进入实现段。

### 6. 可移植 CMake 与交叉构建

生成物包括 `sinter_runtime.c/.h`、每模块一个 `sinter_<module>.c/.h`、`sources.cmake` 与
`CMakeLists.txt`；项目里手写的 `.c` / `.h` 也会复制进 `gen/`，生成 C 直接按相对路径包含它们。
所有路径基于 `${CMAKE_CURRENT_LIST_DIR}`；子构建放在 `${CMAKE_CURRENT_BINARY_DIR}/deps/...`。
输出中**没有** `SINTER_ROOT` / `CMAKE_ROOT` 自定义根变量，也不再有
`target_include_directories(<包名> PUBLIC /home/.../src/<包名>)` 这样的本机绝对路径，
可以把生成目录拷到另一台机器再 configure。

含 `CMakeLists.txt` 的 `path:` 依赖通过 `add_subdirectory` 引入并自动链接。Release 构建在
Linux/Android 使用 `--strip-all`，macOS 使用 `-S`；Debug 保留符号。

```sh
SINTER_TARGET=x86_64-windows-gnu "$BIN/sinter" build -j8
SINTER_TARGET=aarch64-macos-none  "$BIN/sinter" build -j8
```

最终 C 编译/链接由 `zig cc -target` 完成；`tests/cross.sh` 默认覆盖 6 个目标 × 4 个工具。

### 7. 全平台发布包

`tool/build_release.sh` 会一次性构建 13 个目标并打包到仓库根的 `build/`：

```sh
sh tool/build_release.sh                  # 全部平台
sh tool/build_release.sh linux.x64 android.arm64   # 只构建指定目标
```

输出文件名为 `<platform>.<arch>.zip`，每个压缩包包含 `sinter`、`sinterd`、
`sinter-lsp`、`LICENSE`、`VERSION` 和 `README.txt`。

| 压缩包 | Zig 目标 |
| --- | --- |
| `linux.x64.zip` | `x86_64-linux-gnu` |
| `linux.x86.zip` | `x86-linux-gnu` |
| `linux.arm64.zip` | `aarch64-linux-gnu` |
| `linux.arm.zip` | `arm-linux-gnueabihf` |
| `windows.x64.zip` | `x86_64-windows-gnu` |
| `windows.x86.zip` | `x86-windows-gnu` |
| `windows.arm64.zip` | `aarch64-windows-gnu` |
| `macos.x86.zip` | `x86_64-macos-none` |
| `macos.arm64.zip` | `aarch64-macos-none` |

Android 目标使用 NDK 28.2.13676358 的 clang，通过 `tool/android-ndk-cc.sh` 转发；
默认 NDK 路径为 `/home/eternalfuture/Android/Sdk/ndk/28.2.13676358`，可用
`ANDROID_NDK_HOME` 覆盖。

| 压缩包 | NDK 目标 |
| --- | --- |
| `android.arm64.zip` | `aarch64-linux-android24` |
| `android.arm.zip` | `armv7a-linux-androideabi24` |
| `android.x64.zip` | `x86_64-linux-android24` |
| `android.x86.zip` | `i686-linux-android24` |

Android 目标不链接独立的 `pthread`（bionic 已提供），生成的 CMake 会改用 `m dl`。

### 8. 排错

- `import not found: std` —— 清单 `path:` 相对层级不对，或工程被单独复制到临时目录时丢了
  `packages/`。`tests/check.sh` 会保留相对层级并链接 `packages/`。
- `Could not find CMAKE_ROOT` —— 系统 cmake 坏了；设置 `SINTER_CMAKE` 指向可用版本，或依靠
  自动探测（本机为 `~/.local/bin/cmake`）。
- `sinter: compile failed` —— 查看上方 `line:col` 诊断；当前后端不支持的语法见
  [`LANGUAGE.md`](LANGUAGE.md)。
- `version is empty` —— `file:` 指向的版本文件不存在，且没有根 `VERSION` / `SINTER_VERSION`
  兜底。

---

## English

### 1. Setup

Validated binaries are in `/home/eternalfuture/bin/sinter/`:

```sh
BIN=/home/eternalfuture/bin/sinter
export CC=clang

"$BIN/sinter" --version     # sinter 1.4.0
"$BIN/sinter" --help
```

Environment variables:

| Variable | Purpose |
| --- | --- |
| `SINTER_CC` | explicit host C compiler; **unset means let CMake choose** (CLion toolchain / system default) |
| `CC` | fallback when `SINTER_CC` is unset (Autotools convention) |
| `SINTER_CMAKE` | explicit working cmake; otherwise auto-detected |
| `SINTER_TARGET` | cross triple, uses `zig cc -target` |
| `SINTER_ZIG` | explicit Zig executable |
| `SINTER_BUILD_DIR` | build directory override (default `build/cmake`) |
| `SINTER_HOME` | installed package root, default `~/.sinter/packages` |
| `SINTER_CSTD` / `SINTER_OPT` / `SINTER_JOBS` | override manifest C standard, opt level and parallelism |

CMake detection order: `SINTER_CMAKE` → `~/.local/bin/cmake` → CLion-bundled cmake →
`/usr/local/bin/cmake` → PATH. A candidate must print `cmake version ...` and must not contain a
`CMAKE_ROOT` error, so the broken `/usr/bin/cmake` on this machine is skipped.

### 2. Quick start

```sh
BIN=/home/eternalfuture/bin/sinter
REPO=/home/eternalfuture/CLionProjects/cinder/Sinter

cd "$REPO/examples/hello"
CC=clang "$BIN/sinter" build --run -j8
```

Create a new project:

```sh
"$BIN/sinter" init myapp
cd myapp
"$BIN/sinter" build --run -j8
```

`init` writes `sinter.toml`, `src/main.sinter` and `version.txt`. Its `std = "*"` requires an
installed std under `SINTER_HOME`; projects in this repo use relative `path:` dependencies and need
no global install.

### 3. Commands

| Command | Description |
| --- | --- |
| `init [name]` | create a minimal project; default name `myapp` |
| `build [--run] [--debug\|--release] [--opt 0..3\|s\|z\|g] [-jN] [--cstd <std>]` | emit C/CMake and build; `--run` then executes; `-j8`, `-j 8`, `--jobs 8` are equivalent |
| `emit-c [dir]` | emit runtime, per-module `.c/.h` and source list only |
| `emit-cmake [dir]` | emit `CMakeLists.txt` plus all C sources for export |
| `tree` | print the recursive dependency tree |
| `install` | resolve versions and write `sinter.lock` (no download) |
| `add <pkg>[@version]` / `remove <pkg>` | add/remove a dependency |
| `list` / `search <keyword>` | list/search local packages in `SINTER_HOME` |
| `info` | print the resolved manifest and include paths |
| `clean` | remove `build/`, keep `sinter.lock` |
| `fmt <file>...` | format Sinter sources in place |
| `--version` / `-V` / `--help` / `-h` / `help` | version and help |

`build` reads the manifest → resolves `path:`/installed dependencies → calls the embedded compiler to emit C
→ generates portable CMake → picks a working cmake and builds in parallel.

### 4. `sinter.toml`

#### 4.1 Example

```toml
[package]
name = "demo"
version = "file:../version.txt"
entry = "src/main.sinter"
artifact = "exe"
description = "demo project"

[dependencies]
std = { version = "1.9.0", source = "path:../../packages/std" }
syntax = { version = "1.4.0", source = "path:../libs/syntax" }

[build]
opt = "2"
cstd = "c99"

[link]
subdirs = ["libs/greet"]
libs = ["greet"]
includes = ["${CMAKE_CURRENT_SOURCE_DIR}/libs/greet/include"]
defs = ["DEMO_LINUX=1"]
options = ["-static-libgcc"]
```

- `artifact = "exe"` produces an executable; `static` produces `lib<name>.a`; `shared` produces
  a dynamic library (Linux `lib<name>.so`, macOS `lib<name>.dylib`, Windows `<name>.dll`) and
  publishes `<name>.sinterlib` next to the manifest; `header` produces no binary. `sinter build`
  emits `add_executable` / `add_library(... STATIC)` / `add_library(... SHARED)` accordingly, so
  library packages need no `main`. Only `exe` (or an omitted `artifact`) is launched by `--run`.
- `source = "path:..."` is relative to the manifest directory; absolute paths also work. Actual
  relative paths in this repo:
  - `src/<tool>/sinter.toml` → `../../packages/<pkg>` and `../libs/<lib>`
  - `src/libs/<lib>/sinter.toml` → `../../../packages/std` and `../<lib>`
  - `examples/<name>/sinter.toml` → `../../packages/std`
  - `tests/cases/<name>/sinter.toml` → `../../../packages/<pkg>`
- `target` is only used for `target_link_libraries` when a `path:` dependency contains a CMake
  project; it defaults to the dependency name.
- `[link]` arrays `subdirs` / `libs` / `includes` / `defs` / `options` are written into generated
  CMake; `defs` are deduplicated by name and `options` preserve commas such as `"-Wl,--gc-sections"`.
- Conditional blocks such as `[link.android]`, `[link.mingw]` and `[[link.condition]]` are supported.

#### 4.2 Versions and file references

`version` supports `file:`, resolved relative to the manifest directory. Self-hosted tools point at
`src/version.txt`: `src/sinter/sinter.toml` uses `file:../version.txt`, while
`src/libs/syntax/sinter.toml` uses `file:../../version.txt`. Repository-root `VERSION` is a copy
used by scripts; both contain `1.4.0`. If the file is missing, resolution falls back to root
`VERSION`, then `SINTER_VERSION`. The result is passed to generated C as
`-DSINTER_VERSION_STRING="..."`.

### 5. Dependencies and package directories

```text
.
├── packages/             unified std package (json/toml/zip/aes/net modules)
│   └── std/src/std/      std.string / std.list / std.hashmap / std.arrays / …
├── src/libs/             compiler libraries: syntax, sem, codegen, cfront, sfmt, sver
└── src/<tool>/           sinter, sinterd, sinter-lsp
```

`collectIncludes` adds both the root and `src/` directory of each `path:` dependency to the include
path, so layouts such as `import json` and `import algo.aes` both resolve. `std` is only the
prelude; non-prelude modules such as `std.string` and `std.list` need explicit imports.

#### 5.1 Dynamic libraries and `.sinterlib`

A `.sinterlib` is a **declaration-only** Sinter source file: `module <name>` plus several
`bind C fun <name>[<c symbol>](a0: <type>, ...): <ret>` lines, with no bodies. There are two sources:

1. **Sinter dynamic libraries** — a package with `artifact = "shared"` publishes
   `<package>.sinterlib` next to `sinter.toml` after `sinter build`, but only when its entry module
   actually exports something: `pub` types/functions, or a `bind C fun` with a Sinter body.
   Other artifact kinds generate none, and bodyless `bind C fun` bindings (imports of external C
   symbols) are not exports. The file lists public types and functions: classes / structs / enums
   with constructor signatures, field layouts and method declarations, plus free functions with the
   `[<c symbol>]` alias (e.g. `sh_mlib_add`). The consumer's C backend regenerates a
   **layout-identical** struct and extern prototypes, then links the shared object.
2. **Native dynamic libraries** — write one by hand. A first-line `// sinterlib lib=<name>`
   directive sets the library name (the file name is used otherwise), so `m.sinterlib` containing
   `bind C fun sqrt(x: f64): f64` can load `libm.so` / `libm.dylib` / `m.dll` at run time.

The consumer only writes:

```sinter
import mlib
```

`import` searches for `.sinter` in `src/` and the include paths first, then `.sinterlib`. The
compiler records each hit in `<gen>/sinterlibs.txt` (`dir<TAB>libname<TAB>dlopen` for runtime
loading; `// sinterlib link` omits the third column).

**Runtime `dlopen` (default)**: importing a `.sinterlib` no longer forces `-l<lib>` or a
`DT_NEEDED` entry. The C backend emits a same-named wrapper for every exported symbol; on first use
it resolves the real symbol lazily through `dlopen`/`dlsym` (Windows `LoadLibraryA`/`GetProcAddress`,
macOS `.dylib`, Linux/Android `.so`). Class constructors/destructors/copies, structs, payload enums,
methods, `data` helpers and `__to_str`/`__type_name` all use the same ABI wrappers. Module-level
`pub var` globals are exposed through generated `T* __sdl_g_<module>_<symbol>(void)` accessors: the
first access resolves and caches the real variable with `dlsym`, and consumer C uses the
`(*accessor())` lvalue for reads, assignments/compound assignments, member access, `&`, `del`
cleanup and string/value-struct operations instead of an `extern` variable; shared-library builds
export `pub var` globals into `.sinterlib`, and hand-written `.sinterlib` globals may use
`@export("c_symbol")` for the real symbol. Search candidates cover `dlopen=<path-or-soname>` /
`path=` / `file=` overrides, the `.sinterlib` directory, `<dir>/build/cmake/`, and the system loader
search path (for example `lib<name>.so`). A load failure throws `error[E_DL_OPEN]`; a missing symbol
throws `error[E_DL_SYMBOL]`, both catchable with Sinter `try`/`catch`. The generated CMake links
`${CMAKE_DL_LIBS}` when needed.

**Explicit link mode**: put `// sinterlib link` in the leading directive comments (optionally with
`lib=<name>`) to restore link-time binding. `sinter build` then adds `target_link_directories`,
`target_link_libraries(<name> PRIVATE <lib>)` and `BUILD_RPATH` exactly as before. `dlopen` and
`link` are leading comment directives and may span multiple lines. A dependency package can simply
carry a `sinter.toml` with `artifact = "shared"`; `collectIncludes` already puts its root on the
search path.

> `pub class` / `struct` / `data class` / `enum` (including payload enums) are exported with all
> fields and public methods; constructor-parameter order and field order are preserved so the layout
> is identical to the library build. Only literal defaults are reproduced; other default arguments
> must be passed explicitly. A shared library also emits `sinter_<module>_abi.h` with the fixed
> layout, destructor guard, declaration-ordered method ordinals, enum tag constants and case-name
> table; `str` crosses the boundary as a by-value `sinter_string` (length-prefixed fat pointer),
> while `cstr` is a `const char*` valid for the call. Generics remain a language feature but must
> not cross the shared-library ABI: a generic declaration or an instance such as `Box<i32>` in the
> `pub` export set reports `E_EXPORT_GENERIC`; use a non-generic type or a named monomorphic alias
> in the module. New payload-enum cases may only be appended, never inserted.

`artifact = "header"` targets plain C projects: the build writes `<name>.h` (C declarations only),
`<name>.c` (defines `SINTER_<NAME>_IMPLEMENTATION` and includes the header) and `<name>_gen/` (the
generated C and headers) next to the manifest. Including only `<name>.h` gives declarations;
compiling `<name>.c` or defining the macro yields the full implementation, including hand-written
`.c` files from the package.

### 6. Portable CMake and cross builds

Generated output includes `sinter_runtime.c/.h`, one `sinter_<module>.c/.h` per module,
`sources.cmake` and `CMakeLists.txt`; hand-written `.c` / `.h` files from the package are copied
into `gen/` so generated C includes them by relative path. All paths are based on
`${CMAKE_CURRENT_LIST_DIR}`; sub-builds use `${CMAKE_CURRENT_BINARY_DIR}/deps/...`. No
`SINTER_ROOT` / `CMAKE_ROOT` custom root variable and no machine-local absolute path (such as
`target_include_directories(<name> PUBLIC /home/.../src/<name>)`) is emitted, so the generated
directory can be copied before configuring.

A `path:` dependency containing `CMakeLists.txt` is imported via `add_subdirectory` and linked
automatically. A dependency may also use `source = "cmake:../native"`; `sinter` treats it as the
same path and adds the CMake project's include directories. To inspect or import an existing native
project, use:

```sh
"$BIN/sinter" cmake-info path/to/native        # JSON: targets, includes, libs, subdirs, defs
"$BIN/sinter" cmake-import path/to/native      # merge a [link] section into sinter.toml
"$BIN/sinter" ccheck path/to/native            # strict C: missing functions/variables/members
"$BIN/sinter" build --strict                   # run ccheck on project C sources before building
```

Conditional CMake branches are skipped by the reader so host-specific targets never leak into a
generated manifest. `sinter-lsp` uses the same parser for C diagnostics, symbols, hover, definition,
references and completion in opened `.c` / `.h` documents.

Release builds strip with `--strip-all` on Linux/Android and `-S` on macOS; Debug keeps symbols.

```sh
SINTER_TARGET=x86_64-windows-gnu "$BIN/sinter" build -j8
SINTER_TARGET=aarch64-macos-none  "$BIN/sinter" build -j8
```

The final C compile/link is done by `zig cc -target`; `tests/cross.sh` covers six targets times
four tools by default.

### 7. Release bundles for all platforms

`tool/build_release.sh` builds all 13 targets and packages them under the repository-root `build/`
directory:

```sh
sh tool/build_release.sh                           # all platforms
sh tool/build_release.sh linux.x64 android.arm64   # selected targets
```

Files are named `<platform>.<arch>.zip`. Each archive contains `sinter`, `sinterd`,
`sinter-lsp`, `LICENSE`, `VERSION` and `README.txt`.

| Archive | Zig target |
| --- | --- |
| `linux.x64.zip` | `x86_64-linux-gnu` |
| `linux.x86.zip` | `x86-linux-gnu` |
| `linux.arm64.zip` | `aarch64-linux-gnu` |
| `linux.arm.zip` | `arm-linux-gnueabihf` |
| `windows.x64.zip` | `x86_64-windows-gnu` |
| `windows.x86.zip` | `x86-windows-gnu` |
| `windows.arm64.zip` | `aarch64-windows-gnu` |
| `macos.x86.zip` | `x86_64-macos-none` |
| `macos.arm64.zip` | `aarch64-macos-none` |

Android targets use NDK 28.2.13676358 clang through `tool/android-ndk-cc.sh`. The default NDK path
is `/home/eternalfuture/Android/Sdk/ndk/28.2.13676358` and can be overridden with
`ANDROID_NDK_HOME`.

| Archive | NDK target |
| --- | --- |
| `android.arm64.zip` | `aarch64-linux-android24` |
| `android.arm.zip` | `armv7a-linux-androideabi24` |
| `android.x64.zip` | `x86_64-linux-android24` |
| `android.x86.zip` | `i686-linux-android24` |

Android targets do not link a separate `pthread` (bionic provides it); generated CMake uses
`m dl` instead.

### 8. Troubleshooting

- `import not found: std` — wrong relative `path:` level, or the project was copied to a temp
  directory without `packages/`. `tests/check.sh` preserves the relative level and links `packages/`.
- `Could not find CMAKE_ROOT` — the system cmake is broken; set `SINTER_CMAKE` to a working one or
  rely on auto-detection (`~/.local/bin/cmake` here).
- `sinter: compile failed` — inspect the `line:col` diagnostic above it; current backend boundaries are in
  [`LANGUAGE.md`](LANGUAGE.md).
- `version is empty` — the `file:` target is missing and there is no root `VERSION` /
  `SINTER_VERSION` fallback.
