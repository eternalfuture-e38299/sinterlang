# Sinter AI 速成 Skill

> 目标：让 AI 在最短时间内掌握 Sinter 的心智模型、可编译写法、资源所有权规则、工程命令与验证流程，并能独立完成读写代码、修编译器/标准库、跑回归。
> 权威细节仍以 `docs/LANGUAGE.md`、`docs/EXTENSIONS.md`、`docs/STD.md`、`docs/SELFHOST_PACKAGES.md` 为准；本文件是面向 AI 的操作摘要与避坑清单。

## 0. 30 秒心智模型

- Sinter 是一门**静态类型、无 GC、编译到可读 C** 的系统/应用语言：`.sinter` → `sinter_<module>.c/.h + sinter_runtime.c` → clang/gcc/CMake/Zig 原生可执行文件、静态库、共享库或 C 头文件。
- 没有虚拟机、没有托管运行时；`sinter` 一个二进制同时是编译器与包管理器（没有单独的 `sinterc`）。
- 编译器、格式化器、LSP（`sinter-lsp`）、守护进程（`sinterd`）本身都用 Sinter 自举编写。
- 语义接近“带 RAII/所有权、泛型单态化、扩展函数、Java 风格注解、C 互操作”的现代静态语言；用 `module` / `import` 组织代码。
- 改代码前先看 `docs/EXTENSIONS.md` 的三态表：**已生效 / 语义受限 / 仅解析后报错或警告**，不要把未实现语法写进示例。

## 1. 项目结构与常用入口

- `src/sinter/`：编译器 + 包管理器 + `fmt` / `check` / `emit-c` / `build` 等子命令。
- `src/sinterd/`：常驻守护进程（JSON-line 请求；`--self-test` 覆盖 21 项）。
- `src/sinter-lsp/`：stdio LSP，支持 Sinter 与 C/C++（作用域索引、补全、跳转、重命名、诊断、语义高亮、快速修复、签名帮助等）；官方前端在 `vscode-plugin/`、`kate-plugin/`、`clion-plugin/`。
- `packages/std/`：标准库（`std` 包，版本 `1.9.0`，源码在 `packages/std/src`）；`std` 只带极简 prelude，更多模块需显式 `import`。
- `packages/std-lite/`：无堆/无线程/无文件系统/无浮点/无异常/RTTI 的嵌入式子集包（`0.1.0`，源文件开头 `// @lite`）。
- `examples/`：`01_values` … `08_stdlib`、`collections`、`hello`、`extensions` 等可运行示例。
- `tests/`：`check.sh`（260 项端到端/用例）、`check_sinter.sh`（21 项自举与工具链）、`check_sinter_lsp.sh`、`check_site.sh`、`cases/<name>/`。
- `site/`：纯静态官网（19 种语言、Playground WASM、语法高亮与补全、多语言 Learn 页），无前端构建步骤。
- `docs/`：语言、扩展注解、标准库、平台、LSP、自举包与发布说明。

## 2. 最小可运行程序

```sinter
module hello
import std
import std.string

fun main(): void {
    println("hello, sinter")
    println("sqrt(16) = ${sqrt(16.0)}")
    println("upper = ${"sinter".uppercase()}")
}
```

- 文件名通常 `src/main.sinter`，模块名与 `module` 后声明的名字一致（如 `module hello`）。
- `println` 等基础来自 prelude；字符串扩展、容器、数学等必须显式 import 对应 std 模块。
- 函数表达式体可写 `fun add(a: i64, b: i64): i64 => a + b`；语句体用 `ret expr` 或 `return`。

## 3. 语法速查

### 3.1 模块、导入与包

```sinter
module demo
import std
import std.string
import std.list
import std.hashmap
// 包依赖写在 sinter.toml 的 [dependencies]，源码中用 import 引入模块。
```

