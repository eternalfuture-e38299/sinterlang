# Sinter 1.4.0 发布说明

> 版本：`1.4.0`
> 标准库：`std 1.9.0`、`std-lite 0.1.0`
> 发布日期：2026-12-19

Sinter 1.4.0 是 1.3.0 之后的功能与正确性大版本：覆盖编译器代码生成与资源生命周期、
标准库容器所有权、C/C++ 语言服务器、`.sinterlib` 运行时动态加载与全局变量代理、
19 语言官网（含 Playground 语法高亮/补全与多语言 Learn 页），并附带面向 AI 的速成 Skill。
编译器仍输出普通可读 C：没有 VM，没有 GC。

## 亮点

### 编译器正确性、RAII 与代码生成（第 72–76 轮）

- **精确逐类型辅助裁剪**：`__to_str`/`__type_name`/`__equals`/`__hash`/`__compare` 按真实使用类型裁剪，
  泛型函数/类实例、`typeName`、`toString`、`eprintln` 与字符串插值正确分派；泛型容器的
  clone/drop/free/alloc/grow/text/hash/compare 按元素类型分派，支持类、值结构体、枚举载荷与嵌套数组。
- **RAII 与资源覆盖**：字符串局部/成员/索引赋值先克隆右侧再释放旧值；值 `struct`/`enum`
  覆盖赋值先构造临时副本再析构旧值；类字段覆盖按钩子或拷贝构造释放旧值；数组支持构造参数、
  默认初始化与嵌套深拷贝/释放；枚举支持 `~` 析构与 `@copy`/`@move`/`@copy_assign` 钩子。
- **异常清理栈**：运行时清理栈登记所有局部变量析构回调，覆盖同函数/跨函数异常展开、
  `try`/`catch`/`finally` 正常返回、重抛、catch 抛出/返回与匿名 catch；修复 pending 异常释放、
  catch 绑定泄漏与跨函数 `defer`/`errdefer`。
- **std 容器与运行时修复**：修复 `List.removeAt`/`takeAt`、`Vector.erase`、`LinkedList.grow`、
  `HashMap.rebuild`/`putRaw`、`BTreeMap` split/upKey/upVal、`Array.fill`/`copyOf`、`SmallVec` 析构、
  `Map`/raw 转移及 `@sync` 泛型实例互斥锁初始化；泛型容器深拷贝、右值析构与用户 copy/move 钩子贯穿普通路径。
- **代码生成质量**：生成 C 更可读、减少冗余辅助函数，保持各模块独立 `.c/.h` 输出；
  未使用新语法时保持生成 C 一致（stage2/stage3 字节一致由自举门禁验证）。

### `.sinterlib` 运行时 dlopen 与全局变量透明代理（第 78–79 轮）

- `.sinterlib` 默认改为运行时 `dlopen`/`dlsym`（Windows `LoadLibraryA`/`GetProcAddress`）：
  C 后端为导出函数、类构造/析构/拷贝、结构体、载荷枚举、方法、data 辅助与 `__to_str`/
  `__type_name` 生成 wrapper，按首次调用惰性加载，不再自动添加 `-l<lib>`、`BUILD_RPATH` 或 `DT_NEEDED`。
- 支持 `// sinterlib lib=<名字>`、`dlopen=<path|soname>`/`path=`/`file=` 候选覆盖及
  `// sinterlib link` 显式恢复链接模式；加载/符号失败分别抛 `E_DL_OPEN` / `E_DL_SYMBOL`。
- `exportedSinterlib` 导出 `pub var` 全局变量并校验类型；dlopen 模式下通过访问器
  `T* __sdl_g_<module>_<symbol>(void)` 透明代理读取、赋值/复合赋值、成员访问、取地址、`del`、
  move/字符串/值结构体赋值与全局初始化；手写 `.sinterlib` 可用 `@export("symbol")` 指定符号名。
- 新增 `dlopenlib`、`dlopen_globals` 回归测试（共享库类/方法/类型名/全局类/字符串/bytes/析构/
  全局初始化/缺库/缺符号异常与无链接 CMake 断言）。

### Sinter LSP 与 C/C++ clangd 风格支持（第 78–80 轮）

