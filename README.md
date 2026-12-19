# Sinter

<p align="left">
  <img src="assets/icon.svg" alt="Sinter" width="88">
</p>

## 中文

### 定位

Sinter 是一门**现代静态类型编译语言**，也是一套完整、可自举的语言工具链。它把 `.sinter`
源码翻译成可读的 C（`sinter_<module>.c/.h` 与一个很小的 `sinter_runtime.c`），再交给
gcc、clang、CMake 或 Zig 完成最终构建。包管理与编译器已融合进同一个 `sinter` 可执行文件，
编译器已内置，不再提供独立的 `sinterc` 入口。

设计目标不是“再发明一个运行时”，而是把现代语言的表达力放在源码层，把部署和互操作留在 C 层：

- **现代语言特性**：模块、静态类型、类与数据类、结构体、枚举、接口、泛型单态化、扩展函数、
  lambda、默认/命名/可变参数、区间、模式式分支、异常、RAII 与 C 互操作。
- **C 作为稳定 ABI**：生成的是普通 C 源码，不依赖专有虚拟机或 GC；可以接入现有 CMake 工程，
  也可以交叉编译到 Linux、macOS、Windows 等目标。
- **工具链自举**：编译器、包管理器、格式化器、守护进程和 LSP 全部用 Sinter 编写，并由自己构建。

### 解决了什么问题

1. **表达力与可部署性的矛盾**：源码层提供高级抽象，产物层只有 C；泛型在编译期单态化，
   类、异常和 RAII 被 lowering 成普通 C 结构与控制流。
2. **构建可移植性**：生成的 `CMakeLists.txt` 只使用 `${CMAKE_CURRENT_LIST_DIR}`，不写入
   `SINTER_ROOT`、`CMAKE_ROOT` 或本机绝对路径；生成目录可以整体拷走再 configure。
3. **环境鲁棒性**：`sinter build` 会自动探测可用 CMake，跳过报 `CMAKE_ROOT` 错误的坏安装，
   并把 `-j8`、`-j 8`、`--jobs 8` 直接传给 `cmake --build --parallel`。
4. **零全局依赖开发**：仓库内 `packages/` 提供标准库和独立包，所有 `sinter.toml` 使用相对
   `path:` 依赖；克隆后可立即构建工具和测试，不依赖 `SINTER_HOME` 预装包。
5. **可验证性**：生成 C 是人类可读的；回归测试同时检查运行输出、生成结构和自编译固定点。

### 适用场景与优势

| 场景 | 做法 |
| --- | --- |
| 独立命令行程序 | `sinter build --run -j8`，默认输出到 `build/cmake/` |
| 接入现有 C/C++ 工程 | `sinter emit-cmake`，把生成的 C 与 CMake 纳入外部工程 |
| 交叉编译 | `SINTER_TARGET=x86_64-windows-gnu sinter build -j8`，由 `zig cc -target` 完成最终构建 |
| 库与复用 | `packages/` 放标准库与独立包；`src/libs/` 放编译器自身库 |
| 编辑器支持 | `sinter-lsp` 提供 Sinter/C 诊断、符号、hover、跳转、扩展函数/重载解析、函数与成员 snippet 补全；官方 VS Code、Kate 与 CLion 插件只做 LSP 前端；`sinter fmt` 统一格式 |
| 严格 C 检查 / CMake 集成 | `sinter ccheck`、`sinter cmake-info`、`sinter cmake-import`、`build --strict` |

优势可以概括为：**源码现代，产物朴素**。类型检查、泛型展开、可见性与资源生命周期尽量在编译期
解决；运行时只保留字符串、数组、分配和少量 ABI 胶水。

生成物按模块切分：每个模块一个 `sinter_<module>.c/.h`，模块头只包含它实际引用的跨模块
`import` 头（标准库 prelude 等保留），外加程序级 `sinter_fwd.h`；非 `pub` 的函数与全局量
生成为 C `static`。前端做可达性裁剪：私有不可达函数、未使用类型与 `__to_str`/`__equals`/
`_del` 辅助按需发出，泛型实例与扩展查找走哈希索引；剩余优化仍交给 C 工具链
（`-O1` 起 `-ffunction-sections`/`-fdata-sections` + 链接期 `--gc-sections`）。

