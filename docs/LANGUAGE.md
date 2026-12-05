# Sinter 语言指南

> 中文在前，英文在后。本文描述当前 C 后端真实支持的语法；示例均来自仓库内的
> [`../examples/`](../examples/) 与 [`../tests/cases/`](../tests/cases/)。

## 中文

### 设计取向

Sinter 是一门现代静态类型语言，语法面向工程实践：声明简洁、控制流直观、抽象能力完整，
同时保持产物是普通 C。语言特性在编译期完成 lowering，不引入专有虚拟机或垃圾回收器。
当前后端强调**可编译、可验证、可互操作**，因此部分语法仍处于解析或规划阶段，见文末限制。

语法扩展（条件编译、`@deprecated`、`@reverse`、`defer`/`errdefer`、标签控制流、
`match`、`f"..."`、`??`/`??=`、`..=`、`@static_assert` 等）见
[`EXTENSIONS.md`](EXTENSIONS.md)。

### 模块与导入

```sinter
module demo

import std
import std.string
import std.list
```

- `module <name>` 声明模块名；没有显式 `module` 的顶层文件归入合成模块 `program`。
- `import std` 导入 prelude（基础类型、常用函数与 `println`）。
- 非 prelude 模块必须显式导入，例如 `std.string`、`std.list`、`std.hashmap`、`algo.aes`。
- 包路径由 `sinter.toml` 的 `path:` 依赖提供；仓库内统一使用相对路径。
- 表达式语法支持半开区间 `..<`、Elvis `?:`、管道 `|>`、`is` / `in`、`++` / `--` 与 `?.` 成员访问；
  `if` / `when` 也可作为表达式使用，`when` 对枚举做穷尽性检查。

### 变量与类型

```sinter
val answer = 42          // 不可变绑定
var counter = 0          // 可变绑定
counter = counter + 1

val a: i8 = 127
val b: i16 = -1000
val c: i32 = 2000000
val d: i64 = 9000000000
val e: u8 = 255
val pi: f64 = 3.14159
val half: f32 = 0.5
val flag: bool = true
val ch: char = 'A'
val s: str = "hello"
```

标量类型包括 `i8`、`i16`、`i32`、`i64`、`u8`、`u16`、`u32`、`u64`、`f32`、`f64`、
`bool`、`char`、`str`、`bytes`、`ptr` 与 `cstr`。复合类型包括定长数组 `T[N]`、指针 `*T`、
引用 `T&`、可空 `T?`、函数类型 `(T...) -> R`。

`bytes` 是内建二进制缓冲区：`data: *u8`、`len: i64`，**不是** NUL 结尾字符串，
也不做 UTF-8 校验。它和 `str` 不隐式互转，不能直接参与字符串插值/拼接：

```sinter
val b = bytes(4)              // 4 个零字节
b.data[0] = 65 as u8
val raw = "hello".toBytes()   // str -> bytes（复制原始字节）
val text = raw.toString("utf8") // 严格 UTF-8；非法编码/序列报错，不做替换
val part = raw.slice(1, 4)    // 复制 [1, 4)
println(bytes.from("abc").toString("utf-8"))
del b                         // 幂等释放
```

```sinter
var nums: i64[3]
nums[0] = 7

val p: *i64 = &nums[0]
println(*p)

val raw: ptr = p
val back: *i64 = raw as *i64
```

### 字面量与表达式

- 十进制整数，以及 `0x1234`、`0b1010`、`0o17`。
- 浮点数，如 `3.14`、`0.5`。
- 字符 `'A'`，字符串 `"..."`，支持转义与插值：`"${expr}"`。
- 算术 `+ - * / %`，比较 `== != < <= > >=`，逻辑 `&& || !`，位运算与复合赋值。
- 三元表达式：`cond ? a : b`。
- 闭区间：`a..b`；要表达“小于 n”需写成 `a..(n - 1)`。

```sinter
val parity = answer % 2 == 0 ? "even" : "odd"
println("${name} v1")
println(0x1234)
println(0b1010)
println(0o17)
```

### 控制流