- **扩展函数/重载**：`ext fun` 记录接收者与 `ext fun Recv.name(...)`，支持声明/调用 hover、
  definition/declaration、references、rename、诊断、语义高亮、成员补全（内建类型、泛型实例、
  类型限定、模块补全、前缀过滤）、按参数个数的重载解析、多签名 signatureHelp、函数调用 snippet、
  call hierarchy 过滤、`workspace/symbol` 的 `Recv.name` 查询与 `textDocument/semanticTokens/range`。
- **C 语言 clangd 风格 LSP**：token 级 C 索引与类型推断（函数/原型/定义、参数/局部、struct/union/
  字段、匿名与命名 typedef、enum/enumerator、全局、宏、include 与文档注释），支持跨文档工作区
  定义/声明/引用/重命名/符号、上下文感知成员补全（`.`/`->`/链式）、include/本地/参数/符号/类型/
  宏/关键字/libc typedef/函数 snippet 补全、完整签名 hover、definition/declaration/typeDefinition/
  implementation、scoped references/highlight/rename、嵌套调用与 libc 签名帮助、未知成员/变量/
  函数/类型最近名称与缺失标准头 include codeAction、整文件/范围格式化、层级文档/工作区符号、
  call/type hierarchy、full+range semanticTokens、folding/documentLink/selectionRange/inlayHint。
- **C++ 作用域与快速修复**：支持嵌套 namespace、class/struct/union、enum class、访问控制、继承、
  成员/构造/析构/静态/嵌套类型、类外定义（`Foo::bar`/`Foo::Foo`/`Foo::~Foo`），解析
  `Ns::Type`、`Class::method`、`obj.member`/`ptr->member` 链、`this->` 与限定枚举值；
  hover/定义/声明/实现/引用/重命名/符号/语义高亮/补全/签名帮助均按作用域工作，成员补全区分
  对象与 `::` 并过滤访问级别；新增 `unused-variable`/`unused-parameter`/`unused-function`/
  `unused-global`/`unused-macro` 诊断与删除声明/参数/宏/函数的 codeAction 快速修复；C++ 文档跳过
  cfront/csem 严格 C 诊断避免误报。
- LSP `serverInfo.version` 输出 `1.4.0`，`sinter-lsp --self-test` 与协议测试均通过。

### 官方网站 19 语言与 Learn 页本地化（第 81–83 轮）

- `site/i18n.js` 从 7 种扩展到 19 种界面语言（English、简体中文、繁體中文、日本語、한국어、Deutsch、
  Français、Español、Português、Русский、Italiano、العربية、हिन्दी、Türkçe、Tiếng Việt、ไทย、
  Bahasa Indonesia、Nederlands、Polski，每种 80 个键），支持 `zh-TW`/`zh-Hant`/`pt-BR` 与浏览器语言
  自动检测、手动切换、`lang`/`dir`/title/meta description/OG 同步与阿拉伯语 RTL 布局。
- **Sinter 语法高亮与代码补全**：新增无依赖 `site/sinter-syntax.js`（词法/高亮器、文档与 std 索引、
  补全引擎）与 `site/sinter-highlight.js`；Playground 编辑器替换为高亮覆盖层 + 可键盘/鼠标操作的
  补全弹窗；支持关键字、类型、局部变量/参数、声明、标准库（懒加载 `std-sources.js` 建立 174 个
  模块索引）、`import` 路径、成员访问与 `ext fun`、内建容器方法、`@` 注解、括号补全、Ctrl+Space、
  上下键/Enter/Tab/Escape、滚动与光标同步；主页与 Learn 静态代码块自动高亮。
- **Learn 页面全语言支持**：新增 `site/learn/locales/*.js`（19 种语言，每种 388 个键，含课程与
  元数据）、`learn-templates.js`（带内联代码/链接槽位的模板）、`learn-i18n.js` 与 `learn.js`；
  Learn 首页与完整语言指南的全部正文、侧栏目录、代码块标签、复制按钮和 meta 均随语言切换；
  语言选择框升级为与主页一致的 Material 3 Expressive `md-outlined-select`；代码编辑器与代码块
  在 RTL 下保持 LTR。