- `import std` 只提供基础 prelude；`List`、`HashMap`、字符串扩展、数学函数等分别来自 `std.list`、`std.hashmap`、`std.string`、`std.math` 等。
- 也支持 `use path as Alias` / `use path.{A, B}` 等包/符号引入写法（见 `docs/LANGUAGE.md`）。
- 项目清单 `sinter.toml`：

```toml
[package]
name = "myapp"
version = "0.1.0"
entry = "src/main.sinter"
artifact = "exe"        # exe | static | shared | header

[dependencies]
std = { version = "1.9.0", source = "path:../../packages/std" }
```

### 3.2 变量与类型

- `val` 只读绑定、`var` 可变绑定；局部变量尽量显式标类型，如 `val n: i64 = 7`。
- 标量：`i8/i16/i32/i64/i128`、`u8/u16/u32/u64/u128`、`f32/f64`、`bool`、`char`。
- 文本/缓冲区：`str`（不可变字符串）、`bytes`（可变二进制缓冲区；`.data` / `.len`、`toBytes()`、`bytes.toString("utf8")`、切片；`str` 与 `bytes` 不隐式互转）。
- 复合：固定数组 `T[N]`、指针 `*T`、引用 `T&`、可空 `T?`、函数类型 `(A, B) -> R`。
- 类型转换用 `as`（如 `v as f64`）；字面量支持十进制/十六进制/二进制/八进制、`_` 分隔与类型后缀。
- 字符串插值 `${expr}`，格式化字符串 `f"x=${x:6.2f}"` / `fmt"..."`（底层 `snprintf`）。

### 3.3 控制流

```sinter
if (n > 0) { ... } else { ... }

while (i < 5) { i = i + 1 }

for (x in 0..5) { ... }          // 闭区间 0..5，含 5
for (x in 0..<5) { ... }         // 半开区间（视文档/扩展表确认当前支持范围）

when (color) {
    Color.Red => { ... }
    else => { ... }
}

match (p) {
    Point(x, y) if x > 0 && y > 0 => { ret "first quadrant" }
    _ => { ret "origin" }
}

outer: for (row in 0..3) {
    for (col in 0..3) {
        if row == 1 && col == 1 { continue outer }
        if row == 2 { break outer }
    }
}
```

- 支持 `break`/`continue` 与标签；也支持 `if`/`when`/`try` 表达式、三元 `?:`、`??`/`??=`、`..`/`..<`/`..=` 区间。
- 不要写未实现的 `break value`（会触发 `E_NOT_IMPLEMENTED`）。

### 3.4 函数、默认参数、可变参数、重载与 lambda

```sinter
fun add(a: i64, b: i64 = 10): i64 => a + b

fun sumAll(xs: i64...): i64 {
    var total: i64 = 0
    // 可变参数个数在函数内可用 xs__n 读取（按编译器实际约定）。
    ret total
}

fun twice(x: i64): i64 => x * 2
// 标量同名的重载写法：fun twice[twice_i64](x: i64): i64 => ...
```

- 默认参数/命名参数可按任意顺序传入，例如 `Counter(name = "lazy")`。
- lambda：`fun (n: i64): i64 => n + 1`；带尾随 lambda 的调用（Compose 风格）示例见 `examples/trailing_lambda`。
- 函数引用用 `::fn` 或 `Type::member`。

### 3.5 类、数据类、结构体、枚举、接口与属性

```sinter
class Counter {
    var value: i64
    var label: str

    Counter(start: i64 = 0, name: str = "unnamed") {
        self.value = start
        self.label = name
    }

    fun inc(): void { self.value = self.value + 1 }
    fun get(): i64 => self.value
}

data class Point(val x: i64, val y: i64)
// 自动生成 toString / equals / copy / copyWith / componentN

class Resource(val name: str) {
    ~Resource() { println("dtor " + self.name) }
}

enum Color { Red, Green, Blue }
```