生成 C 保持可读：模块按需发出运行时辅助并带分节注释，控制流展开为普通 `{ }` 与 `else if`
链，去除条件/返回/表达式语句的多余括号和不可达尾部返回；字符串插值与空串路径减少分配。
值类型/负载枚举和泛型类支持逐字段深拷贝与清理，局部 `str` 按所有权自动克隆/释放，打印与
容器 `toString()` 的临时字符串正确释放。编译管线每次只做一次程序级分析并由各模块共享事实，
字典/索引与惰性 AST 子节点缓存避免重复扫描；暖缓存 `sinter build` 优先系统 CMake（约 25ms）。
第 75 轮把覆盖赋值统一为 C++ 风格 RAII：字符串成员旧值经 `sinter_string_assign` 释放，值类型
与拥有资源的类字段在覆盖前按赋值钩子或拷贝构造新值并析构旧值，非拥有引用字段保持裸指针语义，
原生指针索引交由 std 容器管理并配合新槽位零初始化避免别名 UAF。
第 76 轮把 text/typeName/equals/hash/compare 辅助按真实类型精确裁剪，并补齐泛型实例、数组字段/
构造参数/枚举常量初始化、枚举析构与 copy/move/assign 钩子、值类型与容器所有权边界；异常路径
改用运行时清理栈登记局部析构回调，支持同函数/跨函数展开、finally 在所有返回/重抛路径执行和
跨模块显式 `std.*` include 精确裁剪。

### 语言特性一览

Sinter 是具备多种特性的现代语言，当前 C 后端已支持：

- **模块系统**：`module` 声明与 `import`；`std` 是 prelude，其他模块需显式导入。
- **类型与变量**：`val` / `var`；`i8..u64`、`f32/f64`、`bool`、`char`、`str`、`ptr`、`cstr`；
  定长数组 `i64[3]`、指针 `*T`、引用 `&T`、可空 `T?`、`null` 与 `as` 转换。
- **表达式**：算术、比较、逻辑、位运算、复合赋值、三元 `?:`、字符串插值 `"${expr}"`、
  十进制及 `0x`/`0b`/`0o` 字面量、闭区间 `..`。
- **控制流**：`if`/`else`、`while`、`for (x in a..b)`、`break`、`continue`、`when` 语句。
- **函数式能力**：表达式体函数、`=>`、`ret`/`return`、默认参数、命名参数、可变参数、
  重载链接名、扩展函数、lambda 与函数类型参数。
- **面向对象与抽象**：`class`、`struct`、`data class`、`enum`、`interface`、`annotation class`、
  构造与析构、方法/运算符/构造函数重载、`self`/`this`、继承与虚表、`pub`/`priv` 可见性。
- **泛型**：泛型函数与泛型类在语义分析前单态化，无装箱与运行时类型擦除开销。
- **错误处理与资源**：`try`/`catch`/`finally`/`throw`、`~Name()` 析构、`copy`/`move` 显式所有权、
  `del a, b` 多对象释放、C++ 逆序 RAII、临时右值自动析构、泛型容器深拷贝、用户自定义
  copy/move 钩子、`@no_raii`，并带有基础重复删除与局部指针逃逸检查。
- **C 互操作**：`embed C { ... }`、`embed C header { ... }`、`bind C fun ...`、`bind C struct ...`。
- **容器与算法**：`std.vector`（STL/Rust 风格的连续容器）、`std.algorithm`（map/filter/fold/
  sort/find/any/all 等），以及 ` Option` / `Result` 的 Rust/Kotlin 风格组合子。

当前边界见 [`docs/LANGUAGE.md`](docs/LANGUAGE.md)；可运行示例在 [`examples/`](examples/)。

### 仓库结构

```text
.
├── README.md              本文件（中英双语）
├── CHANGELOG.md           变更记录
├── LICENSE / assets/      MIT 许可证与图标
├── VERSION                脚本读取的版本（与 src/version.txt 一致）
├── docs/                  语言、自举、包管理与构建文档
├── examples/              hello、collections、broken 与 01_values…08_stdlib
├── packages/              统一标准库 std（json / toml / zip / aes / net 等已并入）
├── src/
│   ├── version.txt        自举工具与编译器库的统一版本源
│   ├── libs/              syntax / sem / codegen / cfront / sfmt / sver
│   ├── sinter/            自举包管理器与构建前端
│   ├── sinterd/           JSON-line 守护进程
│   └── sinter-lsp/        stdio 语言服务器
├── tests/                 check.sh、check_sinter.sh、cross.sh、cases/、windows/
└── tool/                  辅助脚本与 CMake toolchain
```

### 快速开始

已验证的二进制位于 `/home/eternalfuture/bin/sinter/`；从仓库根目录运行：