```sinter
if (n % 2 == 0) {
    println("even")
} else if (n > 5) {
    println("odd and big")
} else {
    println("odd and small")
}

while (i < 5) {
    total = total + i
    i = i + 1
}

for (x in 0..5) { sum = sum + x }   // 闭区间

when (v) {
    0 => { println("zero") }
    1 => { println("one") }
    else => { println("many") }
}
```

`if` / `when` / `try` 可作表达式，用分支产生值（见 `EXTENSIONS.md`）。

### 函数

```sinter
fun add(a: i64, b: i64): i64 {
    ret a + b
}

fun square(x: i64): i64 => x * x

fun intro(name: str, age: i64 = 18, city: str = "unknown"): str {
    ret "${name}/${age}/${city}"
}

fun sumAll(xs: i64...): i64 {
    var total = 0
    var i = 0
    while (i < xs__n) { total = total + xs[i]; i = i + 1 }
    ret total
}
```

函数特性：

- `=>` 表达式体；`ret` 或 `return` 返回；`void` 返回类型可省略。
- 默认参数与命名参数，例如 `intro("ada", city = "nyc")`。
- 可变参数 `xs: i64...`；元素个数变量名为 `xs__n`。
- 重载函数需要各自链接名：`fun twice[twice_i64](...)`。
- 扩展函数使用 `ext fun T.name[...]`，函数体内用 `self`。
- lambda 作为实参直接传入，函数类型写作 `(i64) -> i64`。

```sinter
ext fun i64.double[double_i64](): i64 => self * 2
fun apply(f: (i64) -> i64, x: i64): i64 => f(x)

println(5.double())
println(apply(fun (n: i64): i64 => n + 1, 41))
```

### 契约与扩展注解

```sinter
@pre(b != 0)
@post(result: i64 => result * b <= a)
fun div(a: i64, b: i64): i64 => a / b

class Buffer {
    var size: i64
    Buffer(n: i64) { self.size = n }
    @invariant(self.size >= 0)
    fun grow(n: i64): void { self.size = self.size + n }
}
```

- `@pre` / `@post` / `@invariant` 在生成的 C 中插入 `E_PRE` / `E_POST` /
  `E_INVARIANT` 检查，失败时走异常展开。
- `@unroll(N)` / `@simd` 分别生成 `#pragma unroll` 与 `#pragma omp simd`。
- `f"${x:6.2f}"` 等格式化串会生成 `snprintf` 辅助调用。
- `defer` / `errdefer`、标签循环、`match`、`??` / `??=` 等也已生效。
- `@tailcall` 对同函数尾调用复用栈帧；`@stack` 把局部类对象放在 `alloca` 上；
  `@arena` 在块/函数内使用一次性区域分配；`@sync` 为类生成互斥锁、为局部/字段
  生成原子存储。四个注解的边界与诊断见 [`EXTENSIONS.md`](EXTENSIONS.md)。

### 类型声明与泛型

```sinter
data class Point(val x: i64, val y: i64)

class Counter {
    var value: i64
    Counter(start: i64 = 0) { self.value = start }
    fun inc(): void { self.value = self.value + 1 }
}

struct Pair(val first: i64, val second: i64) {
    fun sum(): i64 => self.first + self.second
}

enum Color { Red, Green, Blue }
interface Shape { fun area(): f64 }
```

- `data class` 自动生成 `toString`、`equals`、`copy`、`copyWith` 与 `componentN`。
- `class` 支持构造、析构、`self`/`this`、继承与虚表。
- 字段可声明访问器：`var stored: i64` 后接 `get() = field + 1` 与
  `set(value) { field = value * 2 }`；`p.stored` 读取调用 getter，赋值调用 setter，
  访问器体内的 `field` 指真实存储字段。访问器由编译器生成为私有方法，不进入模块头。
- `struct` 的括号参数自动成为字段；当前后端按类处理。
- `enum` 配合 `when` 使用；`pub` / `priv` 块设置默认可见性，`priv module` 让整个模块只能被
  同一 package 内的模块导入。
- 非 `pub` 的函数与全局量在生成的 C 里是 `static`，不进入模块头；类型/枚举始终可被其他
  模块引用（泛型实例化会命名别的模块的类）。
- 泛型函数与泛型类在语义分析前单态化，零装箱、无运行时类型擦除。