- `struct` 用于值语义结构；当前实现仍有少数边界，写库代码前参考 `docs/LANGUAGE.md` / `docs/EXTENSIONS.md`。
- 字段访问器：`var stored: i64 get() = field + 1 set(value) { ... }`。
- 可见性：`pub` / `priv` 块、`priv module`。
- 接口：`interface Shape { fun area(): f64 }`，支持继承/vtable。
- 析构：`~Type()` 在作用域结束时自动执行；`del x` 提前释放。

### 3.6 泛型与特化

```sinter
fun id<T>(v: T): T => v

class Box<T>(val value: T) {
    fun get(): T => self.value
}

specialize class Box<i64>(...) { ... }

fun main(): void {
    println(id<i64>(7))
    println(id("hi"))
    val bi = Box<i64>(7)
    val bs = Box<str>("hello")
}
```

- 泛型在语义分析前单态化，零装箱、无运行时开销。
- 泛型接口返回裸类型参数等仍有已知限制，写复杂泛型前先看 `docs/LANGUAGE.md` 的“当前边界”。

### 3.7 扩展函数与运算符重载

```sinter
ext fun i64.double[double_i64](): i64 => self * 2
ext fun str.shout(): str => self + "!"

class Vec {
    // operator fun plus(o: Vec): Vec => ...
}
```

- 扩展函数用 `self` 指代接收者；调用如 `5.double()`、`"hi".uppercase()`。
- 运算符重载通过 `operator fun plus/minus/...` 实现（详见 `docs/LANGUAGE.md`）。
- 注意：**扩展属性**、委托属性等当前仅解析不支持，不能依赖。

### 3.8 错误处理、RAII、所有权

```sinter
class Resource(val name: str) {
    ~Resource() { println("release " + self.name) }
}

fun work(): void {
    val r = Resource("file")
    defer println("cleanup")
    errdefer println("rollback on error")

    try {
        if (something) { throw "boom" }
    } catch (e: str) {
        println("caught: " + e)
    } finally {
        println("finally")
    }
}
```

- 异常语法：`throw`、`try/catch/finally`；实际测试中常用 `str` 异常，也可用 `RuntimeException` 等（以 `docs/LANGUAGE.md` 为准）。
- `defer` / `errdefer` 按 LIFO 执行，先于自动析构；异常展开时注册所有局部变量析构回调。
- 所有权操作：`copy(x)` / `x.copy()` 深复制、`move(x)` / `move x` / `x.move()` 转移（源置空）、`@borrow` 非拥有字段。
- 容器（`List`、`Map`、`HashMap`、`Array`、`Box` 等）会按元素类型克隆/释放元素；`clone`/`drop`/`free`/`alloc`/`grow`/`text`/`hash`/`cmp` 按类型特化分派。
- 自定义钩子：拷贝构造 `C(other: C)` / `@copy`、`copy()` / `copyOf()`、`@move`、`copyFrom` / `moveFrom`、`@copy_assign` / `@move_assign`、`@no_raii`。
- 生命周期陷阱：局部对象指针逃逸、重复 `del`、临时对象在完整表达式结束后销毁——需要延长生命周期时用 `move` 或显式变量。

### 3.9 契约、注解与编译期