### 文档、发布产物与 AI Skill（第 84 轮）

- 新增 [`docs/AI_SKILL.md`](AI_SKILL.md)：面向 AI 的 Sinter 速成指南，覆盖心智模型、语法速查、
  所有权/RAII、错误处理、C 互操作、std 模块地图、CLI、四套测试门禁、平台验证边界与高频避坑。
- 新增项目内 OpenCode skill：`.opencode/skills/sinter/SKILL.md`，可在 OpenCode 中按 skill 触发。
- 同步 `docs/AI_PROMPT.md`、`docs/SELFHOST.md`、`README.md` 文档索引与测试计数，并将
  `CHANGELOG.md` 的 Unreleased 条目合并进 1.4.0（中英文）。
- 使用两阶段自举的最新 1.4.0 编译器重建站点 WASM/标准库源码镜像，并构建 13 个平台发布包。
- 修复 `compiler` 模块缺少显式 `import std.text` 及自由函数 `trim(...)` 依赖外部模块的问题，
  改用标准 `str.trim()` 扩展方法，使 `src/wasm` 独立入口可用最新编译器正常生成 WASM。

## 安装

```sh
sh install.sh

export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.9.0"

sinter --version        # sinter 1.4.0
sinter-lsp --version    # 1.4.0
sinterd --self-test     # 21 passed
```

安装器会安装 `std` 与 `std-lite` 全部包，并保留 `// @lite`、SPDX 与版权注释。

## 发布产物

`tool/build_release.sh` 使用最新自举 `/tmp/opencode/bin/sinter`（`sinter 1.4.0`）构建，每个 zip 包含
`sinter`、`sinterd`、`sinter-lsp`、`README.txt`、`LICENSE`、`VERSION`、`install.sh` 与完整 `packages/`：

| 产物 | 说明 |
| --- | --- |
| `build/linux.x64.zip` / `linux.x86.zip` / `linux.arm64.zip` / `linux.arm.zip` | Linux glibc x86_64 / i686 / aarch64 / armv7 |
| `build/windows.x64.zip` / `windows.x86.zip` / `windows.arm64.zip` | Windows x86_64 / i686 / aarch64（GNU） |
| `build/macos.x86.zip` / `macos.arm64.zip` | macOS x86_64 / aarch64 |
| `build/android.arm64.zip` / `android.arm.zip` / `android.x64.zip` / `android.x86.zip` | Android API 24 arm64-v8a / armeabi-v7a / x86_64 / x86 |
| `build/SHA256SUMS` | 13 个发布包 SHA-256 校验和 |
| `site/wasm/sinter_wasm.wasm` | Playground 使用的 WebAssembly 编译器 |
| `site/std-sources.js` | 站点补全与 Playground 使用的标准库源码镜像 |

### SHA-256 校验和

| 产物 | SHA-256 |
| --- | --- |
| `android.arm64.zip` | `3eba47bb410a73c2eddf5dd5522aa9de1b17554868a115daa8a2ed0a27f70442` |
| `android.arm.zip` | `b1dc7613387de534282c7fc4349afda0c38027d92adf237c749c23953b0ae18e` |
| `android.x64.zip` | `7f1f9fddf393e3c040a2aef76de17e8c41478106f4512b1cfbc69928dfa28e2a` |
| `android.x86.zip` | `e9c3181b86d1d2373d53e6a56d22ac3e971e9707e4d6b5b2bf5f4a5b1b0f5e72` |
| `linux.arm64.zip` | `7f5daeca25815e1c3dde4c173c8f18723f1c9ac1dc556f3cfe3b5525726ca124` |
| `linux.arm.zip` | `ed1d44c1ff029067fa2d595d278850dcfbedf859bae020d7bed4a7d829c54ca2` |
| `linux.x64.zip` | `809144fe7c7778bd200579adf7591efaf26d6b7043ba7044614f15f9e1b6cf28` |
| `linux.x86.zip` | `d371c0ad9eca1828cc7f5d86c1006ab4f1f928c196a8f07ffc31d6077df28f3f` |
| `macos.arm64.zip` | `a63fd1787fda0924221d501d0820c95ee5f19ea1a1d4ad1245c103aa3eb88c27` |
| `macos.x86.zip` | `0f286395632a7b583e623dc72758536ecda8403044a9beb68eb6324856ba7cc8` |
| `windows.arm64.zip` | `87008cd419ccc0d0e962b02139e47252db00df034eb0570cacf6a8801e5dabfa` |
| `windows.x64.zip` | `976945d96b88c4ce6cef457201462ddf867552181b87a98ca241c0d98a2cfc28` |
| `windows.x86.zip` | `000beb572c2171170bf24d6bb4a87842935825d8b1b9b21597b53a40ee43a7fa` |