```sh
BIN=/home/eternalfuture/bin/sinter
REPO=$(pwd)

cd "$REPO/examples/hello"
CC=clang "$BIN/sinter" build --run -j8
```

`sinter` 的工作目录用 `getcwd()` 而不是 `$PWD`，home 目录在 `HOME`
缺失时回退到 passwd 数据库，编译器已内置于同一可执行文件。因此从 CLion /
桌面启动、PATH 里没有工具目录时也能直接 `build --run`。依赖 `std = "*"` 默认从
`~/.sinter/packages/std/<版本>` 解析；`sinter.toml` 必须包含
`[dependencies]` 段，否则 `import std` 会报 `import not found: std`。

从源码重建四个工具：

```sh
BIN=/home/eternalfuture/bin/sinter
for p in sinter sinterd sinter-lsp; do
  (cd "src/$p" && CC=clang "$BIN/sinter" build -j8)
  cp "src/$p/build/cmake/$p" "$BIN/$p"
done
```

验证：

```sh
BIN=/home/eternalfuture/bin/sinter

CC=clang sh tests/check.sh "$BIN/sinter"
CC=clang sh tests/check_sinter.sh "$BIN/sinter"
CC=clang sh tests/check_sinter_lsp.sh "$BIN/sinter"
SINTER="$BIN/sinter" CC=clang sh tests/cross.sh
```

全平台发布包（13 个目标，输出到 `build/<platform>.<arch>.zip`）：

```sh
sh tool/build_release.sh
```

详见 [`docs/SELFHOST_PACKAGES.md`](docs/SELFHOST_PACKAGES.md) 的“全平台发布包”。

动态库是一等公民：`artifact = "shared"` 的包构建共享对象（`lib<name>.so` / `lib<name>.dylib` / `<name>.dll`）并在清单旁发布 `<name>.sinterlib` 声明模块。使用方只需 `import <name>`，编译器默认生成同名 C wrapper，首次调用时通过 `dlopen`/`dlsym`（Windows 为 `LoadLibraryA`/`GetProcAddress`）惰性解析符号，因此产物不添加 `-l<name>`、`BUILD_RPATH` 或 `DT_NEEDED` 绑定；加载失败抛 `E_DL_OPEN`，缺符号抛 `E_DL_SYMBOL`。首部指令支持 `// sinterlib lib=<名字>`、`// sinterlib dlopen=<路径或 soname>` / `path=` / `file=` 指定候选路径，以及 `// sinterlib link` 显式恢复链接期绑定（`target_link_directories` / `target_link_libraries` / `BUILD_RPATH`）。手写 `.sinterlib` 可用同一格式绑定原生库（如 `// sinterlib lib=m` 加载 `libm`）；模块级 `pub var` 全局变量也会导出并通过惰性 `dlsym` 访问器透明代理读写（支持整数/浮点/布尔、`str`/`bytes`、值结构体、类指针等，`@export` 可指定真实符号名）。`std.dl` 仍提供手动 `dlOpen`/`dlSym` 接口。

### 自举状态

| 组件 | 状态 |
| --- | --- |
| `src/libs/syntax` | 当前源码的词法器与递归下降解析器 |
| `src/libs/sem` | 多模块限定、声明与引用重写 |
| `src/libs/codegen` | C 后端：字符串 ABI、类/枚举/全局、单态化泛型、数组、RAII、异常、扩展函数、`embed C` |
| `src/libs/cfront` | C99 词法/解析、严格符号检查 (`csem`) 与 CMakeLists 读取 (`cmak`) |
| `src/libs/sfmt` / `sver` | Sinter 源码格式化 / 构建期版本 |
| `sinter` | 自举前端：`build` / `emit-c` / `emit-cmake` / `fmt` / `ccheck` / `cmake-info` / `cmake-import` / `tree` / `install` / `add` / `remove` / `info` / `clean` |
| `sinter-lsp` | Sinter/C/C++ 诊断、clangd 风格 C/C++（含 namespace/class/enum class/继承/访问控制）索引/成员与 include 补全/签名帮助/未使用符号代码动作/inlay hints、文档与工作区符号、hover、定义/声明、引用、扩展函数与重载签名帮助、函数/成员补全、跨项目分析 |
| `sinterd` | JSON-line Unix socket 守护进程，`--self-test` 21 项通过 |

### 文档