- 契约：`@pre(cond)`、`@post(result: T => expr)`、`@invariant(cond)`、`@deprecated("msg")` + `@allow_deprecated { ... }`。
- 代码生成/ABI：`@inline`、`@noinline`、`@must_use`、`@unroll(N)`、`@simd`、`@simd_require("avx2")`、`@packed`、`@align(N)`、`@export("symbol")`、`@link_name`、`@section`、`@used`、`@weak`、`@constructor`、`@destructor`、`@threadlocal`、`@atomic`。
- 内存/并发：`@stack`（局部 alloca，禁止逃逸）、`@arena` / `@arena("frame") { ... }`（区域分配，禁止逃逸/手动 del）、`@sync` 类（方法加锁，检查重入/await）或字段/局部（原子）。
- 编译期：`@cfg(feature=..., target_os=..., arch=..., target_api=...)`、`@static_assert(expr, "msg")`、`@compile_error("msg")`、`@ct_only`、`@rt_only`、`@comptime`（当前只警告 `W_COMPTIME_RUNTIME`）；`if::compilation` / `if::not::compilation` / `when::compilation` / `while::compilation` + `emit` 做条件编译/代码发射。
- `@tailcall`：仅同函数尾调用；误用产生 `E_TAILCALL_SITE` 等诊断。
- **未实现/受限语法**（见 `docs/EXTENSIONS.md`）：`inline fun`、`break value`、委托属性、扩展属性、联合类型、`@p`/`addrOf`/`ptrOf`/`ptrAdd`/`ptrSub`/`ptrDiff` 指针糖、`?->`、`span<T>`、`@nosync/@bounds/@no_bounds/@check/@reflect/@no_reflect` 等。遇到解析支持但未落地的语法，编译器应给 `E_NOT_IMPLEMENTED` 或 `W_IGNORED`，不要静默接受。

## 4. C 互操作与共享库

```sinter
module cinterop
import std

embed C header {
    #include <math.h>
}

embed C {
    static double c_sqrt(double x) { return sqrt(x); }
}

bind C fun c_sqrt(x: f64): f64

fun main(): void {
    println(c_sqrt(2.0))
}
```

- `embed C header { ... }` 注入 C 头文件；`embed C { ... }` 注入 C 实现；`bind C fun/struct` 绑定签名。
- `.sinterlib` 是“只有声明”的共享库模块：`// sinterlib lib=demo`，`bind C fun name[c_symbol](...)`；调用方需要库文件。
- ABI 边界：共享库导出 `pub` 类型/函数/`pub var` 全局（dlopen 模式经访问器代理，支持整数/浮点/布尔/`str`/`bytes`/值结构体/类指针/`cstr`/`ptr`）。泛型不能跨共享库 ABI（`E_EXPORT_GENERIC`），`async` 函数不能导出。
- `.sinterlib` 默认运行时 `dlopen`/`dlsym`（Windows `LoadLibraryA`/`GetProcAddress`），按首次调用惰性加载；可写 `// sinterlib dlopen=.../path=.../file=...` 候选路径，`// sinterlib link` 恢复链接模式；失败抛 `E_DL_OPEN` / `E_DL_SYMBOL`。
- `@export("symbol")` 可指定真实导出符号名。

## 5. 标准库地图（按需显式 import）

- 核心/通用：`std.core`、`std.string`、`std.math`、`std.text`、`std.arrays`、`std.option` / `std.result`、`std.debug`、`std.binary`。
- 容器：`std.box`（`Box<T>`）、`std.pair`（`Pair<A,B>`）、`std.list`（`List<T>`）、`std.map`（`Map<K,V>` 有序二分）、`std.hashmap`（`HashMap<K,V>` 开放寻址）、`std.arrays`（`Array<T>` + `arrayOf<T>(...)`）、`std.vector`、`std.algorithm`、`std.collections.*`。
- 系统/I/O：`std.file`、`std.filesystem`、`std.path`、`std.io`、`std.process`、`std.env`、`std.sys`、`std.thread`、`std.async`、`std.time`、`std.dl`、`std.platform`。
- 数据/格式：`std.json`、`std.toml`、`std.zip`、`std.binary`、`std.codec.*`、`std.archive.*`、`std.random`。
- 网络/安全：`std.net.*`、`std.crypto.*`、`std.aes`、`std.md5`。
- 多媒体/其他：`std.audio`、`std.image`、`std.simd`、`std.fs.*`、`std.iter.*`、`std.test.*`。
- 常用方法：`List` 的 `add/get/set/size/contains/indexOf/removeAt/removeLast/addAt/last/clear`；`HashMap` 的 `put/get/getOr/containsKey/remove`；`Map` 的 `put/get/getOr/keyAt/size/remove/containsKey`；`Array` 的 `sort/reverse/contains/indexOf/sum/copyOf/fill/toString`；`str` 扩展有 `uppercase/lowercase/trim/contains/substring/indexOf/length/toInt/toFloat/split/replace/startsWith/endsWith` 等。
- `std-lite`：独立嵌入式包，`// @lite` 标记检查；禁止堆、线程、文件系统、浮点、异常、RTTI，违反报 `E_LITE_VIOLATION`/`E_LITE_MIX`；ROM 预算可用 `packages/std-lite/rom_report.sh` 检查。