```sinter
fun id<T>(v: T): T => v
class Box<T>(val value: T) {
    fun get(): T => self.value
}

println(id<i64>(7))
val bi = Box<i64>(7)
```

### 异常与资源管理

```sinter
try {
    throw RuntimeException("boom")
} catch (e: RuntimeException) {
    println(e.message)
} finally {
    println("cleanup")
}

class Resource(val name: str) {
    ~Resource() { println("dtor " + self.name) }
}

var early = Resource("early")
del early
```

- `try` / `catch` / `finally` / `throw` 由后端展开为 C 控制流。
- `~Name()` 析构函数在作用域结束时自动运行；`del x` 提前释放。
- 析构函数幂等：生成的对象带 `__destroyed` 守卫，`del` 后重复释放不会二次 free。
- 没有手写析构的类在释放前会自动销毁其拥有的字段；标了 `@borrow` 的字段只是别名，
  不参与释放。
- `@no_raii` 关闭自动析构；目前有基础重复删除与局部指针逃逸检查。

### C 互操作

```sinter
embed C header {
    #include <math.h>
}

embed C {
    static double c_sqrt(double x) { return sqrt(x); }
}

bind C fun c_sqrt(x: f64): f64
```

`embed C` 与 `embed C header` 分别把正文写入生成的 `.c` 与 `.h`；`bind C fun` 声明外部函数。

### 标准库与包

`std` 是 prelude；其他标准库模块需显式导入。常用模块：

`std.core`、`std.string`、`std.math`、`std.text`、`std.arrays`、`std.box`、`std.pair`、
`std.list`、`std.map`、`std.hashmap`、`std.option`、`std.result`、`std.io`、`std.file`、
`std.filesystem`、`std.path`、`std.stream`、`std.env`、`std.memory`、`std.sys`、
`std.thread`、`std.async`、`std.time`、`std.debug`、`std.binary`、`std.random`、`std.algo`、`std.set`、
`std.platform`、`std.vector`、`std.algorithm`、`std.json`、`std.toml`、`std.zip`、`std.aes`、
`std.dl`、`std.audio`、`std.image`。
其中 `std.vector` 提供 STL/Rust 风格的连续容器，`std.algorithm` 提供 map/filter/fold/
sort/find/any/all 等算法；JSON / TOML / ZIP / AES 已并入 `std`，不再需要独立包。

`std.audio`（miniaudio，feature `audio` / `audio_mini` / `audio_full`）提供
WAV/MP3/FLAC/Vorbis 解码、设备枚举、PCM 捕获与基础 DSP；`audio_full`（缺省）
启用 `ma_engine` 播放。`std.image`（stb 五件套，feature `image`）提供
PNG/JPG/BMP/TGA/GIF/PSD/HDR 解码、PNG/JPG/BMP/TGA 编码、缩放、TrueType
栅格化与矩形图集。两者都是 header-only 依赖，构建时把实现 `.c` 编入静态目标，
不加载 `.so`；显式 `features = []` 时对应 API 与实现源都不生成。
PCM 用 `Pcm { data: bytes; frames; channels; sampleRate; bits }`，像素用
`Image { data: bytes; w; h; channels; stride }`；二进制数据不经过 `str`。

`std.platform` 提供编译目标判断：`target()` 返回 `SINTER_TARGET`（交叉编译时）或空串，
`os()` / `arch()` 返回规范化的 `windows|macos|linux|android|freebsd` 与
`x86_64|aarch64|x86|arm`，还有 `isWindows()` / `isLinux()` / `isMacOS()` /
`isAndroid()` / `isX86_64()` / `isAArch64()` 和 `name()`（如 `linux/x86_64`）。
本机构建通过 C 预处理宏判断，交叉构建读取 `SINTER_TARGET`，无需在自己的
`embed C` 里写 `#ifdef _WIN32`。

`std.debug` 提供分级日志、作用域分组/计时、任意值/内存转储、计数器与断言辅助；
`SINTER_DEBUG=debug`、`SINTER_DEBUG_PREFIX=app` 可在不修改代码时开关与加前缀：

```sinter
import std.debug
setLevel(parseLevel("debug"))
group("parse", fun (): void { debugValue("token", 42) })
assertEqual(2 + 2, 4, "arithmetic")
```