| 文档 | 内容 |
| --- | --- |
| [`docs/AI_SKILL.md`](docs/AI_SKILL.md) | 面向 AI 的 Sinter 速成 skill：心智模型、语法速查、所有权/RAII、std、构建与验证清单 |
| [`docs/LANGUAGE.md`](docs/LANGUAGE.md) | 语言特性、语法边界与可运行示例 |
| [`docs/EXTENSIONS.md`](docs/EXTENSIONS.md) | 条件编译、注解、`defer`、`match`、f-string 等语法扩展 |
| [`docs/SELFHOST.md`](docs/SELFHOST.md) | 自编译固定点、编译器分层与工具服务 |
| [`docs/SELFHOST_PACKAGES.md`](docs/SELFHOST_PACKAGES.md) | `sinter.toml`、相对依赖、可移植 CMake、交叉构建与排错 |
| [`docs/ANDROID.md`](docs/ANDROID.md) | Android/bionic 差异、NDK 构建、ABI/API、链接白名单与 J2 缺口 |
| [`docs/PLATFORM.md`](docs/PLATFORM.md) | Linux/macOS/Windows/Android 能力矩阵 |
| [`docs/STD.md`](docs/STD.md) | `packages/std` 每个子模块的三态清单与平台限制 |

### 与原初编译器的关系

本仓库是 Sinter 语言的主仓库。最初的 C++ 原型编译器仅作为一个历史分支保留：

<https://github.com/eternalfuture-e38299/sinterlang/tree/bootstrap-compiler>

当前开发、文档、包与测试都以本仓库为准。

### 许可证

MIT，见 [`LICENSE`](LICENSE)。Copyright © 2026 Sinter contributors.

---

## English

Sinter is a **modern, statically typed compiled language** and a complete self-hosted toolchain.
It lowers `.sinter` sources into readable C (`sinter_<module>.c/.h` plus a small
`sinter_runtime.c`) and lets gcc, clang, CMake or Zig perform the final build.

The goal is not to invent another runtime. Modern-language expressiveness lives in the source;
deployment and interoperability stay in C.

- **Modern features**: modules, static types, classes and data classes, structs, enums,
  interfaces, monomorphized generics, extension functions, lambdas, default/named/variadic
  parameters, ranges, branch statements, exceptions, RAII and C interop.
- **C as a stable ABI**: output is ordinary C with no proprietary VM or GC. It fits existing CMake
  projects and cross-builds to Linux, macOS, Windows and more.
- **Self-hosted toolchain**: the compiler, package manager, formatter, daemon and LSP are all
  written in Sinter and built by Sinter.

### Problems it solves

1. **Expressiveness versus deployability**: high-level source abstractions become plain C.
   Generics are monomorphized; classes, exceptions and RAII are lowered to C structures and control flow.
2. **Portable builds**: generated `CMakeLists.txt` only uses `${CMAKE_CURRENT_LIST_DIR}`. No
   `SINTER_ROOT`, `CMAKE_ROOT` or machine-local absolute paths are emitted.
3. **Robust environments**: `sinter build` detects a working CMake, skips broken installations
   reporting `CMAKE_ROOT` errors and passes `-j8`, `-j 8` or `--jobs 8` to `cmake --build --parallel`.
4. **No global package prerequisite**: `packages/` contains the standard library and standalone
   packages; every `sinter.toml` uses relative `path:` dependencies. A fresh clone builds the tools
   and tests without preinstalled `SINTER_HOME` packages.
5. **Verifiability**: generated C is readable; regressions check runtime output, generated structure
   and the self-compilation fixpoint.

### Use cases and advantages

| Use case | Command |
| --- | --- |
| Standalone program | `sinter build --run -j8` (outputs under `build/cmake/`) |
| Existing C/C++ project | `sinter emit-cmake` and vendor the generated C/CMake |
| Cross build | `SINTER_TARGET=x86_64-windows-gnu sinter build -j8` via `zig cc -target` |
| Libraries and reuse | `packages/` for std and standalone packages; `src/libs/` for compiler libraries |
| Editor support | `sinter-lsp` for Sinter/C diagnostics, symbols, hover, navigation, extension/overload resolution and function/member snippet completion; official VS Code, Kate and CLion plugins are LSP-only frontends; `sinter fmt` for formatting |
| Strict C checks / CMake integration | `sinter ccheck`, `sinter cmake-info`, `sinter cmake-import`, `build --strict` |

In short: **modern at the source layer, plain at the artifact layer**. Type checking, generic
expansion, visibility and resource lifetimes are resolved at compile time; the runtime keeps only
strings, arrays, allocation and a small ABI shim.