## 6. 命令行与构建

```sh
# 新项目/构建/运行
sinter init myapp
sinter build
sinter build --run
sinter build --release --opt z -j8
sinter build --debug
sinter build --run --cstd

# 检查/生成/调试
sinter check
sinter compile src/main.sinter
sinter emit-c out/
sinter emit-cmake out/
sinter fmt src/
sinter ccheck
sinter cmake-info
sinter tree
sinter clean

# 交叉编译（需要 zig 或 NDK 工具链；目标三元组示例）
SINTER_TARGET=x86_64-windows-gnu SINTER_ZIG=/usr/bin/zig sinter build -j8
SINTER_TARGET=aarch64-linux-android24 sinter build -j8

# 守护进程 / LSP
sinterd --self-test
sinter-lsp --version
sinter-lsp --self-test
```

- 常用环境变量：`SINTER_TARGET`、`SINTER_ZIG`、`SINTER_CC`/`CC`、`SINTER_CMAKE`、`SINTER_BUILD_DIR`、`SINTER_HOME`、`SINTER_OPT`、`SINTER_JOBS`、`SINTER_CSTD`、`SINTER_VERSION`。
- 产物输出位置默认在项目 `build/`；CMake 输出须保持可移植、无绝对路径。
- `sinter check` 走编译器语义/语法检查；诊断文本与退出码约定以现有测试为准。
- 增量/缓存：修改编译器后先重新自举并跑 `tests/check.sh`，确保未使用新语法时生成的 C 保持一致。

## 7. 开发/修改代码后的验证清单

```sh
# 1) 两阶段自举最新编译器（仓库内已有可用的 stage0 时）
BOOT=$PWD/src/sinter/build/cmake/sinter OUT=/tmp/opencode/bin/sinter sh tool/rebuild.sh

# 2) 主回归（当前 260 项）
CC=clang SINTER_TEST_JOBS=8 sh tests/check.sh /tmp/opencode/bin/sinter

# 3) 自举与工具链（当前 21 项；含 stage0→stage1→stage2、生成 C 一致性）
CC=clang sh tests/check_sinter.sh /tmp/opencode/bin/sinter

# 4) LSP 协议回归
CC=clang sh tests/check_sinter_lsp.sh /tmp/opencode/bin/sinter

# 5) 站点回归（无浏览器依赖的 Node 校验）
sh tests/check_site.sh

# 6) diff 清洁检查
git diff --check
```

- 改编译器语义/语法：必须带最小复现 + 回归用例，按 `tests/cases/<name>/` 约定放 `expect.txt` / `expect_error.txt` / `expect_warn.txt` / `assert_gen.txt`；同时更新 `docs/EXTENSIONS.md` 的三态表、`docs/LANGUAGE.md`。
- 不要把“仅解析”的语法写成示例；现有测试会检查预期错误/警告，不能用跳过测试来“修绿”。
- 自举时 `tool/rebuild.sh` 会临时处理 `packages/std/src/std.sinter` 的 i128 println 重载兼容问题，脚本结束会恢复原文件，勿手工改动该临时状态。
- 发布构建：`SINTER=/tmp/opencode/bin/sinter SINTER_JOBS=8 sh tool/build_release.sh` 生成 13 个平台 zip 到 `build/`；WASM/站点标准库源码用 `SINTER_BIN=/tmp/opencode/bin/sinter sh tool/build_wasm.sh` 重建。