> `build/SHA256SUMS` 与上表一致；发布包位于被 `.gitignore` 忽略的 `build/` 目录，不随源码提交；由维护者上传到 Release。

## 验证

本轮使用两阶段自举的最新编译器 `/tmp/opencode/bin/sinter`（`sinter 1.4.0`）实测：

- `tests/check.sh`：**260 通过 / 0 失败**（日志 `/tmp/opencode/release_check2.log`）
- `tests/check_sinter.sh`：**21 通过 / 0 失败**，含 stage2/stage3 生成 C/H 逐字节一致、
  stage2 编译运行 fib、自举构建 sinter/sinter-lsp/sinterd、fmt、ccheck、cmake-info、strict、
  cmake-import、std-lite、std.image、sinterd self-test、LSP smoke（日志 `/tmp/opencode/release_selfhost2.log`）
- `tests/check_sinter_lsp.sh`（含 `serverInfo.version == "1.4.0"`）：`sinter-lsp ok`
  （日志 `/tmp/opencode/release_lsp2.log`）
- `tests/check_site.sh`：`site ok: 19 languages, syntax highlighting, completion and localized Learn pages`
- `git diff --check`：通过
- 站点浏览器冒烟（OpenCode 内置 Chromium）：19 语言 Learn 首页/指南切换、RTL、代码块 LTR、
  M3E 语言下拉、Playground 高亮/补全/编译均通过，无 console 错误。

### 平台验证状态（区分本轮与历史验证）

- **本轮实测**：仅宿主 Linux x86_64 完整门禁、13 个平台交叉编译产物构建与打包校验。
- **此前轮次已记录验证（本轮未重跑）**：
  - Windows x86_64：Wine 11.22 下 `tests/check_windows.sh` 通过，含 Win32 DLL / 全局 dlopen 冒烟。
  - Android arm64-v8a：真机 `3514314146003ED`（Android 12 / API 31）
    `tools/android/device_smoke/run.sh` 状态 `ok`；另有 API24 x86_64 模拟器验证。
  - macOS x86_64：QEMU TCG（macOS Sequoia 15.7.7 镜像）SSH 冒烟跑通交叉构建的 `sinter 1.4.0`、
    `sinter-lsp 1.4.0 --self-test`、`sinterd 1.4.0` 21 项自检、`sinter check`、`sinter fmt`。
- **未验证/勿宣称**：macOS aarch64 运行时、macOS Metal 渲染、Windows ARM64 运行时、Linux arm/arm64
  真机运行时；它们仅有交叉编译产物或未测。

## 已知边界

- 异常路径上运行时清理栈先析构局部变量，再执行 `catch`/`finally`；`try` 表达式在 `catch`
  重新抛出时不执行自身的 `finally`；`try` 内引用该作用域局部变量的 `defer` 仍报 `W_DEFER_EXC`。
- 非恒定全局变量初始化依赖 GCC/Clang 的 `__attribute__((constructor))`；泛型接口方法直接返回
  原始类型参数仍为已记录的后端缺口。
- 完整跨版本 ABI 兼容仍受“字段/方法/枚举只追加”规则约束；破坏顺序会改变布局。
- LSP/补全为语法索引级分析，不等同完整类型检查器（站点补全不解析复杂泛型实参替换、闭包返回
  类型、条件编译分支语义）；站点 Learn 中文等 18 种语言译文由 AI 生成，尚未经过人工母语审校。
- 仅实测 Chromium 浏览器；Firefox/Safari 未测。