标准库统一位于 [`../packages/std/`](../packages/std/)：原先独立的 `algo`、`json`、`net`、
`toml`、`zip` 已以 `std.aes`、`std.json`、`std.net`、`std.toml`、`std.zip` 模块并入。
工程只需一个相对 `path:` 依赖 `std`，详见 [`SELFHOST_PACKAGES.md`](SELFHOST_PACKAGES.md)。

嵌入式层位于 [`../packages/std-lite/`](../packages/std-lite/)（独立版本 `0.1.0`）。
它是一份完全独立的实现：`std.lite.core` / `arena` / `buf` / `sm` / `arch`
不 `import std` 或任何 `std.*` 模块，也不复制 std 源码。存储使用
`extern C` 静态数组或固定大小句柄，API 不暴露指针，错误统一为 `i32` 状态码
（`LITE_OK`、`LITE_ERR_FULL` 等），没有堆、线程、文件系统、浮点、异常或 RTTI。
模块第一行的 `// @lite`（或文件位于 `std-lite` 包内）启用 `E_LITE_VIOLATION`：
堆分配、线程/async、文件系统、浮点类型/字面量，以及嵌入 C 中的
`malloc`/`calloc`/`fopen`/`pthread` 都会被拒绝。同一模块同时导入
`std.lite.*` 与 `std` / `std.*` 会触发 `E_LITE_MIX`，避免混用两套运行时。

ROM 预算默认每模块 `< 4096` 字节、总计 `< 32768` 字节，可运行：

```sh
packages/std-lite/rom_report.sh
```

脚本会用当前 `sinter` 生成 C，再用宿主编译器编译为对象并调用 `size(1)`
输出每个 lite 模块、运行时与总计的实际字节数（CI 友好的纯文本，超预算时
退出码为 1）。`SINTER=...`、`CC=...`、`LITE_ROM_PROJECT=...`、
`LITE_ROM_PER_MODULE=...` 与 `LITE_ROM_TOTAL=...` 可覆盖默认值。

### 模板特化与反射

Sinter 的泛型在编译期单态化，并支持 C++ 风格的显式特化：

```sinter
class Box<T>(val value: T) {
    fun label(): str => "generic"
}

specialize class Box<i64>(val value: i64) {
    fun label(): str => "i64-specialized"
}

val a = Box<i64>(7)     // 使用特化实现
val b = Box<str>("hi")  // 使用泛型实现
```

类型名 `Box<i64>` 与特化类 `Box_i64` 在编译时对应同一个 mangled 名字，特化体替换泛型体生成。

反射与直接打印：`println` 能直接输出 `class`、`struct`、`data class`、`enum` 与泛型容器实例；
`typeName(x)` / `classOf(x)` 返回类型名，`describe(x)` / `toText(x)` 返回与 `println` 相同的文本。
每个类型会生成 `__type_name` 元数据；枚举额外生成 case 名表。

```sinter
data class Point(val x: i64, val y: i64)
enum Color { Red, Green }
println(Point(3, 4))   // Point(x=3, y=4)
println(Color.Green)   // Green
println(typeName(Point(3, 4)))  // Point
```

### 运算符重载

`operator fun` 可用于成员与 `ext fun`，支持 `+ - * / % == != < > <= >=`、
`& | ^ << >>`、`=== !==`、一元 `- ! ~ +` 与下标 `get` / `set`：

```sinter
class Vec(val x: i64) {
    operator fun plus(o: Vec): Vec => Vec(self.x + o.x)
    operator fun get(i: i64): i64 => self.x + i
    operator fun set(i: i64, v: i64): void { println(v) }
}
```

### 当前边界

后端已补齐以下能力：