## 8. 平台验证现状（写文档/宣称前必须区分“已验证”与“仅交叉编译”）

- Host Linux x86_64：完整门禁（见上）。
- Windows x86_64：Wine 11.22 下 `tests/check_windows.sh` 通过，含 Win32 DLL / 全局 dlopen 冒烟（历史轮次验证）。
- Android arm64-v8a：真机 `3514314146003ED`（Android 12 / API 31）`tools/android/device_smoke/run.sh` 状态 ok；API24 x86_64 模拟器另有验证。
- macOS x86_64：QEMU TCG（Sequoia 15.7.7 镜像）SSH 冒烟跑通交叉构建的 `sinter`、`sinter-lsp --self-test`、`sinterd --self-test`、`sinter check/fmt`；KVM 因宿主 CPU 缺 AVX2 启动 panic。
- 未验证/勿宣称：macOS aarch64 运行时、macOS Metal 渲染、Windows ARM64 运行时、Linux arm/arm64 真机运行时、Android x86/x86_64 真机；它们仅有交叉编译验证或未测。

## 9. 高频避坑清单

1. **忘记 import**：`List`/`Map`/`HashMap`/`arrayOf`/字符串扩展都不在 `import std` prelude，缺 import 会报未定义符号。
2. **区间边界**：`a..b` 是闭区间（含 b）；不要把 `0..<n` 与 `0..n` 混用。
3. **资源提前释放**：`del x` 后再用/重复 `del` 会报错；临时对象在完整表达式结束后销毁，保存指针前先 `move` 到局部变量。
4. **异常值类型**：`catch (e: str)` 只捕获字符串异常；抛其他类型要与 catch 类型匹配。
5. **扩展函数接收者**：`ext fun T.name()` 内用 `self`；给标量做扩展重载时可用 `[name_i64]` 后缀避免冲突。
6. **C 互操作**：`bind C` 签名必须与 C ABI 匹配；共享库是 `.sinterlib` + 声明模块，泛型/async 不能跨库；dlopen 找不到库/符号分别抛 `E_DL_OPEN`/`E_DL_SYMBOL`。
7. **注解未实现**：不要用 `@nosync`/`@bounds`/`@reflect` 等仅被解析后忽略的注解来“实现功能”；`@comptime` 目前是警告。
8. **泛型/接口限制**：接口返回裸类型参数、`span<T>`、`?->`、union type 等尚未支持，先查三态表。
9. **std-lite**：不能引入 std 的堆/线程/FS/浮点/异常/RTTI API，否则 `E_LITE_VIOLATION`/`E_LITE_MIX`。
10. **改编译器**：先用 `/tmp/opencode/bin/sinter` 跑全部 4 套测试；不要提交/放宽失败用例；保持生成 C 可读性与一致性（stage2/stage3 字节相同）。

## 10. 继续阅读

- 语言全貌与当前边界：`docs/LANGUAGE.md`
- 扩展/注解三态表：`docs/EXTENSIONS.md`
- 标准库模块与用法：`docs/STD.md`
- 自举与包管理：`docs/SELFHOST.md`、`docs/SELFHOST_PACKAGES.md`
- 编辑器/LSP：`docs/EDITORS.md`、`docs/LSP_STATUS.md`
- 平台与交叉编译：`docs/PLATFORM.md`、`docs/ANDROID.md`
- 发布与产物：`docs/RELEASE_1.4.0.md`、`CHANGELOG.md`
- 示例：`examples/01_values` … `examples/08_stdlib`、`examples/extensions`、`examples/collections`
- 项目内 OpenCode skill：`.opencode/skills/sinter/SKILL.md`
