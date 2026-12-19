# 变更记录

> 中文在前，英文在后。格式参考 [Keep a Changelog](https://keepachangelog.com/)，
> 版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## 中文

### [1.4.0] - 2026-12-19

#### Added

- **1.4.0 发布整理、文档同步与 AI 速成 Skill（第 84 轮）**：新增面向 AI 的 `docs/AI_SKILL.md`
  与项目内 OpenCode skill `.opencode/skills/sinter/SKILL.md`（心智模型、语法速查、所有权/RAII、
  std 模块地图、C 互操作、CLI、四套测试门禁与平台验证边界）；同步 `docs/RELEASE_1.4.0.md`、
  `docs/AI_PROMPT.md`、`docs/SELFHOST.md`、README 文档索引与版本/测试计数；用两阶段自举的
  `1.4.0` 编译器重跑全套门禁并构建 13 个平台发布包（含 `build/SHA256SUMS`）与站点 WASM；
  为 `compiler` 模块补齐显式 `import std.text`，并将 `sinterlibDirectiveText` 的自由函数
  `trim(...)` 改为 `str.trim()` 扩展方法调用，修复独立 WASM 入口编译依赖外部模块符号的问题。

- **Learn 页面 19 种语言完整本地化（第 83 轮）**：新增 `site/learn/learn-i18n.js`、
  `learn.js`、`learn-templates.js` 与 `site/learn/locales/` 19 种语言词典（每种 388 个键），
  将 Learn 首页与完整语言指南的标题、简介、课程目录、20 个章节正文、表格、提示框、代码块标注、
  页脚、复制按钮与无障碍标签全部翻译；语言检测复用站点 `i18n.js` 的浏览器语言与 localStorage 设置，
  切换时同步 `<html lang/dir>`、标题、meta description/OG 元数据，阿拉伯语启用 RTL 布局且代码块与
  代码标识符保持 LTR；Learn 页头部语言选择器与首页一致，使用官方 `@material/web` 的
  `md-outlined-select` 组件、`md-select-option` 选项与同一套 M3E 动态配色/明暗主题初始化，移除
  原先自定义原生 select 样式，并扩展 `tests/check_site.sh` 校验 19 种语言词条完整性、占位符一致性、
  模板转义与 M3E 选择器标记。
- **站点 Sinter 语法高亮与代码补全（第 82 轮）**：新增无依赖的 `site/sinter-syntax.js`，
  实现 Sinter 词法/语法着色（关键字、类型、函数、注解、字符串/字符、数字、注释、运算符与标点）
  以及语法补全：Playground 编辑器替换为带高亮覆盖层与可键盘/鼠标操作的补全弹窗的编辑器，支持
  关键字/内建类型/局部变量/参数/类/函数/泛型与标准库（懒加载 `std-sources.js` 建立 174 个 std
  模块索引）/import 模块路径/成员访问补全（类型推断、类字段与方法、所有 std 与用户 `ext fun`、
  内建容器方法、链式调用）、`@` 注解与函数调用括号补全；支持前缀过滤、上下键/Enter/Tab/Escape、
  Ctrl+Space 主动补全与滚动/光标同步。主页与 Learn 页静态代码块自动语法高亮，并补齐 RTL 下代码
  编辑器保持 LTR 的样式。
- **官方网站多语言扩展（第 81 轮）**：`site/i18n.js` 的界面语言从 7 种扩展到 19 种，新增
  繁體中文、Português、Русский、Italiano、العربية（含 RTL 布局）、हिन्दी、Türkçe、Tiếng Việt、
  ไทย、Bahasa Indonesia、Nederlands、Polski 完整词典（统一 80 个键），完善 `zh-TW`/`zh-Hant` 与
  区域语言自动检测、页面 `lang`/`dir`/meta description/OG 元数据同步、Learn 导航翻译与阿拉伯语
  RTL 样式（代码块保持 LTR）；更新 `site/index.html`、`site/styles.css`、README 与站点说明。
- **C++ 作用域、未使用符号快速修复与 macOS QEMU 验证（第 80 轮）**：`sinter-lsp` C/C++ 索引
  支持嵌套 namespace、class/struct/union、enum class、访问控制、继承、成员/构造/析构/静态/嵌套类型、
  类外定义（`Foo::bar`/`Foo::Foo`/`Foo::~Foo`），解析 `Ns::Type`、`Class::method`、`obj.member`/
  `ptr->member` 链、`this->` 与限定枚举值；hover/定义/声明/实现/引用/重命名/符号/语义高亮/补全/
  签名帮助均按作用域工作，成员补全区分对象与 `::` 并过滤访问级别；新增 `unused-variable`/
  `unused-parameter`/`unused-function`/`unused-global`/`unused-macro` 诊断与删除声明/参数/宏/函数的
  codeAction 快速修复（覆盖 C 与 C++）；C++ 文档跳过 cfront/csem 的严格 C 诊断避免误报；扩展
  `check_sinter_lsp.sh` 覆盖跨文件 C++ 作用域、类型层级、成员链、补全过滤、签名帮助与五类未使用
  符号快速修复。macOS 使用 QEMU + OpenCore/OVMF 准备本地 Sequoia x86_64 镜像并完成运行时冒烟。
- **C 语言 clangd 风格 LSP 完整升级（第 79 轮）**：`sinter-lsp` 新增 token 级 C 索引与
  类型推断（函数/原型/定义、参数/局部、struct/union/字段、匿名与命名 typedef、enum/enumerator、
  全局、宏、include 与文档注释，支持 typedef/指针/数组/成员链/解引用/函数返回类型），支持
  跨文档 C 工作区定义/声明/引用/重命名/符号/包含链接、上下文感知成员补全（`.`/`->`/链式）与
  include/本地/参数/符号/类型/宏/关键字/内建 typedef/函数 snippet 前缀过滤补全、完整签名 hover
  （保留 `fun add` 兼容文本）、definition/declaration/typeDefinition/implementation、
  scoped references/highlight/rename、嵌套调用与内建 libc 函数的 signatureHelp、未知成员/变量/
  函数/类型最近名称与缺失标准头 include 的 codeAction、整文件/范围格式化、层级文档/工作区符号、
  call/type hierarchy、full+range semanticTokens、folding/documentLink/selectionRange/inlayHint；
  工作区诊断与符号合并 C 文档，路由 `initialize`/hover/补全/签名/跳转/引用/重命名/诊断等全部
  C 方法；扩展 `check_sinter_lsp.sh` 覆盖新特性并保留原有 Sinter/C 回归。
- **`.sinterlib` 模块级全局变量 dlopen 透明代理（第 79 轮）**：`exportedSinterlib` 导出
  `pub var` 全局变量并校验类型；dlopen 模式下头文件改为发出 `T* __sdl_g_<module>_<symbol>(void);`
  访问器，消费端对全局的读取、赋值/复合赋值、成员访问、取地址、`del` 清理、move/字符串/值结构体
  赋值与全局初始化全部经 `(*accessor())` 转写，模块 C 生成惰性 `dlsym` 缓存指针，支持整数/浮点/
  布尔、`str`/`bytes`、值结构体、类指针、`cstr`/`ptr`；手写 `.sinterlib` 可用 `@export("symbol")`
  指定真实符号名，link 模式保持 `extern` 直连；首部指令解析仅识别以 `// sinterlib` 开头的注释，
  避免生成文件头注释误判 `link`；新增 `dlopen_globals` 回归（含共享库全局类/结构体/析构/字符串/
  bytes/全局初始化与手写别名）。
- **LSP 扩展函数/函数补全与 `.sinterlib` 运行时 dlopen（第 78 轮）**：`sinter-lsp` 为
  `ext fun` 记录接收者与 `ext fun Recv.name(...)` 签名，支持扩展函数声明/调用的 hover、
  definition/declaration、references、rename、诊断、语义高亮、成员补全（含内建类型、泛型实例、
  类型限定、模块补全与输入前缀过滤）、按参数个数的重载解析与多签名 signatureHelp、函数调用
  snippet 补全（`name(${1:param}, ...)`）、call hierarchy 精确解析过滤、`textDocument/declaration`
  与 `textDocument/semanticTokens/range`，并让 `workspace/symbol` 支持 `Recv.name` 查询。
  `.sinterlib` 默认改为运行时 `dlopen`/`dlsym`（Windows `LoadLibraryA`/`GetProcAddress`）：
  C 后端为导出函数、类构造/析构/拷贝、结构体、载荷枚举、方法、data 辅助与 `__to_str`/
  `__type_name` 生成同名 wrapper，按首次调用惰性加载，不再添加 `-l<lib>`、`BUILD_RPATH` 或
  `DT_NEEDED`；支持 `// sinterlib lib=<名字>`、`dlopen=<path|soname>`/`path=`/`file=` 候选覆盖
  与 `// sinterlib link` 显式恢复链接模式，加载/符号失败抛 `E_DL_OPEN`/`E_DL_SYMBOL`；新增
  `dlopenlib` 回归（共享库类/方法/类型名与缺库/缺符号异常、无链接 CMake 断言）并扩展
  `check_sinter_lsp.sh` 的扩展函数/重载/补全断言。
- **精确逐类型辅助裁剪、泛型/数组/枚举 RAII、异常清理栈与跨模块裁剪（第 76 轮）**：
  `__to_str`/`__type_name`/`__equals`/`__hash`/`__compare` 分别按真实使用类型裁剪，补齐泛型函数/类
  实例扫描、`typeName` 与用户 `toString`/`eprintln`/插值区分、`Box<T>.describe()` 的泛型元素文本分派；
  泛型容器的 clone/drop/free/alloc/grow/text/hash/cmp 按元素类型正确分派。数组支持构造参数、默认字段、
  枚举常量字符串/数组初始化与嵌套数组递归深拷贝/释放；枚举支持 `~` 析构、`@copy`/`@move`/`@copy_assign`
  钩子及值语义原地赋值。使用运行时清理栈注册所有局部变量的析构回调，实现同函数/跨函数异常展开、
  `try`/`catch`/`finally` 正常返回/重抛/catch 抛出/catch 返回与匿名 catch 的异常值所有权；修复 throw
  所有权、catch 绑定泄漏、finally 抛异常覆盖时 pending 异常释放及跨函数 defer/errdefer。修复
  `List.removeAt`/`takeAt`、`Vector.erase`、`LinkedList.grow`、`HashMap.rebuild`/`putRaw`、
  `BTreeMap` split/upKey/upVal 所有权、`Array.fill`/`copyOf`、`SmallVec` 析构、`Map`/raw 转移、
  `@sync` 泛型实例互斥锁初始化；修复 `raw` 转移调用参数临时释放、可变参数临时泄漏、全局非恒定
  初始化、字符串独立模板/`typeName` 原生类型、`enum` 参数联合类型诊断与精确 include 裁剪（仅保留
  实际引用到的显式 `std.*` 模块）；新增 `helper_exact`/`array_ctor_enum`/`enum_hooks`/
  `container_ownership`/`exceptions_advanced`/`global_init` 回归用例。
- **C++ 风格 RAII 覆盖赋值与逐类型清理（第 75 轮）**：字符串局部/成员/索引赋值统一先计算/克隆
  右侧值，再经 `sinter_string_assign` 释放旧存储（同指针自赋值安全）；值 `struct`/`enum` 的局部
  与成员赋值先构造临时副本再析构旧值，`copyFrom`/`moveFrom` 等赋值钩子自动分派且自赋值安全；
  拥有资源的引用类字段覆盖时按钩子或拷贝构造新值并析构旧值，非拥有/借用引用字段保持裸指针语义；
  原生指针索引（`*T`）保持容器托管赋值，配合 std 容器新槽位零初始化与 BTreeMap `upVal` 克隆修复
  固定数组/容器别名 UAF；泛型实例构造参数字段按替换后的类型克隆字符串；新增 `raii_overwrite`。
- **前端裁剪、固定数组深拷贝与运行时优化（第 74 轮）**：`needText`/`needEquals` 改为按类型
  追踪并处理字段/泛型闭包（未解析的 data/derive/值类型/enum 保守回退到对应类别），
  `hash`/`compare`/`equals` 与 `==`/`!=` 两侧均参与标记；补齐 `__equals`/`__hash`/`__compare`
  跨模块原型；`scanLiveNode` 跟踪函数参数/局部变量/类上下文的类型，修复 `.toString()` 与
  反射枚举裁剪误判。固定长度 C 数组（含 `str[N]`/`[N]` 元素）在值类型/类字段拷贝和清理时按
  元素深拷贝/释放；`global_idx`/`cstruct_idx`/`spec_idx` 哈希索引进一步减少全局/外部结构体/
  特化查找扫描；`scanUsedNode` 复用 import 列表避免逐 Member 重新分配。
- **运行时与格式化修复**：生成的 `snt_out*` 与 `sinter_fmt_*` 辅助改为 `static inline`，
  整数打印改手写十进制（不再 `snprintf("%lld")`），`snt_out_s_free` 补 `fflush`；格式化辅助
  对 `snprintf` 返回 `<0` 或 `>=256` 安全分配/截断；插值 `total==0` 直接返回空字面量并释放槽；
  `sinter_gen_sb_finish` 直接把缓冲区所有权转移为字符串；值类型局部变量赋值按拷贝构造/析构深拷贝
  覆盖，自定义钩子排除 `static` 成员。

- **前端 DCE、辅助裁剪与跨模块头裁剪（第 73 轮）**：私有不可达函数、未使用类型/构造/析构/
  拷贝与 `__to_str`/`__equals` 辅助代码不再发出；`pub`/`@export`/回调/运算符/扩展调用作为
  可达根保留；模块头按实际引用的非 `std` 跨模块依赖裁剪 include，`sinter_fwd.h` 不再重复
  函数原型，模块 `.c` 只给存活的静态函数发原型。泛型实例化查找改走 `inst_idx`/`fn_inst_idx`
  哈希索引；`needText`/`needDel`/`needEquals` 驱动辅助函数裁剪。
- **值类型与泛型深拷贝**：`struct` 与带字段 `enum` 获得按值 `__copy` 与指针 `_del` 辅助，
  递归深拷贝/释放 `str`、`bytes`、嵌套值类型、引用类与容器字段；任意泛型类的实例按替换后的
  字段类型逐字段深拷贝；自然命名的 `copy`/`copyOf`/`clone`/`dup` 与同类型构造函数、赋值钩子
  在值类型上同样生效。
- **字符串局部变量与泄漏修复**：局部 `str` 借值初始化自动克隆、作用域退出释放，重赋值先求值
  新值再释放旧值；返回/`del`/`throw` 正确转移或克隆所有权；字符串字段在无用户析构时自动释放，
  用户析构负责的字段不重复释放；插值借用片段先克隆；`println`/`print` 对新建字符串结果调用
  `_s_free` 辅助，修复容器 `toString()`/插值打印等 `__to_str` 转换的临时字符串泄漏。
- **显式所有权与重载**：新增 `copy(x)` / `x.copy()` 深拷贝、`move(x)` / `move x` /
  `x.move()` 所有权转移（源置空）；`del a, b` 支持逗号分隔多对象释放；
  `struct` / `class` / `enum` 的成员函数、运算符、构造函数以及用户类型参数的自由函数
  都支持按参数类型和个数重载。

- **临时右值与泛型容器深拷贝**：类临时右值（构造/函数返回/属性与方法接收者）在完整表达式
  结束时按逆序自动析构；`List`/`Vector`/`Array`/`Deque`/`Map`/`HashMap` 的 `copy` 深拷贝
  缓冲与元素，容器 `add`/`set`/`put` 克隆元素、`get` 返回调用方拥有的克隆。
- **用户 copy/move 钩子**：支持同类型拷贝构造、`copy()`/`copyOf()`/`@copy` 方法、`@move`
  移动构造与 `move()`/`@move` 方法，以及 `copyFrom`/`moveFrom` 与
  `@copy_assign`/`@move_assign` 赋值钩子；`copy`/`move` 内建操作自动路由。

- **代码生成可读性与性能（第 72 轮）**：模块只发出实际用到的打印/插值/fmt/泛型辅助代码并加
  分节注释；控制流不再出现嵌套花括号并保留 `else if` 链，条件、返回、表达式语句去除多余的
  外层括号，表达式体函数直接 `return expr;` 且不再发出不可达的尾部 `return`。
- **编译器前端提速**：程序级事实（分析、交叉引用、泛型实例、所有权/借用信息）每次编译只
  执行一次，由各模块头/体通过 `adoptFacts` 共享；`collect` 重名检查、扩展/运算符解析、
  语义限定查找和 AST 子节点访问改为索引/零拷贝/惰性扁平缓存；短路条件中的字符串临时值
  改为惰性求值并复位，避免重复释放。
- **字符串与运行时**：字符串插值单次分配，按模块裁剪 TLS 槽位；`from_bool` 返回常量字面量，
  空串克隆/构造零分配；打印整数/浮点不再 malloc；`__to_str` 使用 `concat_own`；runtime `.c`
  只包含对应头文件而非重复声明。
- **构建与优化开关**：`sinter compile -O` 的链接命令真正传递 `-O` 级别；`sinter build`
  暖缓存优先使用系统 `/usr/bin/cmake`（避免每次调用慢速 wrapper），暖构建从约 270ms 降至
  约 25ms；`--release`/`--opt` 在参数解析后正确更新 codegen 优化等级。

#### Changed

- **版本号**：1.3.0 → 1.4.0；标准库 `std` 1.8.0 → 1.9.0；`std-lite` 保持 0.1.0；文档、站点与 WASM 同步更新。

#### Fixed

- **LSP 容器语义适配**：在拥有型泛型容器语义下，语言服务器改用原始元素槽访问/转移（`List.data`、`addRaw`、`putRaw`）处理文档、符号与并行扫描工作区，修复文档符号/悬停为空与扫描崩溃；`tests/check_sinter_lsp.sh` 全协议验收通过。
- **RAII 与所有权**：局部变量按 C++ 逆声明顺序析构；析构函数体执行后按逆声明顺序销毁
  拥有的字段；重赋值先释放旧对象；返回借用局部别名时自动拷贝；全局/字段/容器读取保持借用，
  不再由栈帧误释放。
- **工具链回归修复**：跨模块泛型空白值改为调用零参构造并在 `sinter_fwd.h` 声明；
  CMake 目标读取改为在修改后写回容器，修复 `cmake-info` 丢失 target 属性。

#### Known limits

- 异常路径上运行时清理栈先析构局部变量，再执行 `catch`/`finally`；`try` 表达式在 `catch` 重新抛出时不执行其自身的 `finally`，`try` 内引用该作用域局部变量的 `defer` 仍报 `W_DEFER_EXC`。
- 非恒定全局变量的初始化依赖 GCC/Clang 的 `__attribute__((constructor))`；泛型接口方法直接返回原始类型参数仍为已记录的后端缺口。
- 本轮只运行本机测试，未重新运行 macOS/Metal、Android 真机、aarch64 Windows 与 aarch64 Linux 运行时验证。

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

### [1.4.0] - 2026-12-19

#### Added

- **1.4.0 release preparation, documentation sync and AI quick-start skill (round 84)**: added
  the AI-oriented `docs/AI_SKILL.md` and the repository OpenCode skill
  `.opencode/skills/sinter/SKILL.md` (mental model, syntax cheat sheet, ownership/RAII, std module
  map, C interop, CLI, four validation gates and platform-verification boundaries); synchronized
  `docs/RELEASE_1.4.0.md`, `docs/AI_PROMPT.md`, `docs/SELFHOST.md`, README documentation index and
  version/test counts; re-ran all gates with a two-stage self-hosted `1.4.0` compiler and built the
  13 platform release bundles (with `build/SHA256SUMS`) and the site WASM; added an explicit
  `import std.text` to the `compiler` module and replaced the free `trim(...)` call in
  `sinterlibDirectiveText` with the `str.trim()` extension method so the standalone WASM entry
  builds without relying on symbols leaked from other modules.

- **Full 19-language localization of Learn pages (round 83)**: added `site/learn/learn-i18n.js`,
  `learn.js`, `learn-templates.js` and 19 language dictionaries under `site/learn/locales/`
  (388 keys each), translating the Learn home page and the complete language guide: titles,
  descriptions, syllabus, all 20 chapter bodies, tables, callouts, code-block labels, footer,
  copy buttons and accessibility labels. Language detection reuses the site's `i18n.js` browser /
  localStorage settings; switching synchronizes `<html lang/dir>`, title, meta description and
  OpenGraph metadata, with RTL layout for Arabic while code blocks and identifiers stay LTR.
  The Learn header language picker now matches the home page: it uses the official
  `@material/web` `md-outlined-select` with `md-select-option` children and the same M3E dynamic
  color/light-dark theme bootstrap, replacing the custom native select styles. Extended
  `tests/check_site.sh` to verify 19-language key parity, placeholder parity, template escaping and
  the M3E picker markup.
- **Website Sinter syntax highlighting and code completion (round 82)**: added dependency-free
  `site/sinter-syntax.js` with a Sinter lexer/highlighter (keywords, types, functions,
  annotations, strings/chars, numbers, comments, operators and punctuation) and completion engine.
  The Playground editor now uses a highlighted overlay with a keyboard/mouse completion popup for
  keywords, built-in types, locals/params, classes/functions, generic containers, lazy-loaded
  standard library symbols (174 std modules parsed from `std-sources.js`), `import` module paths,
  member access (type inference, class fields/methods, all std/user `ext fun` extensions, builtin
  container methods, call chains), `@` annotations and call parentheses; supports prefix filtering,
  Arrow/Enter/Tab/Escape navigation, Ctrl+Space and scroll/caret sync. Homepage and Learn static
  code blocks are highlighted automatically, and code editing stays LTR in RTL locales.
- **Website localization expansion (round 81)**: expanded the `site/i18n.js` UI from 7 to 19
  languages, adding complete 80-key dictionaries for 繁體中文, Português, Русский, Italiano,
  العربية (with RTL layout), हिन्दी, Türkçe, Tiếng Việt, ไทย, Bahasa Indonesia, Nederlands and
  Polski; improved `zh-TW`/`zh-Hant` and regional browser-language detection, synchronized page
  `lang`/`dir`/meta description/OpenGraph metadata, translated the Learn navigation, added Arabic
  RTL styles while keeping code blocks LTR, and updated `site/index.html`, `site/styles.css`,
  README and website documentation.
- **C++ scoping, unused-symbol quick fixes and macOS QEMU verification (round 80)**: `sinter-lsp`
  C/C++ indexing now understands nested namespaces, class/struct/union, enum class, access
  specifiers, simple inheritance bases, members/methods/constructors/destructors/static and nested
  types, and out-of-line definitions (`Foo::bar`/`Foo::Foo`/`Foo::~Foo`), resolving `Ns::Type`,
  `Class::method`, `obj.member`/`ptr->member` chains, `this->` and scoped enumerators; hover,
  definition/declaration/implementation, references, rename, symbols, semantic tokens, completion
  and signature help respect scopes, with object-vs-`::` member completion filtering by access.
  Added conservative `unused-variable`/`unused-parameter`/`unused-function`/`unused-global`/
  `unused-macro` diagnostics plus codeAction quick fixes removing declarations, parameters, macros
  or functions across C and C++; strict C cfront/csem diagnostics are skipped for C++ documents to
  avoid false positives. Extended `check_sinter_lsp.sh` with cross-file C++ scope, type hierarchy,
  member chain, completion filtering, signature help and five unused-symbol quick-fix groups.
  Prepared a local macOS Sequoia x86_64 QEMU image with OpenCore/OVMF and ran runtime smoke tests.
- **Complete clangd-style C LSP (round 79)**: `sinter-lsp` adds a token-level C index and type
  inference (functions/prototypes/definitions, params/locals, structs/unions/fields, anonymous and
  named typedefs, enums/enumerators, globals, macros, includes and doc comments; typedef/pointer/
  array/member-chain/deref/function-return inference), cross-document C workspace definition/
  declaration/references/rename/symbols/include links, context-aware member completion (`.`/`->`/
  chained receivers) and filtered include/local/param/symbol/type/enum/macro/keyword/builtin-typedef/
  function-snippet completion, full-signature hover (preserving `fun add` compatibility), definition/
  declaration/typeDefinition/implementation, scoped references/highlight/rename, nested-call and
  libc-builtin signatureHelp, nearest-name and missing-standard-include code actions, whole/range
  formatting, hierarchical document/workspace symbols, call/type hierarchy, full+range semanticTokens,
  folding/document links/selection ranges/inlay hints; C diagnostics and symbols integrate with
  workspace diagnostics/workspace symbols, and all C methods are routed from `initialize`/handle.
  Extended `check_sinter_lsp.sh` while preserving the existing Sinter/C regressions.
- **Transparent dlopen proxy for `.sinterlib` module-level globals (round 79)**: `exportedSinterlib`
  exports `pub var` globals with type validation. In dlopen mode headers emit
  `T* __sdl_g_<module>_<symbol>(void);` accessors and consumer code rewrites global reads,
  assignments/compound assignments, member access, address-of, `del` cleanup, move/string/value
  assignments and global initializers through `(*accessor())`; module C emits cached lazy `dlsym`
  pointers supporting integers/floats/bools, `str`/`bytes`, value structs, class pointers and
  `cstr`/`ptr`. Hand-written `.sinterlib` globals may use `@export("symbol")` for the real symbol,
  while link mode keeps direct `extern`. Directive parsing now only accepts comments starting with
  `// sinterlib`, preventing generated header prose from accidentally selecting link mode. Added
  the `dlopen_globals` regression covering shared-library global classes/structs/destructors,
  strings, bytes, global initializers and hand-written aliases.
- **LSP extension-function/function completion and `.sinterlib` runtime dlopen (round 78)**:
  `sinter-lsp` records extension receivers and `ext fun Recv.name(...)` signatures, and supports
  hover, definition/declaration, references, rename, diagnostics, semantic tokens, member
  completion (built-in types, generic instances, type-qualified and module completion with prefix
  filtering), argument-count overload resolution and multi-signature signatureHelp, callable
  snippet completion (`name(${1:param}, ...)`), precise call-hierarchy resolution filtering,
  `textDocument/declaration`, `textDocument/semanticTokens/range`, and `Recv.name` workspace-symbol
  queries. `.sinterlib` now defaults to runtime `dlopen`/`dlsym` (Windows
  `LoadLibraryA`/`GetProcAddress`): the C backend emits same-named wrappers for exported functions,
  class constructors/destructors/copies, structs, payload enums, methods, data helpers and
  `__to_str`/`__type_name`, lazily loaded on first use without `-l<lib>`, `BUILD_RPATH` or
  `DT_NEEDED`; directives `// sinterlib lib=<name>`, `dlopen=<path|soname>`/`path=`/`file=` tune
  candidates, and `// sinterlib link` restores link-time binding explicitly; load/symbol failures
  throw `E_DL_OPEN`/`E_DL_SYMBOL`. Added the `dlopenlib` regression (shared-library classes,
  methods, type names, missing library/symbol exceptions, no-link CMake assertions) and extended
  `check_sinter_lsp.sh` with extension/overload/completion coverage.
- **Exact per-type helper pruning, generic/array/enum RAII, exception cleanup stack and cross-module
  include pruning (round 76)**: `__to_str`/`__type_name`/`__equals`/`__hash`/`__compare` are tracked
  separately by real type usage, with generic function/class instances, `typeName` vs user
  `toString`/`eprintln`/interpolation, and `Box<T>.describe()` element text dispatch fixed;
  generic container clone/drop/free/alloc/grow/text/hash/cmp dispatch by element type. Arrays now
  support constructor parameters, default field initializers, constant enum string/array values and
  recursive nested-array copy/cleanup; enums support `~` destructors and `@copy`/`@move`/
  `@copy_assign` hooks with in-place assignment. A runtime cleanup stack registers every owning
  local destructor callback, giving same-function and cross-function exception unwinding plus
  `try`/`catch`/`finally` ownership for return/rethrow/catch-throw/catch-return and anonymous
  catches; throw ownership, catch-binding leaks, pending exception free when finally throws, and
  cross-function defer/errdefer are fixed. Ownership fixes cover `List.removeAt`/`takeAt`,
  `Vector.erase`, `LinkedList.grow`, `HashMap.rebuild`/`putRaw`, BTreeMap split/upKey/upVal,
  `Array.fill`/`copyOf`, SmallVec destructor, Map/raw transfers and `@sync` generic instance mutex
  init; raw-transfer argument temporaries, vararg temporaries, non-constant globals, interpolation
  of user `toString`/`typeName` primitive handling, union parameter diagnostics and exact explicit
  `std.*` include pruning are fixed; added `helper_exact`/`array_ctor_enum`/`enum_hooks`/
  `container_ownership`/`exceptions_advanced`/`global_init` regressions.
- **C++-style RAII overwrite assignment and per-type cleanup (round 75)**: string local/member/index
  assignment evaluates and clones the right-hand side before `sinter_string_assign` frees the old
  storage (same-data self-assignment safe); local and member assignment of value `struct`/`enum`
  builds a temporary copy before destroying the old value and dispatches `copyFrom`/`moveFrom`-style
  assignment hooks with self-assignment safety; owning reference-class fields copy/construct the new
  value via hooks or copy constructor then destroy the old one, while non-owning/borrowed reference
  fields keep raw pointer semantics; raw pointer indexes (`*T`) keep container-managed stores, and
  zero-initialized std container slots plus BTreeMap `upVal` cloning fix fixed-array/container alias
  UAFs; generic instance constructor fields clone strings under substituted types; added
  `raii_overwrite` regression.
- **Front-end pruning, fixed-array deep copy and runtime polish (round 74)**: `needText`/
  `needEquals` now track per-type usage with field/generic closure (unresolved data/derive/
  value/enum uses fall back conservatively to those categories), `hash`/`compare`/`equals`
  and both sides of `==`/`!=` participate; missing `__equals`/`__hash`/`__compare` cross-module
  prototypes are emitted; `scanLiveNode` tracks function params, locals and class context to
  fix `.toString()`/reflection-enum pruning. Fixed C arrays (`str[N]` and element arrays) are
  copied and cleaned element-wise in value types and class fields. `global_idx`/`cstruct_idx`/
  `spec_idx` hash indexes cut global/struct/specialization scans; `scanUsedNode` reuses the
  import list instead of allocating per member.
- **Runtime and formatting fixes**: generated `snt_out*`/`sinter_fmt_*` helpers are `static
  inline`; integer printing uses a manual decimal routine instead of `snprintf("%lld")`, and
  `snt_out_s_free` flushes; format helpers handle `snprintf` returning `<0` or `>=256` safely;
  interpolation with `total==0` returns an empty literal after freeing slots; `sinter_gen_sb_finish`
  transfers buffer ownership directly; local value-type assignment deep-copies/destroys old
  fields, and custom hooks skip `static` members.

- **Front-end DCE, helper pruning and cross-module header trimming (round 73)**: unreachable
  private functions, unused types/constructors/destructors/copies and `__to_str`/`__equals`
  helpers are no longer emitted; `pub`/`@export`, callbacks, operators and extension calls are
  kept as reachability roots. Module headers include only referenced non-`std` cross-module
  dependencies, `sinter_fwd.h` no longer duplicates function prototypes, and module `.c` files
  emit prototypes only for live static helpers. Generic instantiation lookup uses
  `inst_idx`/`fn_inst_idx` hash indexes; `needText`/`needDel`/`needEquals` gate helper emission.
- **Value-type and generic deep copy**: `struct` and payload `enum` types now get by-value
  `__copy` and pointer `_del` helpers that recursively copy/free `str`, `bytes`, nested value
  types, reference classes and containers; any generic class instance copies its substituted
  fields recursively; naturally named `copy`/`copyOf`/`clone`/`dup`, same-type constructors and
  assignment hooks work for value types too.
- **String locals and leak fixes**: local `str` values clone borrowed initializers and free at
  scope exit; reassignment evaluates the new value before freeing the old one; returns, `del`
  and `throw` transfer or clone ownership correctly; string fields are auto-freed only when no
  user destructor owns them; borrowed interpolation parts are cloned; `println`/`print` use
  `_s_free` helpers for fresh string results, fixing temporary-string leaks in container
  `toString()`/interpolation `__to_str` conversion paths.
- **Explicit ownership and overloading**: added `copy(x)` / `x.copy()` deep copies and
  `move(x)` / `move x` / `x.move()` ownership transfers (source is nulled); `del a, b`
  releases comma-separated objects; methods, operators, constructors of
  `struct`/`class`/`enum`, and free functions with user-defined parameter types resolve
  overloads by arity and parameter types.

- **Temporary rvalues and generic deep copy**: class temporary rvalues (constructor/function
  results, property and method receivers) are destroyed at the end of the full expression in
  reverse order; `copy` of `List`/`Vector`/`Array`/`Deque`/`Map`/`HashMap` deep-copies buffers
  and elements, cloning methods clone elements, and getters return caller-owned clones.
- **User copy/move hooks**: same-type copy constructors, `copy()`/`copyOf()`/`@copy` methods,
  `@move` move constructors and `move()`/`@move` methods, plus `copyFrom`/`moveFrom` and
  `@copy_assign`/`@move_assign` assignment hooks; built-in `copy`/`move` route through them.

- **Codegen readability and performance (round 72)**: modules only emit the print/interpolation/
  fmt/generic helpers they actually use and add section banners; control flow no longer emits
  nested braces and keeps `else if` chains; redundant outer parentheses in conditions, returns
  and expression statements are stripped; expression-bodied functions return directly without
  unreachable trailing returns.
- **Compiler front-end speedups**: program-wide analysis facts (collected declarations,
  cross-references, generic instantiations, ownership/borrow info) are computed once per
  compilation and shared by module headers/bodies via `adoptFacts`; duplicate-function checks,
  extension/operator lookup, semantic qualification and AST child access use indexes, zero-copy
  paths and a lazy flat child cache; short-circuit string temporaries evaluate lazily and are
  reset after free.
- **Strings and runtime**: single-allocation string interpolation with per-module TLS slot sizing;
  `from_bool` returns a literal; empty clones/construction are allocation-free; integer/float
  printing no longer malloc; `__to_str` uses `concat_own`; runtime `.c` includes its header instead
  of duplicating declarations.
- **Build and optimization flags**: `sinter compile -O` now emits the actual `-O` flag in its
  link command; warm `sinter build` prefers system `/usr/bin/cmake` (avoiding the slow wrapper),
  reducing warm builds from ~270ms to ~25ms; `--release`/`--opt` update the codegen optimization
  level after argument parsing.

#### Changed

- **Versions**: 1.3.0 → 1.4.0; standard library `std` 1.8.0 → 1.9.0; `std-lite` remains 0.1.0; docs, site and WASM updated.

#### Fixed

- **LSP container semantics**: under owning generic-container semantics the language server now uses raw element-slot access/transfer (`List.data`, `addRaw`, `putRaw`) for documents, symbols and parallel scan workspaces, fixing empty symbols/hover and scan crashes; the full `tests/check_sinter_lsp.sh` protocol acceptance passes.
- **RAII and ownership**: locals now destruct in reverse declaration order; owned fields
  are destroyed in reverse order after the destructor body (including user destructors);
  reassignment destroys the previous object; returning a borrowed local alias copies it;
  globals/fields/container reads stay borrowed and are no longer freed by stack frames.
- **Toolchain regressions fixed**: cross-module generic blank values call the zero-argument
  constructor declared in `sinter_fwd.h`; CMake targets are written back to their container
  after mutation, restoring `cmake-info` target properties.

#### Known limits

- On exception paths the runtime cleanup stack destroys locals before `catch`/`finally`; a `try` expression does not run its own `finally` when `catch` rethrows, and `defer` inside `try` referencing try-scope locals still reports `W_DEFER_EXC`.
- Non-constant global initializers rely on GCC/Clang `__attribute__((constructor))`; generic interface methods directly returning a primitive type parameter remain a documented backend gap.
- This round ran local tests only and did not re-run macOS/Metal, real Android device, aarch64 Windows or aarch64 Linux runtime verification.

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