- **完整闭包捕获**：lambda 自动捕获自由变量，按值复制到生成的静态捕获上下文；函数返回值支持函数指针类型。
- **`i128` / `u128`**：映射到 `__int128` / `unsigned __int128`，字面量按 64 位十进制块降级，`println` / `print` 有专用重载。
- **`bind C struct`**：声明按值布局的 C 结构体，支持字段访问、字面量构造和按值传参。
- **运算符重载**：`operator fun` 提供 `plus` / `minus` / `times` / `div` / `rem` / `equals` 等命名，用于类成员与 `ext fun`。
- **空安全**：`T?` 与 `?.` 短路成员访问、`!!` 解包；`del` 后的重复删除与局部指针逃逸会被诊断。
- **值 / 引用语义分离**：`struct` 按值（栈上赋值、`.` 成员访问、无 RAII 删除），`class` 按引用（堆分配、`->` 成员访问、RAII）。
- **枚举成员**：`enum` 可继承类型并声明 `(val name: String)` 形式的字段与成员函数，可像结构体一样使用；`artifact = "shared"` 时可带载荷导出到 `.sinterlib`（tag 按 case 声明顺序固定，新 case 只能追加）。
- **动态库边界**：泛型仍是语言特性，单态化在 codegen 内完成；但泛型声明与 `Box<i32>` 这类泛型实例不能出现在共享库的 `.sinterlib` 导出表中，导出阶段报 `E_EXPORT_GENERIC`。
- **async / await**：`async fun` 返回内建 `Future<T>`，`await` 只能出现在 async 函数或 `async { ... }` 内；`async for` / `async when` 与普通循环/`when` 共用代码生成。本轮 lowering 是线程后备的可恢复执行，生成物仍是普通 C；`artifact = "shared"` 的 pub 导出不能包含 async 符号。
- **manifest features**：`sinter.toml` 的 `features` 列表接入 `hasFeature(...)` 与 `@cfg(feature=...)`；缺省等价 `["full"]`，显式空列表关闭可选特性。
- 整数字面量支持 `0x` / `0b` / `0o`、`_` 分隔符和 `i8..i128` / `u8..u128` 类型后缀。

仍未实现：

- 借用检查器的完整生命周期推断（目前只做局部指针逃逸与重复删除检查）。
- `std.collections`；容器在 `std.box`、`std.list`、`std.map`、`std.hashmap`、`std.arrays`。

### 编译器与包管理融合

编译器前端（`src/libs/compiler`）已内置于 `sinter`：`sinter build` / `emit-c`
在进程内调用编译器，包解析与模块图不经过外部进程；`sinter compile` / `check` /
`resolve` 子命令直接暴露编译能力。不再提供独立的 `sinterc` 可执行文件。

---

## English

### Design direction

Sinter is a modern statically typed language aimed at practical engineering: concise declarations,
straightforward control flow and complete abstraction features, while keeping ordinary C as the
artifact. Features are lowered at compile time; there is no proprietary VM or garbage collector.
The current backend prioritizes compilability, verifiability and interoperability, so some syntax
is still parsed-only or planned; see the limitations below.

### Modules and imports

```sinter
module demo

import std
import std.string
import std.list
```

- `module <name>` declares the module; a top-level file without one goes into the synthetic `program` module.
- `import std` brings in the prelude: basic types, common functions and `println`.
- Non-prelude modules must be imported explicitly, such as `std.string`, `std.list` or `algo.aes`.
- Package locations come from relative `path:` dependencies in `sinter.toml`.

### Variables and types

```sinter
val answer = 42          // immutable binding
var counter = 0          // mutable binding
counter = counter + 1

val d: i64 = 9000000000
val pi: f64 = 3.14159
val flag: bool = true
val ch: char = 'A'
val s: str = "hello"
```

Scalars: `i8`, `i16`, `i32`, `i64`, `u8`, `u16`, `u32`, `u64`, `f32`, `f64`, `bool`, `char`,
`str`, `bytes`, `ptr`, `cstr`. Composite forms include fixed arrays `T[N]`, pointers `*T`, references `T&`,
nullable `T?` and function types `(T...) -> R`.

`bytes` is a built-in binary buffer (`data: *u8`, `len: i64`). It is not NUL-terminated,
is not UTF-8 validated, and never converts to `str` implicitly:

```sinter
val b = bytes(4)                 // four zero bytes
b.data[0] = 65 as u8
val raw = "hello".toBytes()      // copy the raw text bytes
val text = raw.toString("utf8")  // strict UTF-8; bad encoding/bytes error, no replacement
val part = raw.slice(1, 4)       // copy of [1, 4)
println(bytes.from("abc").toString("utf-8"))
del b                            // idempotent
```