Output is split per module: one `sinter_<module>.c/.h` per module, where a module header includes
only referenced cross-module imports (the standard prelude is kept) plus the program-wide
`sinter_fwd.h`; non-`pub` functions and globals become C `static`. Front-end reachability pruning
omits unreachable private functions, unused types and unused `__to_str`/`__equals`/`_del` helpers,
with hash indexes for generic instantiation and extension lookup; remaining optimization is
delegated to the C toolchain (`-ffunction-sections`/`-fdata-sections` from `-O1` plus link-time
`--gc-sections`).

Generated C stays readable: modules emit only the runtime helpers they actually use with section
banners, control flow lowers to ordinary `{ }` and `else if` chains, redundant boundary
parentheses and unreachable trailing returns are removed, and string interpolation/empty-string
paths allocate less. Value types/payload enums and generic classes support field-wise deep copy
and cleanup; local `str` values clone/free by ownership, and temporary strings from printing and
container `toString()` are released. The compiler pipeline computes program-wide analysis once
and shares facts across modules, using hash indexes and a lazy flat AST child cache to avoid
repeated scans; warm `build` reuses system CMake and completes in ~25 ms.
Round 74 adds per-type text/equality helper tracking and missing cross-module prototypes,
element-wise fixed-array deep copy/cleanup, `static inline` runtime helpers, manual decimal
integer printing and bounds-safe format buffers.
Round 75 unifies overwrite assignment with C++-style RAII: string members release old storage via
`sinter_string_assign`, value types and owning class fields construct the new value through
assignment hooks/copy construction and destroy the old one, non-owning reference fields keep raw
pointer semantics, and raw pointer indexes remain container-managed with zero-initialized slots
to avoid alias UAFs.
Round 76 prunes text/typeName/equals/hash/compare helpers per exact type usage, completes generic
instance discovery, array constructor/default/enum payload initialization, enum destructors and
copy/move/assign hooks, and value/container ownership boundaries; exception paths register local
destructors on a runtime cleanup stack for same-function and cross-function unwinding with finally
on every return/rethrow path, and explicit `std.*` includes are pruned to actually referenced
modules.

### Language highlights

Sinter is a modern language with a broad feature set. The current C backend supports:

- **Modules**: `module` declarations and `import`; `std` is the prelude, other modules are explicit.
- **Types and variables**: `val` / `var`; `i8..u64`, `f32/f64`, `bool`, `char`, `str`, `ptr`, `cstr`;
  fixed arrays `i64[3]`, pointers `*T`, references `&T`, nullable `T?`, `null` and `as` casts.
- **Expressions**: arithmetic, comparison, logical and bitwise operators, compound assignment,
  ternary `?:`, string interpolation `"${expr}"`, decimal and `0x`/`0b`/`0o` literals, inclusive `..`.
- **Control flow**: `if`/`else`, `while`, `for (x in a..b)`, `break`, `continue`, `when` statements.
- **Functional style**: expression-bodied functions, `=>`, `ret`/`return`, default/named/variadic
  parameters, overload link names, extension functions, lambdas and function-typed parameters.
- **Object-oriented and abstract types**: `class`, `struct`, `data class`, `enum`, `interface`,
  `annotation class`, constructors/destructors, method/operator/constructor overloading,
  `self`/`this`, inheritance and vtables, `pub`/`priv`.
- **Generics**: generic functions and classes are monomorphized before semantic analysis, with no
  boxing or runtime type-erasure cost.
- **Errors and resources**: `try`/`catch`/`finally`/`throw`, `~Name()` destructors, explicit
  `copy`/`move` ownership, `del a, b` multi-object release, reverse-order C++ RAII, temporary
  rvalue destruction, deep-copied generic containers, user copy/move hooks, `@no_raii`, plus
  basic double-delete and local-pointer-escape checks.
- **C interop**: `embed C { ... }`, `embed C header { ... }`, `bind C fun ...`, `bind C struct ...`.
- **Containers and algorithms**: `std.vector` (STL/Rust-style contiguous container),
  `std.algorithm` (map/filter/fold/sort/find/any/all), plus Rust/Kotlin-style
  combinators on `Option` / `Result`.

See [`docs/LANGUAGE.md`](docs/LANGUAGE.md) for current boundaries and runnable examples in
[`examples/`](examples/).

### Repository layout

