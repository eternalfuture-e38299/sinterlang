# 变更记录

> 中文在前，英文在后。格式参考 [Keep a Changelog](https://keepachangelog.com/)，
> 版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## 中文

### [1.3.0] - 2026-12-05

#### Added

- **媒体能力**：新增 `std.audio`（miniaudio 0.11.26）与 `std.image`（stb 五件套），
  源码内 vendored，header-only 实现编入静态目标，不依赖 `.a` 或 `.so`。
  音频覆盖 WAV/MP3/FLAC 解码、WAV 编码、DSP、录音与可选 `ma_engine`；
  图像覆盖 PNG/JPG/BMP/TGA/GIF/PSD/HDR 解码、编码、缩放、字体栅格化与图集打包。
- **结构化媒体视图**：`std.core.media` 新增 `Image` / `Pcm` 及借用视图，
  以 `bytes` + 尺寸元数据跨 `.sinterlib` 稳定 ABI。
- **内置归档编解码**：`std.archive.lz4` / `std.archive.zstd` 改为 vendored C
  源码集成（LZ4 1.10.0 + LZ4HC、Zstandard 1.5.7 单文件实现），不再依赖系统
  `.a` 或运行时 `.so`，并新增 `lz4CompressHC`。
- **完整语言课程**：`site/learn/` 改为 20 章可独立学习的 Sinter 课程，
  覆盖类型、控制流、类、泛型、错误、注解、CTFE、C 互操作、共享库 ABI、
  async、标准库、features 与工具链。

#### Changed

- **测试提速**：`check_sinter.sh` 增加 stage 产物缓存、生成 C 并行编译、
  stage2 复用、并行工具链构建与全量生成 C/H 对比；冷启动相对 1.2.0
  降低 36.5%，WARM 降低 76.2%。
- **版本号**：1.2.0 → 1.3.0；标准库 `std` 1.7.0 → 1.8.0；站点与 WASM 同步更新。

#### Fixed

- 安装脚本安装全部 packages，并保留 `// @lite`、SPDX 与版权注释。

#### Known limits

- miniaudio 的 Ogg Vorbis 后端需要 `stb_vorbis.c`，不在锁定的 stb 五件套内，
  因此返回 `error[E_AUDIO]`。
- Android 本轮未改动，构建与真机验证结果保持 1.2.0 基线。

### [1.2.0] - 2026-12-04

#### Added

- **LSP 完整化**：诊断、跳转定义、hover、补全、引用、重命名、语义 tokens、
  代码动作、格式化、折叠、文档高亮、签名帮助、工作区符号全部可验收；
  `tests/check_sinter_lsp.sh` 覆盖 13 项能力。
- **网站更新**：Playground 新增 16 个示例（覆盖要求的 12 类），新增 `learn/` 学习路径，
  WASM 使用 1.2.0 编译器重建。
- **发布产物**：13 个平台/架构的完整工具链 zip 与 `build/SHA256SUMS`；每个包含
  `sinter`、`sinterd`、`sinter-lsp`、`install.sh` 和离线 `packages/std`。

#### Changed

- **文档清理**：删除过时/重复文档，新增 `docs/EDITORS.md` 与
  `docs/RELEASE_1.2.0.md`。
- **版本号**：1.1.1 → 1.2.0；标准库 `std` 1.6.0 → 1.7.0。

#### Fixed

- 修复 LSP add-import code action 读取请求诊断时使用错误 JSON 节点的问题。
- 修复语义 tokens 未把内置类型映射为 `type` 的问题。

### [1.1.1] - 2026-12-04

#### Added

- **语法扩展 v2（已落地子集）**：`if::not`、`if::compilation`、`if::not::compilation`、
  `when::compilation`、可展开的 `while::compilation` + `emit`。
- **编译期阶段**：在 `sem` 之后、`codegen` 之前新增 `transformProgram`，负责编译期剪枝、
  `@static_assert` / `@compile_error`、`@reverse` 与弃用诊断。
- **注解**：`@deprecated`（含 `@allow_deprecated` 与 `W_DEPRECATED`）、`@reverse`、
  `@inline` / `@noinline`、`@must_use`、`@export` / `@link_name`、`@packed`、
  `@align`、`@threadlocal`、`@atomic`、`@section`、`@used` / `@weak`、
  `@constructor` / `@destructor`、`@derive`、`@ct_only`。
- **语句/表达式糖**：`defer` / `errdefer`、标签 `break` / `continue`、`match`
  （含范围、`_`、守卫与类解构）、`f"..."` / `fmt"..."`、`??` / `??=`、`..=`。
- 文档 [`docs/EXTENSIONS.md`](docs/EXTENSIONS.md)，以及 `features` / `deprecated` /
  `compile_error_bad` / `static_assert_bad` / `reverse_bad` 回归用例；
  `tests/check.sh` 新增可选 `expect_warn.txt` 告警断言。
- **P0 落地**：`@pre` / `@post` / `@invariant` 生成契约检查；
  `@tailcall` / `@stack` / `@arena` 明确报 `E_NOT_IMPLEMENTED`；
  `@unroll` / `@simd` 生成 pragma；`@derive` 五项全部生效，不支持字段报
  `E_DERIVE_UNSUPPORTED`；f-string 宽度/精度/进制生效；
  `@comptime fun` 报 `W_COMPTIME_RUNTIME`；try 内不安全 `defer` 报
  `W_DEFER_EXC`；LSP hover/completion 增加 deprecated 标记。
- **v3 落地子集**：`if` / `when` / `try` 表达式、尾 lambda + 隐式 `it`、
  `let` 解构、`with` 块、`downTo` / `step` 范围、`apply` / `also` / `run` /
  `let` / `takeIf` / `takeUnless`、`typealias`、`::fn` / `Type::member` 函数引用、
  `@cfg`、`use ... as` / `.{...}` / `.*` 与属性访问器。语义补全包括私有方法跳过
  `@invariant`、`@post` 覆盖所有返回形式、`@derive(Hash|Ord)`、
  `@rt_only` CTFE 报 `E_CT_IMPURE`、`@unroll` 常量校验、MSVC `@simd` 守卫、
  f-string `E_FMT` 分界、命名参数重复/未知诊断、函数内 `embed C` 局部变量映射。
  `inline fun`、`break value`、委托属性、扩展属性、联合类型与指针糖仍待后续。
- **P1 补洞**：`@unroll(N)` 支持 `@const` 全局常量与 `@comptime` 调用
  （运行时变量仍报 `E_CT_COND`）；`inline fun`、`break value`、委托属性、
  扩展属性、联合类型与指针糖现在会解析后报 `E_NOT_IMPLEMENTED` 并附特性名；
  契约文档注明 Debug/Release 都生成检查且 `@check(always)` 按 `W_IGNORED` 处理。
- **v3 验证结果**：`tests/check.sh` **94/94 PASS**；`tests/check_sinter.sh` **19/19 PASS**
  （stage2/stage3 生成 C 逐字节一致）；`tests/check_sinter_lsp.sh` PASS；
  `langfix` / `modern` / `sugar` 新旧编译器生成 C 一致（仅 `compile-cache.txt` 元数据不同）。
- **本轮明确跳过**：`inline fun`（调用点内联与 defer 展开需重写控制流）、
  `break value`（标签块 goto 降级）、委托属性、扩展属性、联合类型 + smart cast
  （需改类型系统）、`@unroll` 非字面量常量、指针糖。以上语法解析后报
  `E_NOT_IMPLEMENTED`，诊断码见 `EXTENSIONS.md` 第 5 节，不会静默忽略；
  后续完成后需重新跑完整回归与自举固定点。

### [1.1.0] - 2026-11-29

#### Added

- **`.sinterlib` 声明模块与真正的动态库**：`artifact = "shared"` 的包在
  `sinter build` 后会在 `sinter.toml` 旁生成 `<包名>.sinterlib`——一个**只有声明**的
  Sinter 源文件（`module <包名>` + 每个公开函数一行
  `bind C fun <名字>[<C 符号>](a0: <类型>, ...): <返回>`）。使用者只要
  `import <包名>` 就能调用库里导出的函数，`sinter build` 通过编译器写出的
  `<gen>/sinterlibs.txt` 自动追加 `target_link_directories` /
  `target_link_libraries` / `BUILD_RPATH`，无需在 `sinter.toml` 里手写链接参数。
  同一个机制也支持**原生动态库**：手写一份 `m.sinterlib`（例如
  `// sinterlib lib=m` + `bind C fun sqrt(x: f64): f64`）放进 `src/`，
  `import m` 就会链接 `-lm`；文件名决定库名（`mylib.sinterlib` → `-lmylib`），
  首行指令 `// sinterlib lib=<名字>` 可以覆盖。库名与平台无关：Windows 是
  `<名字>.dll`，macOS 是 `lib<名字>.dylib`，其余是 `lib<名字>.so`。
  `.sinterlib` 支持**全部 Sinter 功能**：公开的 `class` / `struct` / `data class` / `enum`
  连同构造签名、字段布局与方法声明都会导出，使用者由声明再生出布局一致的 C 结构体，
  通过库导出的符号调用方法；自由函数仍以
  `bind C fun <名字>[<C 符号>](...)` 绑定。仅字面量默认值会保留，其余默认参数需要显式传参。
- **可移植导出**：生成的 CMake 不再写入本机绝对路径
  `target_include_directories(<包名> PUBLIC /home/.../src/<包名>)`。手写 `.c` / `.h`
  连同生成物一起复制进 `gen/`，CMake 只引用 `${CMAKE_CURRENT_LIST_DIR}` 下的相对路径；
  导出工程拷到任何机器都能直接 configure / build。
- **`sinter-lsp` / Kate 插件 1.1.0**：LSP 版本升级并补齐 `embed C header`、小写 `embed c`
  与 `bind C impl` 代码片段；Kate 语法文件认 `.sinterlib`，插件版本同步为 1.1.0，
  移除过时的 `sinterc` 说明。三处 snippet 表（自托管 LSP / C++ LSP / CLion Live Template）
  保持一致，27 条校验通过。
- **官方网站标准 M3E**：改用 Google 官方 `@material/web` 组件与
  `@material/material-color-utilities` 动态取色（默认蓝、跟随系统深浅色）；
  Playground 运行的是**真实的 Sinter 编译器**（见下条）。
- **官方网站与安装**：新增 `site/` 静态网站（M3E 风格、7 种语言、自定义主题色、
  真实编译器 Playground），由 `.github/workflows/pages.yml` 部署到 GitHub Pages；
  `install.sh` 自动安装工具链与 std / 内置包，发布包内含安装脚本与 std 源码。
- **浏览器内运行真实编译器**：新增 `src/wasm` 包装包，链接与原生 `sinter` 完全相同的
  `compiler` 库（词法 / 语法 / 语义 / C 代码生成），只替换命令行外壳；用
  `zig cc -target wasm32-wasi` 编成 `site/wasm/sinter_wasm.wasm`。浏览器通过
  `@bjorn3/browser_wasi_shim` 提供 WASI 与内存文件系统，挂载用户源码与 `packages/std`，
  调用 `compiler.emitDir` 生成真正的 C 并原样显示诊断，代码不离开浏览器。
  `tool/build_wasm.sh` 可一键重新生成；运行时为 WASI 增加了 `__wasi__` 守卫（无 `execinfo`）。
- **发布产物用 `llvm-strip` 瘦身**：`tool/build_wasm.sh` 编译出 WASM 后用
  `llvm-strip --strip-all` 去掉约 2 MB 的 DWARF 调试段（3.16 MB → 0.98 MB，功能不变）；
  `tool/build_release.sh` 对每个平台打包的 `sinter` / `sinterd` / `sinter-lsp` 同样剥离符号；
  `install.sh` 优先使用 `llvm-strip`，缺失时回退到 `strip`。
- **官网改用 GitHub Actions 部署**：恢复 `.github/workflows/pages.yml`（`upload-pages-artifact`
  + `deploy-pages`，`configure-pages` 带 `enablement: true` 首次自动开启 Pages）。
  自定义域名 `sinterlang.dev` 尚未注册，因此暂不提供 `site/CNAME`——否则 `github.io`
  地址会被重定向到无法解析的域名。README 给出注册后要添加的 A/AAAA/CNAME 记录。
- **Windows 目标修复**：`src/sinter/src/main.sinter` 内联 C 中的 `pwd.h` / `getpwuid`
  改为仅在非 Windows 编译，Windows 下改用 `USERPROFILE` 与 `_getcwd`，13 个平台
  的发布包因此可以全部构建。
- **发布文档**：新增 `docs/RELEASE_1.1.0.md`（中英双语发布说明与平台清单）。
- **`.sinterlib` 生成约束**：只有 `artifact = "shared"` 且确实有可导出入口（公开函数 / 类型，
  或用 Sinter 实现的有函数体 `bind C fun`）时才生成 `.sinterlib`。其它 artifact 不生成；
  纯绑定的无函数体 `bind C fun` 不再被当作导出项写进去。过期的 `exports.sinterlib` 会被清理。
- **在 Sinter 中实现 C 函数**：`bind C fun name(...)` 无函数体时仍是绑定到外部 C 符号；
  加上 `{ ... }` 或 `=> expr` 函数体后则**用 Sinter 代码实现该 C 函数**，生成与名字完全一致的
  外部符号（例如 `sinter_c_add`），纯 C 项目可直接声明并调用。解析器以 `F_BODY` 区分两种语义。
- **`artifact = "header"`**：面向纯 C 工程的单头文件库。构建生成 `<包名>.h`（只有 C 声明）、
  `<包名>.c` 载体（定义 `<MACRO>_IMPLEMENTATION` 后包含头文件）与 `<包名>_gen/`（生成的 C 与头文件）。
  C 项目只包含头文件即可拿到声明；编译 `<包名>.c` 或自行定义宏即可获得完整实现。
  `bind C fun` 实现体、手写 `.c` 文件与生成的模块实现都会一并进入实现段。
- **`std.dl` 动态加载**：`dlOpen` / `dlSym` / `dlClose` / `dlError` 封装
  `dlopen` / `dlsym` / `dlclose` / `dlerror`（Windows 为 `LoadLibraryA` /
  `GetProcAddress` / `FreeLibrary`）。`dlSym` 返回的函数指针可 `as (参数) -> 返回` 转型后直接调用。
- **`std.md5`**：RFC 1321 MD5，`Md5` 增量摘要类与 `md5` / `md5Hex` / `md5Text` /
  `md5TextBytes` 一次性接口，输入输出为 `ByteArray`，文本摘要返回小写十六进制字符串。
- **标准库统一**：`packages/` 只保留 `std`；`algo`、`json`、`net`、`toml`、`zip` 以
  `std.aes`、`std.json`、`std.net`、`std.toml`、`std.zip` 模块并入，工程只需一个
  `path:` 依赖。删去重复的 `net` 副本和 5 份包元数据，原有功能不变、依赖结构更小。
- **容器与算法**：新增 `std.vector`（STL/Rust 风格连续容器：`pushBack` / `popBack` /
  `reserve` / `shrinkToFit` / `resize` / `insert` / `erase` / `swap` / `raw`）和
  `std.algorithm`（`map` / `filter` / `fold` / `reduce` / `any` / `all` / `none` /
  `find` / `sort` / `binarySearch`，以及 Kotlin 风格 `letValue` / `alsoValue` /
  `takeIf` / `takeUnless`）；`Option` / `Result` 增加 Rust 风格组合子。

- **每模块头文件与共享前向头**：每个模块只生成自己的 `.c`/`.h`，模块头只包含它直接 import
  的模块头，外加程序级 `sinter_fwd.h`（所有生成类型的 `typedef struct`、`__to_str` 原型、
  `__type_name` 外部声明、`bind C struct` 带守卫的定义）。不再有共享的 `sinter_decls.h`，
  因此可以单独 vendor 一个模块；编译标准仍为 C99。`sinter build` 自动把项目中的手写 `.c`
  文件加入 CMake 目标，`ccheck` 继续提供 C 前端检查。
- **符号可见性**：非 `pub` 的模块函数与全局量生成为 C `static`，只在模块头导出外部链接的
  符号；`priv module` 只能被同一 package 内的模块导入。
- **`@borrow` 注解**：字段或参数可标 `@borrow`，表示它只是别名、不拥有该值；生成的析构函数
  不会释放这类字段，用于共享只读分析结果等场景。
- **编译优化级别**：编译器支持 `-O0..-O3` / `--opt`，`sinter build --opt` 同步控制代码生成。
  优化交给 C 工具链：`-O1` 起追加 `-ffunction-sections -fdata-sections`，链接期用
  `--gc-sections` / `-dead_strip` 丢弃不可达代码，Sinter 前端只发出干净的 `static` 代码，
  不再做激进的编译期死代码消除。
- **标准库扩展**：新增 `std.complex`（复数与运算符重载）、`std.geometry`（Vec2/Vec3）、`std.bitset`、`std.hash`、`std.csv`、`std.url`、`std.uuid`、`std.queue`，并扩展 `std.algorithm`（iota/repeat/take/drop/countIf/unique/rotate/prefixSums/zipSum/sortStr/binarySearchStr 等）。
- **安全析构**：所有引用类型实例带 `__destroyed` 守卫（字段排在结构体最后），析构函数幂等；
  `del` 现在真正释放对象并置空别名，重复释放不会二次 free。没有手写析构的类会在释放前
  逐个清理其拥有的字段（容器、泛型、有析构的类），修复了旧版析构只 `free(self)`、
  导致字段泄漏的问题；`@borrow` 字段跳过清理。新增 `safedel` 回归用例。
- **流式两阶段自举**：`tool/rebuild.sh` 先用已知可用的编译器以 `-O0` 构建 stage1，再用
  stage1 以 `-O3` 构建最终编译器，安装目录里的 `sinter` 是优化后的版本。
- **模板特化与反射**：支持 `specialize class Box<i64>` 显式特化；所有 class / struct /
  data class / enum / 泛型实例生成 `__type_name` 与 `__to_str`，`println` 可直接打印任意
  类型，并提供 `typeName` / `describe` 反射内置函数。
- **运算符重载补全**：新增位运算 `& | ^ << >>`、`=== !==`、一元 `+` 与下标 `get`/`set`
  重载；data class 的 `==` 路由到生成的 `__equals`。
- **泛型空白值**：泛型类型的 blank 值由 NULL 改为空的容器实例（calloc 零初始化）。
- **边界补齐**：完整闭包捕获（静态捕获上下文 + 函数指针返回类型）、`i128` / `u128`
  字面量与打印、`bind C struct`、运算符重载（`operator fun`）、`?.` / `!!` 空安全、
  `del` 后的使用与重复删除诊断、`struct` 值语义与 `class` 引用语义分离、
  枚举继承与成员字段/函数。
- **编译器融入 `sinter`**：新增共享 `src/libs/compiler` 库；`sinter build` / `emit-c`
  在进程内调用编译器，包解析与编译共用同一模块图；新增 `sinter compile` / `check` /
  `resolve` 子命令，**移除独立的 `sinterc` 可执行文件**。
- **解析器修复**：`parseEnum` 曾把枚举节点双重加入父节点，导致多枚举工程的自举编译器
  无限循环；已消除重复 `addChild`。

- **仓库独立化**：本目录现在作为独立仓库使用。所有文档、命令与相对路径都以本目录为根。
- **完整文档重写**：`README.md` 与 `docs/` 下的语言、自举、包管理文档均以中文在前、英文在后重写；
  语言描述改为“具备多种特性的现代语言”，不再使用其他语言作类比。
- **编辑器检查可选化**：CLion 插件源码属于独立维护的插件工程；缺失时相关检查明确跳过，
  不影响编译器回归。
- **全平台发布包**：新增 `tool/build_release.sh` 与 `tool/android-ndk-cc.sh`，一次构建
  Linux（x64/x86/arm64/arm）、Windows（x64/x86/arm64）、macOS（x64/arm64）和
  Android（arm64/arm/x64/x86）共 13 个目标的四个工具，并打包为
  `build/<platform>.<arch>.zip`。Android 使用 NDK 28.2.13676358。
- **`std.platform` 平台判断**：新增 `target()` / `os()` / `arch()` / `isWindows()` /
  `isLinux()` / `isMacOS()` / `isAndroid()` / `isX86_64()` / `isAArch64()` / `name()`。
  本机构建用 C 预处理宏判断，交叉构建读 `SINTER_TARGET`，无需手写 `#ifdef`。
- **编译器与包管理耦合**：新增共享 `pkg` 包解析模块，`sinter compile --manifest` 直接读取
  `sinter.toml` 解析入口与依赖，`sinter resolve` 输出 JSON 模块图；`sinter build`
  与 `sinter-lsp` 复用同一解析器，避免构建、编辑分析与包管理结果不一致。
- **安装脚本**：新增 `install.sh`，自动构建/安装 `sinter`、`sinterd`、
  `sinter-lsp` 与所有内置包，按 `-Oz` + strip 减小体积，安装副本去除注释/空行。
- **整数字面量修正**：`0xFF`、`0b1010`、`0o17`、`1_000i32` 与类型后缀现在统一降级为
  可移植 C 十进制字面量；旧 `0xFF` 生成无效 C 的问题消失。
- **表达式完整性**：补齐半开区间 `..<`、Elvis `?:`、管道 `|>`、`is` / `in`、
  前后缀 `++` / `--`、`?.` 成员访问、`if` / `when` 表达式、枚举 `when` 穷尽性检查、
  泛型 `must` 约束校验，以及无括号 `for i in 0..<n`。

#### Changed

- **包目录重命名**：`sinterpackages/` → `packages/`。所有 `sinter.toml` 的 `path:` 依赖、
  测试脚本、文档与版权年份同步更新；版权年份统一为 **2026**。
- **原初编译器关系澄清**：最初的 C++ 原型仅作为本仓库的历史分支保留：
  <https://github.com/eternalfuture-e38299/sinterlang/tree/bootstrap-compiler>。
  当前开发、包与测试全部以本仓库为准。
- **扫描性能大幅提升**：修复 lexer `startsWith()` 每次标点都分配子串的问题；`List.equalsAt()`
  让 parser 零拷贝比较 token；`List.addRaw()` 让 AST 空串节点不再逐个 malloc；
  CLI `collectSinterFiles()` 从 O(n²) 目录遍历改为单次 `listDir` + 哈希去重；
  LSP 成员/模块符号改哈希链、token 定位改二分、编辑按 size+mtime 增量跳过。
  30 万行工程 `initialize` 从约 3.8s 降到约 2.5s，1000 文件从 3.9s 降到约 80ms，
  补全从 10.8ms 降到约 2.8ms。
- **CLion 插件：索引不再卡死，导航 / 检查真正可用**。索引器原来在一个读锁里递归整棵
  VFS 树、对每个节点调用 `getCanonicalPath()` 并在锁内读取所有文件内容，
  导致 EDT 在 `acquireWriteIntentPermit` 上冻结 112 秒（IDE 日志点名
  `dev.sinter.clion`）；改为「短读锁只收集路径 + 锁外用 `java.io` 读文本」，
  扫描从 1164 文件 / 139 秒降到 33 文件 / 419 毫秒。同时修掉两个静默失效的功能：
  parser 从未把标识符包成复合节点，平台因此从不调用 `createElement`，
  `SinterIdentifierElement` / `SinterDeclarationElement` 根本不存在——Rename、
  Find Usages、跳转、未解析调用检查全部形同虚设；inspection 又曾返回递归访问者，
  被平台以 `must not be recursive` 直接拒绝。现在标识符有真正的 PSI，
  检查改为平台约定的非递归访问者，并补了 13 个端到端回归测试。
  另修复格式化在只读上下文中启动写动作导致的 `Must not start write action from
  within read action` 死锁隐患。
- **C 编译器默认交给 CMake / CLion 工具链**：`sinter build` 不再强行传
  `-DCMAKE_C_COMPILER=cc`，默认不指定编译器，由 CMake 按平台和 CLion 工具链选择
  （系统默认 `cc`、`cl`、`gcc`、`clang` 等），并尊重已有的 CMake 缓存。需要固定时
  用 `SINTER_CC`（推荐）或 `CC` 显式覆盖，交叉编译仍走 `SINTER_ZIG`。
  插件里原来的 `sinterc` 路径字段改为可选的 C 编译器字段，留空即「交给 CMake」。
  `Tools → Sinter → Check Toolchain` 相应改为检查 `sinter` / `sinter-lsp` / `std` /
  `packages` / CMake 与编译器来源，不再提示安装 `sinterc`。
- **实参求值顺序**：生成的 C 曾把出参写法和它的读取放进同一次调用
  （`byteResult(f(..., &n), n)`）。C 未规定实参求值顺序：clang 从左到右得到正确结果，
  gcc 从右到左读到调用前的 `0`，导致 `std` 的 bzip2 / zstd 解压在 gcc 下静默返回空。
  codegen 现在把含调用的实参先求值到临时变量，实参严格从左到右；顺带修掉
  「表达式体 + `void` 返回」和 `when` 单语句分支从不刷新临时变量队列的问题
  （临时变量会漏到下一个函数里）。
- **条件表达式别名所有权**：`val base = usePacked ? packed : data` 让 `base` 只是别名，
  但编译器仍为它生成析构，释放 `packed` 和 `base` 时 double free（此前被上面的求值顺序
  bug 掩盖）。`zip.add_text` 改为直接把条件表达式传给被调函数，不再产生别名局部变量。

#### Fixed

- **生成的头文件都能独立包含**：`sinter_fwd.h` 里 100 多处用到 `sinter_string`，
  却只 `#include <stdint.h>`，单独包含它（手写 `.c`、IDE 解析、`ccheck`）会报
  「未知的类型名 `sinter_string`」。现在 `sinter_fwd.h` 自己引用 `sinter_runtime.h`，
  每个生成的头文件都自带字符串 / 定宽整数 / `size_t` 的定义，不再依赖包含顺序。
- **`artifact = "static"` / `"shared"` 的包能构建**：`sinter build` 生成 CMakeLists 时
  一律写 `add_executable`，静态库工程（新建项目向导里的「静态库」模板）没有 `main`，
  链接阶段必然失败（`undefined reference to main`）。现在按 `artifact` 生成
  `add_library(... STATIC)` / `add_library(... SHARED)`，产物分别为 `lib<name>.a` /
  `lib<name>.so`，`--run` 对库包继续直接跳过。
- **`sinter build` 不再释放清单里的 `name`**：`artifactName(name)` 曾直接把入参返回，
  调用方随后 `sinter_string_free` 它，等于把 `sinter.toml` 里的包名缓冲区 free 掉；
  之后任何读 `m.name` 的步骤都会读到随机内存（表现为生成 `????.sinterlib` 这种乱码文件名）。
  现在 `artifactName` 返回复制品，所有权清晰。
- **共享库的产物路径与运行判断**：`artifact = "shared"` 的包以前报告的是
  `build/cmake/<name>`（可执行文件路径），实际产物是 `lib<name>.so`；
  现在按目标平台给出 `lib<name>.so` / `lib<name>.dylib` / `<name>.dll`，
  并且只有 `artifact = "exe"`（或未写）才允许 `--run`。
- **`SINTER_TARGET` 必须是目标三元组**：它表示交叉编译目标（如 `x86_64-linux-gnu`），
  工具若把包名之类的值写进去，会被直接交给 `zig cc -target`，得到
  `unknown architecture`。现在 `sinter` 只接受含 `-` 的三元组，其余值忽略并给出警告。

### [1.0.0] - 2026-11-22

#### Added

- **完整自举工具链**：`sinter`（编译器 + 包管理器/构建前端）、`sinterd`（守护进程）、
  `sinter-lsp`（语言服务器）全部用 Sinter 实现，并由自己构建。
- **现代语言特性**：模块与导入、静态类型、类/数据类/结构体/枚举/接口、单态化泛型、
  扩展函数、lambda、默认/命名/可变参数、重载链接名、闭区间、`when` 分支、异常、RAII、
  `del`、`@no_raii` 与 C 互操作。
- **按模块拆分代码生成**：生成 `sinter_runtime.c/.h` 与每模块一个 `sinter_<module>.c/.h`，
  并写出 `sources.cmake`；`build` / `emit-c` / `emit-cmake` 不再依赖单个大 C 文件。
- **可移植 CMake**：生成的 `CMakeLists.txt` 只使用 `${CMAKE_CURRENT_LIST_DIR}` 与
  `${CMAKE_CURRENT_BINARY_DIR}`，不写入 `SINTER_ROOT`、`CMAKE_ROOT` 或本机绝对路径。
- **包管理器**：`sinter.toml` 支持相对 `path:` 依赖与 `file:` 版本引用；提供
  `build` / `init` / `emit-c` / `emit-cmake` / `tree` / `install` / `add` / `remove` /
  `list` / `search` / `info` / `clean` / `fmt`。
- **CMake 自动探测与并行构建**：跳过损坏的 cmake 安装，支持 `-j8`、`-j 8`、`--jobs 8`
  与 `SINTER_JOBS`。
- **Zig 交叉编译**：`SINTER_TARGET=<triple>` 覆盖 x86_64/aarch64 的 Linux、macOS、Windows
  共 6 个目标，四个工具均可构建。
- **源码格式化与 C 前端**：`sfmt` 支撑 `sinter fmt` 与 `sinterd format`；`cfront` 提供
  C99 词法/解析与 C 重排，服务于 `sinterd` 的 C 相关操作。
- **编辑器支持**：`sinter-lsp` 提供诊断、文档符号、hover 与 initialize/shutdown；
  `--self-test` 与真实 stdio 协议测试共同覆盖。

#### Fixed

- 普通代码生成阶段也会报告并拒绝解析/语义诊断，不再静默生成非法 C。
- 生成的 C 在包含 libc 头文件之前定义 `_POSIX_C_SOURCE`，修复 `struct addrinfo` 在严格 C 标准下不完整的问题。
- 没有显式 `module` 的源文件归入合成模块 `program`，旧式入口重新生成可用 `main`。
- 临时字符串提升避免跨迭代复用已释放缓冲区；空参数函数统一写成 `(void)`。
- Release 构建自动剥离符号；Debug 保留符号。
- Android 交叉构建不再链接独立的 `pthread`，生成的 CMake 改用 `m dl`。

### [历史阶段]

- 语言与工具从旧的机器名迁移到 Sinter：CLI、扩展名、清单、锁文件、环境变量、C 运行时前缀、
  CMake 目标与插件标识统一更新。
- 标准库拆成按模块显式导入的形式；独立包（std、algo、json、net、toml、zip）逐步迁到 `packages/`。
- 守护进程、LSP、格式化器与 C 前端从实验脚本演进为可自举的 Sinter 工程。

---

## English

### [1.3.0] - 2026-12-05

#### Added

- **Media stack**: `std.audio` (miniaudio 0.11.26) and `std.image` (the five stb
  headers), vendored as source and compiled into the static target. No `.a` or
  `.so` is downloaded. Audio covers WAV/MP3/FLAC decode, WAV encode, DSP,
  capture and optional `ma_engine`; images cover PNG/JPG/BMP/TGA/GIF/PSD/HDR
  decode, encode, resize, font rasterization and rect packing.
- **Structured media views**: `std.core.media` adds `Image` / `Pcm` and
  borrowed views, carried across `.sinterlib` as a stable `bytes` + metadata
  ABI.
- **Bundled archive codecs**: `std.archive.lz4` / `std.archive.zstd` compile
  vendored C sources (LZ4 1.10.0 + LZ4HC, Zstandard 1.5.7 single-file) instead
  of probing a system `.a` or loading a runtime `.so`; adds `lz4CompressHC`.
- **Complete language course**: `site/learn/` is now a 20-chapter,
  self-contained Sinter course covering types, control flow, classes,
  generics, errors, annotations, CTFE, C interop, shared-library ABI, async,
  the standard library, features and tooling.

#### Changed

- **Faster bootstrap tests**: `check_sinter.sh` now caches stage products,
  compiles generated C in parallel, reuses stage2 and parallelizes toolchain
  builds. Cold wall time is 36.5% lower than 1.2.0; warm is 76.2% lower.
- **Versions**: 1.2.0 → 1.3.0; `std` 1.7.0 → 1.8.0; site and WASM rebuilt.

#### Fixed

- The installer installs every package and preserves `// @lite`, SPDX and
  copyright comments.

#### Known limits

- Ogg Vorbis is unavailable because miniaudio's backend needs
  `stb_vorbis.c`, outside the locked stb set; it reports `error[E_AUDIO]`.
- Android is unchanged in this release; build and device verification remain
  at the 1.2.0 baseline.

### [1.2.0] - 2026-12-04

#### Added

- **Complete LSP**: diagnostics, definition, hover, completion, references,
  rename, semantic tokens, code actions, formatting, folding, document
  highlight, signature help, and workspace symbols are all acceptance-tested
  by `tests/check_sinter_lsp.sh`.
- **Website**: 16 Playground examples (covering the required 12), a graded `learn/` path, and a WASM
  build produced with the 1.2.0 compiler.
- **Release artifacts**: complete toolchain zips for 13 platform/architecture targets plus
  `build/SHA256SUMS`; each bundle contains `sinter`, `sinterd`, `sinter-lsp`, `install.sh`, and
  an offline `packages/std`.

#### Changed

- **Docs cleanup**: removed stale/duplicate docs; added
  `docs/EDITORS.md` and `docs/RELEASE_1.2.0.md`.
- **Versions**: 1.1.1 → 1.2.0; standard library `std` 1.6.0 → 1.7.0.

#### Fixed

- LSP add-import code action read diagnostics from the wrong JSON document.
- Semantic tokens now classify builtin types as `type`.

### [1.1.1] - 2026-12-04

#### Added

- **Syntax extensions v2 (implemented subset)**: `if::not`, `if::compilation`,
  `if::not::compilation`, `when::compilation`, and expandable
  `while::compilation` + `emit`.
- **Compile-time stage**: `transformProgram` runs after `sem` and before
  `codegen`, handling compile-time pruning, `@static_assert` /
  `@compile_error`, `@reverse`, and deprecation diagnostics.
- **Annotations**: `@deprecated` (with `@allow_deprecated` and
  `W_DEPRECATED`), `@reverse`, `@inline` / `@noinline`, `@must_use`,
  `@export` / `@link_name`, `@packed`, `@align`, `@threadlocal`, `@atomic`,
  `@section`, `@used` / `@weak`, `@constructor` / `@destructor`, `@derive`,
  `@ct_only`.
- **Statement/expression sugar**: `defer` / `errdefer`, labeled
  `break` / `continue`, `match` (ranges, `_`, guards and class
  destructuring), `f"..."` / `fmt"..."`, `??` / `??=`, `..=`.
- Documentation in [`docs/EXTENSIONS.md`](docs/EXTENSIONS.md) and regression
  cases `features` / `deprecated` / `compile_error_bad` / `static_assert_bad` /
  `reverse_bad`; `tests/check.sh` now supports an optional `expect_warn.txt`.
- **P0 follow-up**: `@pre` / `@post` / `@invariant` emit runtime checks;
  `@tailcall` / `@stack` / `@arena` report `E_NOT_IMPLEMENTED`;
  `@unroll` / `@simd` emit pragmas; `@derive` all five modes work and
  unsupported fields report `E_DERIVE_UNSUPPORTED`; f-string width/precision/base use
  `snprintf`; `@comptime fun` reports `W_COMPTIME_RUNTIME`; unsafe `defer`
  in a try block reports `W_DEFER_EXC`; LSP hover/completion mark deprecated
  symbols.
- **v3 implemented subset**: `if` / `when` / `try` expressions, trailing
  lambda with implicit `it`, `let` destructuring, `with` blocks,
  `downTo` / `step` ranges, `apply` / `also` / `run` / `let` / `takeIf` /
  `takeUnless`, `typealias`, `::fn` / `Type::member` references, `@cfg`,
  `use ... as` / `.{...}` / `.*`, and property accessors. Semantic fixes cover
  private-method `@invariant` suppression, `@post` on every return form,
  `@derive(Hash|Ord)`, `@rt_only` CTFE `E_CT_IMPURE`, `@unroll` constant
  validation, MSVC `@simd` guard, f-string `E_FMT`, named-argument duplicate /
  unknown diagnostics, and function-level `embed C` local mapping.
  `inline fun`, `break value`, delegated/extension properties, union types, and
  pointer sugar remain future work.
- **P1 gaps**: `@unroll(N)` now accepts `@const` globals and `@comptime`
  calls (runtime variables still report `E_CT_COND`); `inline fun`,
  `break value`, delegated/extension properties, union types, and pointer
  sugar now parse and report `E_NOT_IMPLEMENTED` with the feature name.
  Contract docs note checks in Debug/Release and `@check(always)` as `W_IGNORED`.

### [1.1.0] - 2026-11-29

#### Added

- **`.sinterlib` declaration modules and real dynamic libraries**: a package with
  `artifact = "shared"` now publishes `<package>.sinterlib` next to `sinter.toml` after
  `sinter build` — a **declaration-only** Sinter source file (`module <package>` plus one
  `bind C fun <name>[<c symbol>](a0: <type>, ...): <ret>` line per exported function).
  Consumers just `import <package>` and call those functions: `sinter build` reads the
  `<gen>/sinterlibs.txt` the compiler wrote and adds `target_link_directories` /
  `target_link_libraries` / `BUILD_RPATH` automatically, so no link flags are needed in
  `sinter.toml`. The same mechanism covers **native dynamic libraries**: drop a hand-written
  `m.sinterlib` (e.g. `// sinterlib lib=m` plus `bind C fun sqrt(x: f64): f64`) into `src/`
  and `import m` links `-lm`. The file name picks the library (`mylib.sinterlib` →
  `-lmylib`) and a first-line `// sinterlib lib=<name>` directive overrides it. Names are
  per platform: `<name>.dll` on Windows, `lib<name>.dylib` on macOS, `lib<name>.so`
  elsewhere. `.sinterlib` now exports the **full Sinter surface**: public
  `class` / `struct` / `data class` / `enum` declarations with constructor signatures, field
  layouts and bodyless methods, so consumers regenerate a layout-identical struct and call the
  library's symbols; free functions still use `bind C fun name[csymbol](...)`. Only literal
  defaults are preserved; other default arguments must be passed explicitly.
- **Portable exports**: generated CMake no longer emits machine-specific
  `target_include_directories(<name> PUBLIC /home/.../src/<name>)`. Hand-written `.c` / `.h`
  files are copied into the generated-source directory and CMake only references
  `${CMAKE_CURRENT_LIST_DIR}`-relative paths, so an exported project builds on any machine.
- **`sinter-lsp` / Kate plugin 1.1.0**: the language server reports 1.1.0 and adds snippets
  for `embed C header` and Sinter-implemented `bind C fun`; it also accepts lowercase `embed c`.
  The Kate plugin is 1.1.0, its syntax file recognises `.sinterlib`, and the stale `sinterc`
  reference is gone. The three snippet tables stay in sync (27 checked).
- **Standard M3E website**: the site now uses Google's official `@material/web` components
  and `@material/material-color-utilities` dynamic color (Material blue by default, light/dark
  follows the operating system). The playground runs the **real Sinter compiler** (see below).
- **Website and installation**: new static `site/` (M3E, 7 languages, custom theme color,
  real-compiler playground), deployed to GitHub Pages by `.github/workflows/pages.yml`.
  `install.sh` builds the toolchain and installs std plus the built-in packages, and release
  bundles ship the installer and the std sources.
- **The real compiler in the browser**: the new `src/wasm` package links the exact same
  `compiler` library as the native `sinter` binary (lexer, parser, semantic model, C code
  generator) and only replaces the CLI shell. It is built to `site/wasm/sinter_wasm.wasm` with
  `zig cc -target wasm32-wasi`; the page provides WASI and an in-memory filesystem through
  `@bjorn3/browser_wasi_shim`, mounts the user's source plus `packages/std`, and calls
  `compiler.emitDir` to produce genuine C and the real diagnostics. Nothing is uploaded.
  `tool/build_wasm.sh` reproduces the build; the runtime gained `__wasi__` guards so it no
  longer needs `execinfo`.
- **Release artifacts stripped with `llvm-strip`**: `tool/build_wasm.sh` runs
  `llvm-strip --strip-all` on the WebAssembly module, dropping roughly 2 MB of DWARF debug
  sections (3.16 MB → 0.98 MB) without changing behaviour. `tool/build_release.sh` strips
  `sinter` / `sinterd` / `sinter-lsp` for every platform, and `install.sh` prefers
  `llvm-strip`, falling back to `strip`.
- **Website deploys with GitHub Actions**: `.github/workflows/pages.yml` is back
  (`upload-pages-artifact` + `deploy-pages`; `configure-pages` uses `enablement: true` so the
  first run switches Pages to the Actions source). The custom domain `sinterlang.dev` is not
  registered yet, so `site/CNAME` is intentionally absent — with an unresolvable custom domain
  GitHub Pages would redirect the `github.io` URL and the site would not open. The README lists
  the A / AAAA / CNAME records to add once the domain exists.
- **Windows target fixed**: the embedded C in `src/sinter/src/main.sinter` compiles
  `pwd.h` / `getpwuid` only off Windows and uses `USERPROFILE` plus `_getcwd` there, so all
  13 platform packages build.
- **Release notes**: new `docs/RELEASE_1.1.0.md` with the bilingual release notes and the
  platform matrix.
- **`.sinterlib` generation rules**: a `.sinterlib` is produced only for `artifact = "shared"`
  packages that actually have an exported entry (public functions/types or Sinter-implemented
  `bind C fun` bodies). Other artifact kinds generate none, and bodyless `bind C fun` bindings are
  no longer advertised as exports. Stale `exports.sinterlib` files are removed.
- **C functions implemented in Sinter**: `bind C fun name(...)` without a body still binds an
  external C symbol; with a `{ ... }` or `=> expr` body it instead **implements that C symbol in
  Sinter**, exporting a function under the exact name (e.g. `sinter_c_add`) that pure C code can
  declare and call. The parser records an explicit body with the `F_BODY` flag.
- **`artifact = "header"`**: a single-header library for pure C projects. The build publishes
  `<name>.h` (C declarations only), a `<name>.c` carrier (defines `<MACRO>_IMPLEMENTATION` then
  includes the header) and `<name>_gen/` with the generated C/headers. C projects just include
  the header for declarations; compiling `<name>.c` or defining the macro adds the full
  implementation, including Sinter-implemented C functions, hand-written `.c` files and module code.
- **`std.dl`**: `dlOpen` / `dlSym` / `dlClose` / `dlError` wrap `dlopen` / `dlsym` /
  `dlclose` / `dlerror` (`LoadLibraryA` / `GetProcAddress` / `FreeLibrary` on Windows). A
  symbol returned by `dlSym` can be cast with `as (args) -> ret` and called directly.
- **`std.md5`**: RFC 1321 MD5 with an incremental `Md5` class and one-shot `md5`, `md5Hex`,
  `md5Text`, `md5TextBytes`; binary data uses `ByteArray`, text helpers return lowercase hex.
- **Unified standard library**: `packages/` now contains only `std`. The former
  `algo`, `json`, `net`, `toml`, `zip` packages became the `std.aes`, `std.json`,
  `std.net`, `std.toml`, `std.zip` modules; projects need one `path:` dependency.
  The duplicate `net` copy and five package manifests are gone: same functionality, smaller dependency surface.
- **Per-module headers and a shared forward header**: each module emits only its
  own `.c`/`.h`; a module header includes exactly the headers of the modules it
  directly imports, plus the program-wide `sinter_fwd.h` (a `typedef struct` and
  `__to_str` prototype plus an `extern const char* __type_name` for every
  generated type, and the guarded `bind C struct` definitions). The shared
  `sinter_decls.h` is gone, so a single module can be vendored on its own; still
  C99. `sinter build` automatically adds hand-written `.c` files to the CMake
  target; `ccheck` keeps the C front-end.
- **Symbol visibility**: non-`pub` module functions and globals are emitted as C
  `static`, and module headers export only externally linked symbols; a
  `priv module` can only be imported from inside its own package.
- **`@borrow` annotation**: a field or parameter may be marked `@borrow` to say it
  only aliases a value owned elsewhere; generated destructors leave such fields
  alone. Used for shared read-only analysis results.
- **Compiler optimization levels**: `-O0..-O3` / `--opt`, also driven by
  `sinter build --opt`. Optimization is delegated to the C toolchain: from `-O1`
  on the build adds `-ffunction-sections -fdata-sections` and the link step uses
  `--gc-sections` / `-dead_strip` to drop unreachable code. The Sinter front end
  emits clean `static` code and no longer performs aggressive compile-time dead
  code elimination.
- **Expanded std**: added `std.complex`, `std.geometry` (Vec2/Vec3), `std.bitset`, `std.hash`, `std.csv`, `std.url`, `std.uuid`, `std.queue`, plus more `std.algorithm` helpers (iota/repeat/take/drop/countIf/unique/rotate/prefixSums/zipSum/sortStr/binarySearchStr).
- **Safe destructors**: every reference-type instance carries a `__destroyed`
  guard (the field is emitted last), making destructors idempotent; `del` really
  releases and nulls the alias, so repeated release never double-frees. A class
  without a user destructor now destroys each owned field (containers, generics,
  classes with a destructor) before `free(self)`, fixing the old destructor that
  only freed the object itself and leaked its fields; `@borrow` fields are
  skipped. Added the `safedel` regression case.
- **Streaming two-stage bootstrap**: `tool/rebuild.sh` first builds stage 1 at
  `-O0` with a known-good compiler, then uses stage 1 to build the final
  compiler at `-O3`; the installed `sinter` is the optimized one.
- **Template specialization and reflection**: `specialize class Box<i64>` selects a
  concrete implementation. Every class / struct / data class / enum / generic instance
  emits `__type_name` and `__to_str`; `println` prints arbitrary values and
  `typeName` / `describe` expose reflection.
- **Operator overloading completeness**: bitwise and shift operators, `=== !==`,
  unary `+`, and index `get`/`set`; data class `==` routes to generated `__equals`.
- **Generic blank values**: generic types now blank to an empty container instance
  instead of NULL.
- **Containers and algorithms**: added `std.vector` (STL/Rust-style contiguous
  container) and `std.algorithm` (map/filter/fold/reduce/any/all/none/find/sort/
  binarySearch plus Kotlin-style scope helpers); Rust-style combinators on
  `Option` / `Result`.

- **Independent repository**: this directory is now used as a standalone repository. All docs,
  commands and relative paths are rooted here.
- **Complete documentation rewrite**: the README and the language, self-host and package docs in
  `docs/` are rewritten Chinese-first, English-second. The language is described as a modern
  language with a broad feature set, without analogies to other languages.
- **Optional editor checks**: CLion plugin sources belong to a separately maintained plugin
  project; when absent those checks are skipped explicitly and do not affect compiler regressions.
- **All-platform release bundles**: added `tool/build_release.sh` and `tool/android-ndk-cc.sh` to
  build all four tools for 13 targets — Linux (x64/x86/arm64/arm), Windows (x64/x86/arm64),
  macOS (x64/arm64) and Android (arm64/arm/x64/x86) — and package them as
  `build/<platform>.<arch>.zip`. Android uses NDK 28.2.13676358.
- **`std.platform` target detection**: added `target()` / `os()` / `arch()` / `isWindows()` /
  `isLinux()` / `isMacOS()` / `isAndroid()` / `isX86_64()` / `isAArch64()` / `name()`.
  Host builds detect via C preprocessor macros; cross builds read `SINTER_TARGET`.

#### Changed

- **Package directory renamed**: `sinterpackages/` → `packages/`. All `path:` dependencies in
  `sinter.toml`, test scripts, docs and copyright years were updated; copyright year is now **2026**.
- **Original compiler relationship clarified**: the initial C++ prototype is kept only as a
  historical branch of this repository:
  <https://github.com/eternalfuture-e38299/sinterlang/tree/bootstrap-compiler>.
  Current development, packages and tests all live here.
- **Much faster scanning**: fixed lexer `startsWith()` allocating a substring per punctuation;
  `List.equalsAt()` gives the parser zero-clone token comparison; `List.addRaw()` stops an malloc
  per empty AST string; CLI `collectSinterFiles()` uses one `listDir` + hash dedup instead of
  O(n²) directory walks; LSP member/module symbols use hash chains, token lookup is binary-searched,
  and edits skip unchanged files via size+mtime. 300k-line `initialize` dropped from ~3.8s to
  ~2.5s, 1000 files from 3.9s to ~80ms, completion from 10.8ms to ~2.8ms.
- **CLion plugin: indexing no longer freezes the IDE, and navigation/inspections actually work.**
  The indexer used to recursively walk the whole VFS tree inside a single read lock, call
  `getCanonicalPath()` for every node and read every file's text while holding the lock, which
  froze the EDT in `acquireWriteIntentPermit` for 112 s (the IDE log named `dev.sinter.clion`).
  Collection now uses a short read lock for paths only and reads text via `java.io` outside the
  lock: 1164 files / 139 s → 33 files / 419 ms. Two silently broken features were also fixed:
  the parser never wrapped identifiers in composite nodes, so the platform never called
  `createElement` and `SinterIdentifierElement` / `SinterDeclarationElement` did not exist at all,
  leaving rename, find usages, navigation and the unresolved-call inspection inert; and the
  inspection returned a recursive visitor, which the platform rejects with
  `must not be recursive`. Identifiers now have real PSI, the inspection follows the platform
  contract, and 13 end-to-end regression tests cover it. Also removed a formatting code path that
  started a write action from a read action (`Must not start write action from within read action`).
- **C compiler selection is delegated to CMake / the CLion toolchain**: `sinter build` no longer
  forces `-DCMAKE_C_COMPILER=cc`. By default no compiler is specified, so CMake picks one for the
  platform and honours the CLion toolchain and any existing CMake cache; fix it explicitly with
  `SINTER_CC` (preferred) or `CC`, and cross builds still use `SINTER_ZIG`. The plugin's `sinterc`
  path field became an optional C compiler field (empty = let CMake decide), and
  `Tools → Sinter → Check Toolchain` now reports `sinter` / `sinter-lsp` / `std` / `packages` /
  CMake and the compiler source instead of asking for `sinterc`.
- **Argument evaluation order**: generated C used to put an out-parameter call and the read of that
  parameter into one call (`byteResult(f(..., &n), n)`). C leaves argument order unspecified:
  clang evaluates left-to-right and works, gcc evaluates right-to-left, reads the pre-call `0`, and
  bzip2/zstd decompression silently returned empty. Codegen now evaluates call-containing arguments
  into temporaries first, so arguments run strictly left to right. This also fixed two paths that
  never flushed the temporary queue (expression-bodied `void` returns and single-statement `when`
  branches), which leaked temporaries into the next function.
- **Alias ownership in conditionals**: `val base = usePacked ? packed : data` makes `base` a mere
  alias, yet the compiler still emitted a destructor for it, so freeing `packed` and `base`
  double-freed (previously masked by the evaluation-order bug above). `zip.add_text` now passes the
  conditional straight to the callee and no longer creates an alias local.

#### Fixed

- **Every generated header can be included on its own**: `sinter_fwd.h` mentions `sinter_string`
  over a hundred times but only included `<stdint.h>`, so including it alone (a hand-written `.c`,
  an IDE parser, `ccheck`) failed with "unknown type name `sinter_string`". `sinter_fwd.h` now
  includes `sinter_runtime.h` itself, so every generated header carries the string, fixed-width
  integer and `size_t` definitions and no longer depends on include order.
- **`artifact = "static"` / `"shared"` packages build**: `sinter build` always wrote
  `add_executable` into the generated CMakeLists, so a static-library project (the "static library"
  template in the new-project wizard) had no `main` and always failed at link time with
  `undefined reference to main`. It now emits `add_library(... STATIC)` / `add_library(... SHARED)`,
  producing `lib<name>.a` / `lib<name>.so`; `--run` still skips library packages.
- **`sinter build` no longer frees the manifest's `name`**: `artifactName(name)` used to return
  its own argument and the caller then called `sinter_string_free` on it, freeing the package name
  buffer that came from `sinter.toml`. Any later read of `m.name` saw random memory — which showed
  up as a garbage file name like `????.sinterlib`. `artifactName` now returns a copy, so ownership
  is unambiguous.
- **Shared-library artifact path and run detection**: a package with `artifact = "shared"` used to
  report `build/cmake/<name>` (the executable path) while the real artifact is `lib<name>.so`. It
  now resolves `lib<name>.so` / `lib<name>.dylib` / `<name>.dll` for the target platform, and only
  `artifact = "exe"` (or an omitted `artifact`) may be launched with `--run`.
- **`SINTER_TARGET` must be a target triple**: the variable means a cross-compile target such as
  `x86_64-linux-gnu`. A tool that wrote a package name into it had that string handed straight to
  `zig cc -target`, which failed with `unknown architecture`. `sinter` now accepts only values that
  contain `-`, ignores anything else, and prints a warning.

### [1.0.0] - 2026-11-22

#### Added

- **Complete self-hosted toolchain**: `sinter` (compiler + package manager/build frontend),
  `sinterd` (daemon) and `sinter-lsp` (language server) are all implemented in Sinter and built by it.
- **Modern language features**: modules and imports, static types, classes/data classes/structs/
  enums/interfaces, monomorphized generics, extension functions, lambdas, default/named/variadic
  parameters, overload link names, inclusive ranges, `when` branches, exceptions, RAII, `del`,
  `@no_raii` and C interop.
- **Per-module code generation**: emits `sinter_runtime.c/.h` plus one `sinter_<module>.c/.h` per
  module and writes `sources.cmake`; `build` / `emit-c` / `emit-cmake` no longer depend on one large C file.
- **Portable CMake**: generated `CMakeLists.txt` only uses `${CMAKE_CURRENT_LIST_DIR}` and
  `${CMAKE_CURRENT_BINARY_DIR}`; no `SINTER_ROOT`, `CMAKE_ROOT` or machine-local absolute paths.
- **Package manager**: `sinter.toml` supports relative `path:` dependencies and `file:` version
  references, with `build` / `init` / `emit-c` / `emit-cmake` / `tree` / `install` / `add` /
  `remove` / `list` / `search` / `info` / `clean` / `fmt`.
- **CMake detection and parallel builds**: skips broken cmake installations and supports `-j8`,
  `-j 8`, `--jobs 8` and `SINTER_JOBS`.
- **Zig cross builds**: `SINTER_TARGET=<triple>` covers six targets (x86_64/aarch64 Linux, macOS
  and Windows) for all four tools.
- **Formatting and C frontend**: `sfmt` backs `sinter fmt` and `sinterd format`; `cfront` provides
  C99 lexing/parsing and C reindentation for `sinterd` C operations.
- **Editor support**: `sinter-lsp` provides diagnostics, document symbols, hover and
  initialize/shutdown, covered by both self-tests and real stdio protocol tests.

#### Fixed

- Normal code generation now reports and rejects parse/semantic diagnostics instead of silently
  emitting invalid C.
- Generated C defines `_POSIX_C_SOURCE` before libc headers, fixing incomplete `struct addrinfo`
  under strict C standards.
- Files without an explicit `module` go into the synthetic `program` module, restoring usable
  `main` generation for legacy entry points.
- Temporary string promotion avoids reusing freed buffers across loop iterations; empty-parameter
  functions are emitted as `(void)`.
- Release builds strip symbols automatically; Debug keeps them.
- Android cross builds no longer link a separate `pthread`; generated CMake uses `m dl`.

### [Historical]

- The language and tools were renamed from the old machine name to Sinter: CLI, file extension,
  manifest, lockfile, environment variables, C runtime prefix, CMake targets and plugin identities.
- The standard library was split into explicitly imported modules; standalone packages
  (std, algo, json, net, toml, zip) were gradually moved under `packages/`.
- The daemon, LSP, formatter and C frontend evolved from experimental scripts into self-hosted
  Sinter projects.