### Literals and expressions

- Decimal integers plus `0x1234`, `0b1010`, `0o17`.
- Floating-point literals such as `3.14`, `0.5`.
- Characters `'A'`, strings `"..."`, escapes and interpolation `"${expr}"`.
- Arithmetic, comparison, logical and bitwise operators, plus compound assignment.
- Ternary `cond ? a : b`.
- Inclusive ranges `a..b`; express “less than n” as `a..(n - 1)`.

### Control flow

```sinter
if (n % 2 == 0) {
    println("even")
} else {
    println("odd")
}

for (x in 0..5) { sum = sum + x }

when (v) {
    0 => { println("zero") }
    else => { println("other") }
}
```

`if` / `when` / `try` are expressions and can produce values from their branches (see
`EXTENSIONS.md`).

### Functions

```sinter
fun add(a: i64, b: i64): i64 { ret a + b }
fun square(x: i64): i64 => x * x

fun intro(name: str, age: i64 = 18, city: str = "unknown"): str {
    ret "${name}/${age}/${city}"
}

fun sumAll(xs: i64...): i64 {
    var total = 0
    var i = 0
    while (i < xs__n) { total = total + xs[i]; i = i + 1 }
    ret total
}
```

Functions support expression bodies, `ret`/`return`, optional `void`, default and named arguments,
variadics with a `<name>__n` count, overload link names via `fun f[link_name]`, extension functions
with `self`, lambdas passed directly as arguments and function-typed parameters.

```sinter
ext fun i64.double[double_i64](): i64 => self * 2
fun apply(f: (i64) -> i64, x: i64): i64 => f(x)

println(5.double())
println(apply(fun (n: i64): i64 => n + 1, 41))
```

### Type declarations and generics

```sinter
data class Point(val x: i64, val y: i64)

class Counter {
    var value: i64
    Counter(start: i64 = 0) { self.value = start }
    fun inc(): void { self.value = self.value + 1 }
}

struct Pair(val first: i64, val second: i64)
enum Color { Red, Green, Blue }
interface Shape { fun area(): f64 }
```

`data class` generates `toString`, `equals`, `copy`, `copyWith` and `componentN`. `class` supports
constructors, destructors, `self`/`this`, inheritance and vtables. `struct` fields come from the
parenthesized parameters and are currently treated as a class. `enum` works with `when`;
`pub`/`priv` blocks set default visibility; `priv module` restricts an entire module to importers in
the same package. Non-`pub` functions and globals become C `static` and stay out of the module
header, while types and enums are always nameable from other modules (generic instantiations name
classes from other modules). Generic functions and classes are monomorphized before semantic
analysis: no boxing and no runtime type erasure.

### Errors and resources

```sinter
try {
    throw RuntimeException("boom")
} catch (e: RuntimeException) {
    println(e.message)
} finally {
    println("cleanup")
}

class Resource(val name: str) {
    ~Resource() { println("dtor " + self.name) }
}
```

`try`/`catch`/`finally`/`throw` are lowered to C control flow. `~Name()` runs at scope exit;
`del x` releases early. Destruction is idempotent: generated objects carry a `__destroyed` guard, so
releasing twice never double-frees. A class without a user destructor destroys each owned field
before freeing the object, and a field marked `@borrow` is a mere alias that is left alone.
`@no_raii` disables automatic destruction. Basic double-delete and local-pointer-escape checks are
available.

### C interop

```sinter
embed C header {
    #include <math.h>
}

embed C {
    static double c_sqrt(double x) { return sqrt(x); }
}

bind C fun c_sqrt(x: f64): f64
```

`embed C` and `embed C header` append their bodies to generated `.c` and `.h` files;
`bind C fun` declares an external function.

### Standard library and packages

`std` is the prelude; other standard modules need explicit imports: `std.core`, `std.string`,
`std.math`, `std.text`, `std.arrays`, `std.box`, `std.pair`, `std.list`, `std.map`,
`std.hashmap`, `std.option`, `std.result`, `std.io`, `std.file`, `std.filesystem`, `std.path`,
`std.stream`, `std.env`, `std.memory`, `std.sys`, `std.thread`, `std.async`, `std.time`,
`std.binary`, `std.debug`, `std.random`, `std.algo`, `std.set`, `std.platform`,
`std.vector`, `std.algorithm`, `std.json`, `std.toml`, `std.zip`, `std.aes`.
`std.vector` is an STL/Rust-style contiguous container; `std.algorithm` provides
map/filter/fold/sort/find/any/all. JSON, TOML, ZIP and AES are now `std.*` modules.