```text
.
├── README.md              this file (Chinese then English)
├── CHANGELOG.md           change history
├── LICENSE / assets/      MIT license and icons
├── VERSION                version used by scripts (matches src/version.txt)
├── docs/                  language, self-host, package and build docs
├── examples/              hello, collections, broken and 01_values…08_stdlib
├── packages/              unified std library (json / toml / zip / aes / net merged in)
├── src/
│   ├── version.txt        shared version source for tools and libraries
│   ├── libs/              syntax / sem / codegen / cfront / sfmt / sver
│   ├── sinter/            self-hosted package manager and build frontend
│   ├── sinterd/           JSON-line daemon
│   └── sinter-lsp/        stdio language server
├── tests/                 check.sh, check_sinter.sh, cross.sh, cases/, windows/
└── tool/                  helper scripts and CMake toolchains
```

### Quick start

Validated binaries live in `/home/eternalfuture/bin/sinter/`. From the repository root:

```sh
BIN=/home/eternalfuture/bin/sinter
REPO=$(pwd)

cd "$REPO/examples/hello"
CC=clang "$BIN/sinter" build --run -j8
```

Rebuild all four tools from source:

```sh
BIN=/home/eternalfuture/bin/sinter
for p in sinter sinterd sinter-lsp; do
  (cd "src/$p" && CC=clang "$BIN/sinter" build -j8)
  cp "src/$p/build/cmake/$p" "$BIN/$p"
done
```

Validate:

```sh
BIN=/home/eternalfuture/bin/sinter

CC=clang sh tests/check.sh "$BIN/sinter"
CC=clang sh tests/check_sinter.sh "$BIN/sinter"
CC=clang sh tests/check_sinter_lsp.sh "$BIN/sinter"
SINTER="$BIN/sinter" CC=clang sh tests/cross.sh
```

Release bundles for all 13 targets are written to `build/<platform>.<arch>.zip`:

```sh
sh tool/build_release.sh
```

See the “Release bundles for all platforms” section in
[`docs/SELFHOST_PACKAGES.md`](docs/SELFHOST_PACKAGES.md).

### Self-host status

| Component | State |
| --- | --- |
| `src/libs/syntax` | lexer and recursive-descent parser for the current sources |
| `src/libs/sem` | module qualification and declaration/reference rewriting |
| `src/libs/codegen` | C backend: string ABI, classes/enums/globals, monomorphized generics, arrays, RAII, exceptions, extensions, `embed C` |
| `src/libs/cfront` | C99 lexer/parser, strict symbol checks (`csem`) and CMakeLists reader (`cmak`) |
| `src/libs/sfmt` / `sver` | Sinter source formatter / build-time version |
| `sinter` | self-hosted frontend: `build` / `emit-c` / `emit-cmake` / `fmt` / `ccheck` / `cmake-info` / `cmake-import` / `tree` / `install` / `add` / `remove` / `info` / `clean` |
| `sinter-lsp` | Sinter/C/C++ diagnostics, clangd-style C/C++ (namespace/class/enum class/inheritance/access) index, member and include completion, signature help, unused-symbol code actions and inlay hints, document/workspace symbols, hover, definition/declaration, references, extension/overload signature help, function/member completion and cross-project analysis |
| `sinterd` | JSON-line Unix-socket daemon; `--self-test` passes 21 checks |

### Documentation

| Document | Contents |
| --- | --- |
| [`docs/AI_SKILL.md`](docs/AI_SKILL.md) | AI-oriented Sinter quick-start skill: mental model, syntax cheat sheet, ownership/RAII, std, CLI and validation checklist |
| [`docs/LANGUAGE.md`](docs/LANGUAGE.md) | language features, syntax boundaries and examples |
| [`docs/EXTENSIONS.md`](docs/EXTENSIONS.md) | conditional compilation, annotations, `defer`, `match`, f-strings |
| [`docs/SELFHOST.md`](docs/SELFHOST.md) | self-compilation fixpoint, compiler layers and tool services |
| [`docs/SELFHOST_PACKAGES.md`](docs/SELFHOST_PACKAGES.md) | `sinter.toml`, relative deps, portable CMake, cross builds, troubleshooting |
| [`docs/ANDROID.md`](docs/ANDROID.md) | Android/bionic differences, NDK builds, ABIs/API, link whitelist, J2 gaps |
| [`docs/PLATFORM.md`](docs/PLATFORM.md) | Linux/macOS/Windows/Android capability matrix |
| [`docs/STD.md`](docs/STD.md) | per-submodule status and platform constraints for `packages/std` |

### Relationship to the original compiler

This repository is the main repository for Sinter. The original C++ prototype is kept only as a
historical branch:

<https://github.com/eternalfuture-e38299/sinterlang/tree/bootstrap-compiler>

Current development, documentation, packages and tests all live here.

### License

MIT, see [`LICENSE`](LICENSE). Copyright © 2026 Sinter contributors.

## Official website (GitHub Pages)

`site/` is a static, build-free website (Material 3 Expressive design) with a 19-language UI
(English, 简体中文, 繁體中文, 日本語, 한국어, Deutsch, Français, Español, Português, Русский, Italiano,
العربية with RTL layout, हिन्दी, Türkçe, Tiếng Việt, ไทย, Bahasa Indonesia, Nederlands, Polski),
automatic browser-language detection with manual switching, Material 3 dynamic color themes, the
real WebAssembly Sinter playground with Sinter syntax highlighting and completion (keywords, types,
locals/params, declarations, std library and extension members, `import` module paths, annotations;
keyboard navigation and Ctrl+Space), highlighted Learn code blocks, fully localized Learn home and
language guide pages in all 19 languages (with Arabic RTL and LTR code blocks), installation/language/docs
sections, and GitHub Actions deployment via `.github/workflows/pages.yml`.

## Install

```sh
# Requires a bootstrap `sinter` (PATH, SINTER, or an existing build).
PREFIX="$HOME/.sinter" sh install.sh

export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.9.0"
```

`install.sh` builds `sinter`, `sinterd`, `sinter-lsp` with `-Oz`/`--opt=z`, strips hosted binaries, and installs every package under `packages/` (`std`, `std-lite`) versioned under `$SINTER_HOME/packages/<name>/<version>`. Only `sinter.toml`, package source, and `LICENSE` are copied; generated artifacts are not. The installed package copy is minified (non-semantic comments and blank lines removed) while this checkout is left untouched; `// @lite`, `// sinterlib`, SPDX and copyright lines are preserved because they carry semantics or licensing information.

Package resolution lives in `src/libs/pkg` and is shared by the compiler, CLI and LSP. `sinter compile --manifest <sinter.toml>` resolves the entry and all dependency include roots itself; `sinter resolve <dir>` prints the same resolution as JSON for editors. `sinter build` shares the same module graph, so analysis and builds cannot drift.

Dynamic libraries are first class. A package with `artifact = "shared"` builds a native shared object (`lib<name>.so` / `lib<name>.dylib` / `<name>.dll`) and publishes `<name>.sinterlib` beside its manifest — a **declaration-only** Sinter module listing exported classes, structs, enums and functions (`bind C fun <name>[<c symbol>](...)`). Consumers just `import <name>`. By default the compiler emits same-named C wrappers that resolve symbols lazily with `dlopen`/`dlsym` (`LoadLibraryA`/`GetProcAddress` on Windows), so the executable has no `-l<name>` link flag, `BUILD_RPATH` or `DT_NEEDED` dependency; load failures throw `E_DL_OPEN` and missing symbols throw `E_DL_SYMBOL`. Leading directives `// sinterlib lib=<name>`, `// sinterlib dlopen=<path-or-soname>` / `path=` / `file=` and `// sinterlib link` tune the library name, explicit runtime candidates, or restore link-time binding with `target_link_directories` / `target_link_libraries` / `BUILD_RPATH`.

The same file format binds native (non-Sinter) libraries. A hand-written `m.sinterlib` containing `// sinterlib lib=m` and `bind C fun sqrt(x: f64): f64` loads `libm` at run time by default; add `// sinterlib link` to link `-lm` instead. A Sinter shared library exports its full public API — classes, structs, enums, constructors, fields, methods and module-level `pub var` globals — so consumers regenerate a layout-identical C interface and call the library symbols through the generated wrappers; dlopen-mode globals are transparently proxied by lazy `dlsym` accessors (integers/floats/bools, `str`/`bytes`, value structs and class pointers, with `@export` symbol aliases). At run time `std.dl` (`dlOpen` / `dlSym` / `dlClose` / `dlError`, plus `LoadLibraryA` on Windows) remains available for manual loading and casts; `std.md5` provides RFC 1321 digests over `ByteArray` and text.

## Android / Termux

`tool/build_release.sh` also emits Android packages (`android.arm64`, `android.arm`,
`android.x64`, `android.x86`) built with the NDK at
`${ANDROID_NDK_HOME:-$HOME/Android/Sdk/ndk/28.2.13676358}`. These are ordinary
PIE executables that link only bionic, so they run in Termux. On a phone:

```sh
unzip android.arm64.zip -d sinter-android
cd sinter-android
sh install.sh --prefix "$PREFIX"          # $PREFIX is Termux's /data/data/com.termux/files/usr
export PATH="$PREFIX/bin:$PATH"
sinter --version
```

`android.arm64` is the right package for current 64-bit phones; `android.arm`
covers 32-bit devices.

## 官方网站（GitHub Pages）

`site/` 是无需构建步骤的静态网站（M3E / Material 3 风格），包含：

- 19 种语言：en / zh-CN / zh-TW / ja / ko / de / fr / es / pt / ru / it / ar / hi / tr / vi / th / id / nl / pl；自动跟随浏览器语言（含 zh-TW/Hant 识别与 RTL 阿拉伯语布局）并可手动切换；
- 使用 Google 官方库：`@material/web`（Material 3 组件）与 `@material/material-color-utilities`
  （动态色调），默认种子色为 Material 蓝，主题自动跟随系统浅色/深色；
- 在线 Playground：**真实的 Sinter 编译器**（同一套 `compiler` 库：词法、语法、语义与 C 代码生成）
  通过 `src/wasm` 包装后用 `zig cc -target wasm32-wasi` 编译为 WebAssembly，在浏览器内的
  WASI 内存文件系统中挂载用户源码与 `packages/std` 源码，调用 `compiler.emitDir` 生成真正的 C，
  并原样显示编译器诊断；代码不会离开浏览器。Playground 编辑器提供 Sinter 语法高亮与补全（关键字/
  类型/声明与参数/标准库与用户扩展函数/成员访问/import 模块路径/注解，支持键盘与 Ctrl+Space），
  主页与 Learn 静态代码块也自动高亮；Learn 首页与完整语言指南支持全部 19 种语言切换（含阿拉伯语
  RTL 与代码块 LTR）；可用 `tool/build_wasm.sh` 重新生成 `site/wasm/sinter_wasm.wasm`；
- 安装、语言速览与文档入口。

发布使用 **GitHub Actions**：`.github/workflows/pages.yml` 在 `main` 的 `site/**` 变化时
上传 `site/` 并部署。仓库设置里把 `Settings → Pages → Source` 设为 **GitHub Actions**
（工作流里的 `configure-pages` 带 `enablement: true`，首次运行会自动开启）。

站点地址：<https://eternalfuture-e38299.github.io/sinterlang/>

### 自定义域名（可选）

`site/CNAME` 目前**刻意不存在**：自定义域名尚未注册时若写入 CNAME，GitHub Pages 会把
`github.io` 地址重定向到一个解析不到的域名，站点直接打不开。等域名可用后：

1. 注册 `sinterlang.dev`（`.dev` 由 Google Registry 运营，强制 HTTPS）。
2. 在该域名的 DNS 服务商处添加指向 GitHub Pages 的记录：

   | 类型 | 名称 | 值 |
   | --- | --- | --- |
   | A | `@` | `185.199.108.153` |
   | A | `@` | `185.199.109.153` |
   | A | `@` | `185.199.110.153` |
   | A | `@` | `185.199.111.153` |
   | AAAA | `@` | `2606:50c0:8000::153` |
   | AAAA | `@` | `2606:50c0:8001::153` |
   | AAAA | `@` | `2606:50c0:8002::153` |
   | AAAA | `@` | `2606:50c0:8003::153` |
   | CNAME | `www` | `eternalfuture-e38299.github.io` |

   （列表可用 `curl -s https://api.github.com/meta | jq .pages` 核对。）
3. 在 `site/CNAME` 写入一行 `sinterlang.dev`，把 `site/index.html` 里三处
   `eternalfuture-e38299.github.io/sinterlang/` 换成 `https://sinterlang.dev/`，然后推送。
4. `Settings → Pages → Custom domain` 填 `sinterlang.dev`，等 DNS 检查通过后勾选
   **Enforce HTTPS**。

DNS 检查失败通常意味着域名没有解析记录：`dig +short sinterlang.dev` 返回空或
`NXDOMAIN` 就说明域名未注册或未配置 A/AAAA 记录，需要先在上面的注册商处完成解析。

本地预览：

```sh
cd site && python3 -m http.server 8899
# 打开 http://localhost:8899
```

发布包（`tool/build_release.sh` 生成的 `build/<平台>.<架构>.zip`）现在内含 `install.sh`
与 `packages/std`、`packages/std-lite`，下载后离线即可 `sh install.sh --prefix ~/.local`
安装工具链、std 与 std-lite。