`std.platform` exposes compile-target detection: `target()` returns `SINTER_TARGET`
(cross builds) or `""`; `os()` / `arch()` return normalized
`windows|macos|linux|android|freebsd` and `x86_64|aarch64|x86|arm`; helpers include
`isWindows()`, `isLinux()`, `isMacOS()`, `isAndroid()`, `isX86_64()`, `isAArch64()`
and `name()` (e.g. `linux/x86_64`). Host builds use C preprocessor macros, cross
builds read `SINTER_TARGET`, so you no longer need `#ifdef _WIN32` in your own
`embed C` blocks.

`std.debug` adds leveled logging, scoped groups/timers, value and memory dumps,
counters and assertion helpers. `SINTER_DEBUG=debug` and
`SINTER_DEBUG_PREFIX=app` configure it without code changes:

```sinter
import std.debug
setLevel(parseLevel("debug"))
group("parse", fun (): void { debugValue("token", 42) })
assertEqual(2 + 2, 4, "arithmetic")
```

The standard library is a single package at [`../packages/std/`](../packages/std/).
The former standalone `algo`, `json`, `net`, `toml`, `zip` packages are now the
`std.aes`, `std.json`, `std.net`, `std.toml`, `std.zip` modules. Projects need only
one relative `path:` dependency on `std`; see [`SELFHOST_PACKAGES.md`](SELFHOST_PACKAGES.md).

### Template specialization and reflection

Generics are monomorphized and support C++-style explicit specialization:

```sinter
class Box<T>(val value: T) { fun label(): str => "generic" }
specialize class Box<i64>(val value: i64) { fun label(): str => "i64-specialized" }
```

`Box<i64>` maps to the mangled name `Box_i64`, which is the specialized class.

`println` prints class / struct / data class / enum / generic container instances directly.
`typeName(x)` / `classOf(x)` return the type name; `describe(x)` / `toText(x)` return the
same text as `println`. Every type emits `__type_name` metadata; enums also emit case names.

### Operator overloading

`operator fun` works on members and extensions: `+ - * / % == != < > <= >=`,
`& | ^ << >>`, `=== !==`, unary `- ! ~ +` and index `get` / `set`.

### Current boundaries

The backend now covers:

- **Full closure capture**: lambdas capture free variables by value into a static context;
  function-typed return values are emitted as nested C function pointers.
- **`i128` / `u128`**: lowered to `__int128` / `unsigned __int128`, with portable decimal
  literal decomposition and dedicated `println` / `print` overloads.
- **`bind C struct`**: by-value C struct layout, field access, literal construction and
  by-value argument passing.
- **Operator overloading**: `operator fun` with `plus` / `minus` / `times` / `div` / `rem` /
  `equals` conventions, on members and extensions.
- **Null safety**: `T?`, short-circuiting `?.` member access, `!!`, and diagnostics for
  double `del` and local pointer escapes.
- **Value/reference split**: `struct` is by value (stack assignment, `.` access, no RAII),
  `class` is by reference (heap, `->` access, RAII).
- **Enum members**: enums may inherit a type and declare `(val name: String)` fields and
  member functions, usable like structs.
- Integer literals support `0x` / `0b` / `0o`, `_` separators and `i8..i128` / `u8..u128` suffixes.

Still not implemented:

- Full lifetime inference for the borrow checker (only local pointer escapes and double
  deletes are diagnosed).
- `std.collections`; containers live in `std.box`, `std.list`, `std.map`, `std.hashmap`
  and `std.arrays`.

### Compiler and package manager fusion

The compiler front-end (`src/libs/compiler`) is embedded in `sinter`. `sinter build` /
`emit-c` call the compiler in-process so package resolution and the module graph never cross
a process boundary. The `compile` / `check` / `resolve` subcommands expose the compiler
directly. There is no separate `sinterc` executable.
