# Sinter 语法扩展（v3 落地版）

> 本文记录当前编译器对扩展语法的三态：**已生效**、**语义受限**、
> **仅解析且会报错/告警**。未列出的 v2 提案仍属于规划项。
> 所有特性都在 `sem` 之后、`codegen` 之前由 `transformProgram` 或代码生成器
> 直接 lower 成普通 C，不引入 VM 或 GC。

## 状态总览

### 验收命令

所有命令都在仓库根目录执行。`$BIN` 替换为当前编译器，例如
`src/sinter/build/cmake/sinter`。

| 特性 | 验收命令 |
|---|---|
| 条件糖 | `CC=clang sh tests/check.sh "$BIN"`（`features`、`while_compilation`、`comp_import`） |
| `defer` / `errdefer` | 同上（`features`、`defer_exc`） |
| 标签控制流 / `match` | 同上（`features`、`match_guard`） |
| f-string / `??` / `..=` | 同上（`features`、`fmt_spec`、`fmt_spec_bad`） |
| 契约 | 同上（`contracts`） |
| 代码生成注解 | 同上（`unroll_simd`、`features`） |
| `@deprecated` / `@reverse` | 同上（`deprecated`、`features`） |
| `@derive` | 同上（`derive`） |
| `@static_assert` / `@compile_error` | 同上（`static_assert_bad`、`compile_error_bad`） |
| 未实现注解诊断 | 同上（`not_implemented_bad`） |
| v3 语义钉死 | 同上（`invariant_scope`、`post_return_forms`、`fmt_spec_mismatch`、`unroll_const`、`simd_platform`、`derive_hash_ord`、`rt_only_ctfe`、`embed_c_in_fn`、`named_args_order`） |
| v3 表达式/解构/范围 | 同上（`if_expr`、`when_expr`、`try_expr`、`trailing_lambda`、`let_destructure`、`with_block`、`range_sugar`） |
| v3 作用域函数/别名 | 同上（`apply_also`、`typealias`、`fn_ref`、`cfg_attr`、`use_alias`） |
| v3 属性访问器 | 同上（`accessor`） |
| 动态库稳定 ABI | 同上（`shared_abi`、`shared_abi_generic_bad`）；C 客户端在 `abi_check.sh` 中编译链接 |
| std.simd | `std/simd`、`std/simd_boundary`、`std/simd_unavailable`（`E_SIMD_UNAVAILABLE`） |
| std.sys.uring | `std/uring`、`std/uring_boundary`、`std/uring_unavailable`（`E_URING_UNAVAILABLE`） |
| std 分层库 | `tests/cases/std/` 下 core/alloc/collections/iter/algo/text/io/fs/net/time/log/crypto/codec/archive/task/sync/process/sys/ffi/libc/test/diag，每组含正向、边界与预期错误 |
| async / await | 同上（`async`、`async_scale`、`async_await_bad`、`async_export_bad`）；默认 CPS 后端 |
| manifest features | 同上（`features_manifest`） |
| 运行时动态加载 | 同上（`dl`） |
| std-lite 约束 | 同上（`std_lite`、`std_lite_bad`、`lite_bad`、`lite_mix`）；独立实现、`E_LITE_VIOLATION` / `E_LITE_MIX`、ROM 报告 |
| 自举固定点 | `CC=clang sh tests/check_sinter.sh "$BIN"` |
| LSP | `sh tests/check_sinter_lsp.sh` |

### 已生效

- 条件糖：`if::not`、`while::not`、`if::compilation`、`if::not::compilation`、
  `when::compilation`、`while::compilation` + `emit`。
- 控制流/表达式：`defer` / `errdefer`、标签 `break` / `continue`、`match`、
  `f"..."` / `fmt"..."`、`??` / `??=`、`..=`。
- 契约：`@pre`、`@post`、`@invariant`（Debug/Release 目前都生成检查；
  `@check(always)` 尚未实现，按 `W_IGNORED` 处理）。
- 代码生成注解：`@inline`、`@noinline`、`@must_use`、`@export`、`@link_name`、
  `@packed`、`@align`、`@threadlocal`、`@atomic`、`@section`、`@used`、`@weak`、
  `@constructor`、`@destructor`、`@unroll`、`@simd`、`@simd_require`、`@require_uring`。
- 元注解：`@deprecated` / `@allow_deprecated`、`@reverse`、`@derive(Eq|Clone|Debug|Hash|Ord)`、
  `@ct_only`、`@static_assert`、`@compile_error`。
- f-string 宽度/精度/进制：生成 `snprintf` 辅助调用。
- 动态库 ABI：`artifact = "shared"` 的 `.sinterlib` 导出 `pub class` / `struct` /
  `data class` / `enum`（含带载荷枚举），并生成布局稳定的 C 头文件、构造/析构签名、
  方法表序号、枚举 tag 常量与 case 名字符串表。
- `async fun` / `await` / `async { ... }` / `async for` / `async when`：语法、
  语义与代码生成全链路生效；`await` 只能出现在 async 函数或 async 块内。
  默认 lowering 是协作式 CPS 调度器（运行队列 + `ucontext` 栈，await 让出并
  驱动队列，select 主动让出），1000 个并发任务不会创建 1000 个 OS 线程；
  `--async-backend=thread` 保留为逐任务线程的调试/对照后端。`async_scale`
  用 1000 个 Future 断言线程数有界。
- manifest `features = [...]`：驱动 `hasFeature("...")` 与 `@cfg(feature="...")`，
  未启用的编译期分支（含其中的 `import`）不进入代码生成。缺省 `features` 等价于
  `["full"]`，保持旧工程行为。
- `std.dl`：`dlopen` / `dlsym` / `dlclose`、`RTLD_*` 标志、带版本符号
  (`dlSymVersion`) 与可热重载的 `Plugin`；失败抛 `E_DL_OPEN` / `E_DL_SYMBOL` /
  `E_DL_VERSION` / `E_DL_RELOAD`。
- `std.simd`：`i32` / `f32` 的 4/8 车道 `vector_size` 实现，运行时按
  SSE2 / AVX2 / NEON / scalar 分发；`cpuSupportsSse2` / `cpuSupportsAvx2` /
  `cpuSupportsNeon` 等能力查询。`@simd_require("avx2")` 在构建期校验目标架构
  与 CPU，不满足报 `error[E_SIMD_UNAVAILABLE]`；未使用该注解的工程生成 C 不变。
- `std.sys.uring`：Linux `<linux/io_uring.h>` + `io_uring_setup/enter` 的
  SQ/CQ 封装，提供 `Ring` 初始化、`submit` / `waitCqe`、`read` / `write` /
  `openAt` / `closeFd`、`registerFiles` / `unregisterFiles`。setup 失败
  （ENOSYS、EINVAL 等）抛
  `error[E_URING_UNAVAILABLE]`，不伪装成功；`@require_uring` 在非 Linux 目标
  构建期报同一诊断。`awaitCompletion` 是阻塞 CQE 与线程后端 Future 的衔接点。
- `std-lite`：`packages/std-lite/` 是完全独立的嵌入式实现，自带
  `core` / `arena` / `buf` / `sm` / `arch` 模块，不导入或复用 `std` 源码。
  固定存储、`i32` 状态码、无堆/线程/FS/浮点/异常/RTTI。模块第一行的
  `// @lite` 或 `packages/std-lite/` 路径启用 `E_LITE_VIOLATION`：堆分配、
  线程/async、FS、浮点类型或字面量，以及嵌入 C 的
  `malloc`/`fopen`/`pthread` 都会失败。若同一模块同时导入 `std.lite.*`
  与 `std` / `std.*`，编译器报 `E_LITE_MIX` 并拒绝构建。独立版本 `0.1.0`。
  ROM 预算（默认每模块 `< 4096`、总计 `< 32768` 字节）由
  `packages/std-lite/rom_report.sh` 生成实际对象尺寸报告。

### v3 已生效

- 表达式：`if` / `when` / `try` 可作为表达式；`break` 值仍未实现。
- 语法糖：尾 lambda + 隐式 `it`、`let` 解构、`with` 块、`downTo` / `step` 范围。
- 作用域函数：`apply`、`also`、`run`、`let`、`takeIf`、`takeUnless`。
- 声明糖：`typealias`、`::fn` / `Type::member` 函数引用、`@cfg(...)`、`use ... as` /
  `use ....{names}` / `use ....*`。
- 语义钉死：私有方法不触发 `@invariant`；`@post` 覆盖块返回、`=>` 与三元返回；
  `@derive(Hash|Ord)` 生效；`@rt_only` 在 CTFE 中报 `E_CT_IMPURE`；
  `@unroll` 校验字面量常量；`@simd` 生成 MSVC 守卫；f-string 类型不匹配报 `E_FMT`；
  函数内 `embed C` 支持局部变量映射并诊断预处理/声明。
- 命名参数顺序任意；重复/未知命名参数报 `E_NAMED_DUP` / `E_NAMED_UNKNOWN`。
- 属性访问器：类字段后紧跟 `get()` / `set(value)` 生成隐藏访问器，读写自动调用；
  `self.field` 与外部访问一致经过访问器。

### v3 尚未实现

以下语法当前可以解析，但会明确报 `E_NOT_IMPLEMENTED` 并附特性名，不会静默生效：
`inline fun` 内联展开、`break value`、委托属性、扩展属性、联合类型，
以及指针糖（`@p`、`addrOf`、`ptrOf`、`ptrAdd`、`ptrSub`、`ptrDiff`）。

`@unroll` 支持字面量整数、`@const` 全局常量与 `@comptime` 调用；
运行时变量仍报 `E_CT_COND`。

### 语义受限（已生效但见边界）

- CTFE 只支持标量/字符串/平台谓词，不支持任意用户函数。
- CTFE 结果不写入 `<gen>/ctfe.cache`，也不跨构建环境复用；结果只由源码与
  `SINTER_TARGET` 决定。
- `while::compilation` 只展开能由 CTFE 求值的条件；循环体通过 AST 复制和
  `emit` 插入，复杂控制流会被拒绝或截断。
- 异常路径的 `defer` 只有在不引用 try 作用域局部变量时才安全重放；
  其余会报 `W_DEFER_EXC`。
- `@comptime fun` 目前仍生成普通运行时函数，并报 `W_COMPTIME_RUNTIME`。
- `@derive(Hash)` 生成 FNV-1a `hash(): u64`；`@derive(Ord)` 生成按字段字典序的
  `compare(other): i32`。不支持字段类型报 `E_DERIVE_UNSUPPORTED`。
- f-string 的类型与 spec 完全不匹配（如把 `str` 按数字格式化）报 `E_FMT`；
  类型匹配但字段被忽略（如整数用浮点 spec）报 `W_FMT_SPEC_IGNORED` 后回退；
  非法 spec 语法报 `E_FMT_SPEC`。
- 泛型仍是语言特性（`fun id<T>`、`class Box<T>`、`specialize`、codegen 单态化均保留），
  但泛型实例不能跨动态库 ABI：`artifact = "shared"` 的 `.sinterlib` 导出阶段会做
  类型规范化与类型参数检查，自身带类型参数或签名中出现泛型应用的符号报
  `E_EXPORT_GENERIC`（例如 `pub fun f<T>(v: T): T`、`pub class Box<T>`、
  `pub fun make(): Box<i32>`）。泛型实例仍可在库内部使用，只是不进入导出表。
  改法：改用非泛型类型，或在该模块内定义具名单态别名后再导出。

### 仅解析并报错/告警

- `@tailcall` → `E_NOT_IMPLEMENTED`
- `@stack` → `E_NOT_IMPLEMENTED`
- `@arena` → `E_NOT_IMPLEMENTED`
- `@sync` / `@nosync` → `W_IGNORED`
- `@rt_only` 函数在 CTFE 中被调用 → `E_CT_IMPURE`（运行时调用不报）
- 其他未识别注解：当前仍被忽略；`@allow_unknown` 为后续模块级开关预留。

## 1. 条件糖

### `if::not`

```sinter
if::not (file.exists()) {
    println("missing")
}
```

降级为 `if (!(cond))`。`else` 分支语义不变。`while::not` 同样可用。

### `if::compilation` / `while::compilation` / `when::compilation`

编译期条件由 `sem` 中的小型 CTFE 求值。支持：

- 标量字面量、算术/比较/逻辑运算；
- `os()`、`arch()`、`target()`、`hasFeature("...")`；
- `SINTER_TARGET` 常量；
- 字符串相等/不等比较。

```sinter
if::compilation (os() == "linux") {
    println("linux")
}

if::not::compilation (arch() == "aarch64") {
    println("not arm64")
}
```

- 命中分支进入 AST；未命中分支（包括其中的 `import` 和 `embed C`）**不进入
  代码生成**。
- `::com` 仍作为 `::compilation` 的旧别名接受，并产生
  `warning[W_COMP_ALIAS]`。
- 重复修饰符产生 `E_DUP_MOD`。
- 顶层 `if::compilation` 中的声明会被提升到模块层级。

### `while::compilation` + `emit`

简单的编译期循环会被完全展开。循环变量需要是 `comptime var`（普通 `var`
也可用，只要它出现在条件中）：

```sinter
comptime var i = 0
while::compilation (i < 3) {
    emit("printf(\"lane_${i}\\n\");")
    i = i + 1
}
```

- `emit("...")` 在展开时求值 `${...}`，并以原始 C 片段（`EmbedC`）插入。
- 默认上限 65536 次，超限 `E_CT_LIMIT`。

### `when::compilation`

```sinter
when::compilation (arch()) {
    "x86_64" => { embed C { #include <immintrin.h> } }
    "aarch64" => { embed C { #include <arm_neon.h> } }
    else => { @compile_error("unsupported arch") }
}
```

选中的分支会被提升；没有匹配且没有 `else` 时报 `E_CT_COND`。

## 2. 注解

注解记录在 AST 节点上，语法为 `@name` 或 `@name(args...)`。

### 2.1 已实现

| 注解 | 位置 | 效果 |
|---|---|---|
| `@borrow` | 字段/参数 | 不参与自动释放（原有） |
| `@no_raii` | 类型/函数 | 关闭自动清理（原有） |
| `@inline` | 函数 | `static inline` |
| `@noinline` | 函数 | `__attribute__((noinline))` |
| `@must_use` | 函数 | 返回值被丢弃时 `warning[W_MUST_USE]` |
| `@export("name")` | 函数/全局 | 强制 C 符号名 |
| `@link_name("name")` | 函数 | 等价 `[name]` 链接名 |
| `@section("name")` | 函数 | `__attribute__((section("...")))` |
| `@used` / `@weak` | 函数 | 对应 C 属性 |
| `@constructor` / `@destructor` | 函数 | 对应 C 属性 |
| `@packed` | 类型 | `struct __attribute__((packed))` |
| `@align(N)` | 字段/全局 | `_Alignas(N)` |
| `@threadlocal` | 字段/全局 | `_Thread_local` |
| `@atomic` | 字段 | `_Atomic` |
| `@simd_require("isa", ...)` | 声明 | 目标架构/CPU 不满足时报 `E_SIMD_UNAVAILABLE` |
| `@require_uring` | 声明 | 非 Linux 目标报 `E_URING_UNAVAILABLE`；可带目标 OS 参数 |
| `@deprecated` | 声明 | 调用点 `warning[W_DEPRECATED]` |
| `@allow_deprecated` | 块 | 块内不报弃用警告 |
| `@pre(c)` | 函数/方法 | 入口插入 `E_PRE` 检查 |
| `@post(r: T => e)` | 函数/方法 | 每个返回点插入 `E_POST` 检查 |
| `@invariant(c)` | 类型/方法 | 构造后、析构前、方法进出插入 `E_INVARIANT` 检查 |
| `@reverse` | 块/函数 | 反转顶层语句顺序 |
| `@derive(Eq/Clone/Debug/Hash/Ord)` | 类型 | 按项生成 `equals`/`copy`/`toString`/`hash`/`compare` |
| `@unroll(N)` | 循环 | 生成 `#pragma unroll N` / `#pragma GCC unroll N` |
| `@simd` | 循环 | GCC/Clang 生成 `#pragma omp simd`，MSVC 生成 `#pragma loop(hint_parallel(0))` |
| `@tailcall` | 函数 | `E_NOT_IMPLEMENTED` |
| `@stack` | 局部/类型 | `E_NOT_IMPLEMENTED` |
| `@arena(name)` | 函数/类型 | `E_NOT_IMPLEMENTED` |
| `@ct_only` | 函数 | 不生成运行时 C |
| `@rt_only` | 函数 | CTFE 调用点 `E_CT_IMPURE`；运行时调用不报 |
| `@comptime` / `comptime fun` | 函数 | 标记为编译期函数（解析/保留） |

`@tailcall` / `@stack` / `@arena` 会明确报 `E_NOT_IMPLEMENTED`；
`@sync` / `@nosync` 报 `W_IGNORED`；`@rt_only` 在 CTFE 调用点报 `E_CT_IMPURE`。
未知注解目前仍被忽略，`@allow_unknown` 为后续模块级开关预留。

### 2.2 `@deprecated`

```sinter
@deprecated("use parseI64 instead; removed in 1.4")
fun parse(s: str): i64 { ... }

@allow_deprecated {
    val n = parse("42")   // 不告警
}
```

- 支持函数、类型、字段、全局、方法和枚举成员。
- 参数可以是位置参数，也可以是 `since = "1.2", msg = "..."` 形式。
- 告警格式：`warning[W_DEPRECATED]: ...`，不会阻断构建。
- `@allow_deprecated { ... }` 同时支持声明块和语句块。

### 2.3 `@reverse`

```sinter
@reverse fun setup(): void {
    step1()
    step2()
    step3()
}
```

- 只反转**顶层**语句序列；`@reverse(recursive)` 递归反转嵌套块。
- 反转后若出现“先使用、后声明”，报 `E_REVERSE_ORDER`。
- 与 `@unroll` / `@simd` 同块报 `E_MOD_CONFLICT`。
- 与 `defer` / `errdefer` 组合时，反转的是注册顺序；执行仍遵循 LIFO。

## 3. 语句与表达式糖

### `defer` / `errdefer`

```sinter
fun f(): void {
    val h = open("f")
    defer h.close()
    errdefer cleanup()
}
```

- `defer` 在作用域正常退出或 `ret` 前执行，后进先出。
- `errdefer` 只在异常展开路径执行。
- 它们在 RAII 析构之前运行。

### 标签控制流

```sinter
outer: for (i in 0..n) {
    for (j in 0..m) {
        if grid[i][j] == target { break outer }
        if grid[i][j] < 0 { continue outer }
    }
}
```

降级为 `goto`。未加标签的循环生成 C 与旧版本一致。

### `match`

`match` 是 `when` 的糖，支持范围、多模式、`_`、守卫和类解构：

```sinter
match (p) {
    Point(x, y) if x > 0 => { println("${x}/${y}") }
    0..=4 => { println("small") }
    _ => { println("other") }
}
```

带解构的守卫会正确回落到后续分支。

### `f"..."` / `fmt"..."`

```sinter
println(f"x=${x}, y=${y:6.2f}")
```

- `${expr:spec}` 的 spec 在编译期校验，非法字符报 `E_FMT_SPEC`。
- 整数/浮点/字符串的宽度、精度和 `d/x/X/o/u/f/e/g/s` 会生成
  `snprintf` 辅助调用；不适用的 spec 报 `W_FMT_SPEC_IGNORED` 并回退到默认格式。

### 空合并

```sinter
val name = user?.name ?? "anonymous"
user?.name ??= "anonymous"
```

`??` 与 `?:` 等价；`??=` 展开为“为空则赋值”。适用于指针/可空引用。

### `..=`

`a..=b` 是闭区间 `a..b` 的别名，可用于 `for`、`when`、`match` 和 `in`。

## 3.5 动态库稳定 ABI（`artifact = "shared"`）

`shared` 包除了发布 `<package>.sinterlib`，还在生成目录产出
`sinter_<module>_abi.h` / `sinter_<module>_abi.c`。前者是自包含的 C ABI
头文件；后者只包含稳定的辅助函数与表，不改变普通模块的生成 C。

固定约定（版本 1）：

- **布局**：`pub class` / `struct` / `data class` 的字段顺序 = 构造参数顺序 +
  其余字段声明顺序，随后是 `uint8_t __destroyed`；使用 C 自然对齐
  （除非源码显式 `@packed` / `@align`）。`.sinterlib` 按同样顺序重建类型。
  析构统一走幂等的 `<class>_del`：它检查 `__destroyed` 后释放；C 调用方
  必须调用 `_del`，不要直接 `free`，重复调用是安全的（不会 double-free）。
- **方法表**：`enum <class>__method` 的序号 = 公开方法在声明中的顺序
  （`0, 1, 2, ...`），并导出 `<class>__method_names[]` 与
  `<class>__methods[]`。新增方法只能追加到末尾。
- **带载荷枚举**：内存布局固定为 `int32_t tag` + 载荷字段（顺序 = enum 级
  `(val ...)` 声明顺序）。Sinter 的载荷声明在 enum 级，所有 case 共享同一组
  字段，因此这是一个单成员联合布局；不额外包一层 C `union`，以免改变成员
  访问 ABI。tag 值 = case 声明顺序；**新 case 只能追加，不能插入中间**。
  生成的 C ABI 提供：`SINTER_<MOD>_<ENUM>_<CASE>` tag 常量、
  `<enum>__case_names[]`、`<enum>_make_<Case>(...)`、`<enum>_is_<Case>`、
  `<enum>_as_<Case>` 与 `<enum>_dispose`。
- **字符串 ABI**：`str` 在库边界是**按值传递的 `sinter_string` 结构**
  （`char* data; int64_t len; int64_t cap; int32_t owned;`），即带长度的
  胖指针，不是裸 `char*`；`cstr` 是 NUL 结尾的 `const char*`，只在本次调用
  内有效。返回的 `str` 由调用方用 `sinter_string_free` 释放。
- **命名**：C 符号按模块名 + 类型名 snake_case 固定（`shabi_Point` →
  `shabi_point`），不随编译器内部实例名变化；`.sinterlib` 中的类型名使用
  模块内短名（`Point`），调用方重新做模块限定。

## 3.6 async / await

```sinter
async fun fetch(id: i64): i64 {
    ret id * 2
}

async fun main(): void {
    val a = fetch(3)
    val b = fetch(4)
    println((await a) + (await b))
    async { println("scope") }
    async for i in 0..2 { println(await fetch(i)) }
}
```

- 类型：`async fun f(...): T` 的调用结果是内建 `Future<T>`（非泛型用户类型，
  不要求用户导入 `std.result`）；`await` 的结果是 `T`，`Future<void>` 的
  `await` 是 `void` 表达式。
- 上下文：`await` 只能出现在 async 函数、`async { ... }` 或 async 块内部；
  否则报 `E_AWAIT_OUTSIDE_ASYNC`。对非 `Future` 值 `await` 报
  `E_AWAIT_NOT_FUTURE`。
- `async for` / `async when` 复用普通循环与 `when` 的代码生成，`await` 可以
  出现在循环体、`when` 分支、`if::not` 和 `defer` 中。
- 默认 lowering 是**协作式 CPS 后端**：async 函数仍生成 `<fn>__body` 与返回
  `sinter_future*` 的包装器，但 future 不再各自占用 OS 线程；`sinter_future_start`
  把任务放入运行队列，`await` 在 fiber 内切换回调度器、在 `main` 内驱动队列，
  完成时唤醒等待者。`async { ... }` 在当前位置内联执行并返回已完成的 future。
  等待任意 future 的 `select` 通过 `sinter_future_select_v` 驱动调度器，不会
  忙等。因此 1000 个并发任务不会产生 1000 个线程。
- `sinter --async-backend=thread` 保留旧的 pthread 后端，仅用于调试/对照；
  默认值必须是 `cps`。
- 运行时头/源（`sinter_async_runtime.*`）只在使用 async 的工程中生成。
- 跨动态库：async 函数或 async 方法不能进入 `artifact = "shared"` 的
  `pub` 导出集合；导出阶段报 `E_EXPORT_GENERIC` 并提示导出同步包装器。
- 执行器：`std.async` 提供 `Executor`（线程池）、`newSingleThreadExecutor`、
  `spawnBlocking`；`await_timeout` / `cancel` / `ready` / `select` 由生成的
  async 运行时提供。

## 3.7 manifest features

```toml
[package]
features = ["json", "net", "dl", "libc"]
```

- `hasFeature("json")` 在 CTFE 中为真；未列出的名字为假。
- `@cfg(feature="net")` 与 `if::compilation(hasFeature("net"))` 使用同一集合，
  未命中时声明/分支（包括 `import`）不产生代码。
- 缺省 `features` 等价于 `["full"]`，旧工程行为不变；显式 `features = []`
  表示不启用可选特性。
- `std` / `simd` / `threads` 仍作为兼容的内置特性名始终可用。

## 3.8 std.dl

`std.dl` 同时提供裸接口和可诊断的插件对象：

```sinter
val p = Plugin("libplugin.so")
val f = p.symbol("run") as () -> i64
println(f())
p.reload()
```

- `dlOpen` / `dlOpenFlags` / `dlSym` / `dlSymVersion` / `dlClose` / `dlError`；
  `RTLD_LAZY` / `RTLD_NOW` / `RTLD_GLOBAL` / `RTLD_LOCAL` / `RTLD_NODELETE` /
  `RTLD_DEEPBIND` 为固定 i64 常量。
- 符号版本在 glibc 走 `dlvsym`，其他平台回退 `dlsym`（版本由调用方校验）。
- `Plugin` 在打开、解析、版本匹配、重载失败时分别抛
  `error[E_DL_OPEN]` / `error[E_DL_SYMBOL]` / `error[E_DL_VERSION]` /
  `error[E_DL_RELOAD]`，消息含加载器原文，不会静默返回空句柄。

## 4. 编译期断言与诊断

```sinter
@static_assert(1 + 1 == 2, "layout changed")
@compile_error("unsupported configuration")
```

- `@static_assert` 失败报 `E_STATIC_ASSERT`，并带消息。
- `@compile_error` 直接报 `E_COMPILE_ERROR`。
- 二者都可用于顶层或语句位置。

## 5. 诊断码

新增或使用的诊断码：

| 码 | 含义 |
|---|---|
| `E_CT_COND` | 编译期条件无法求值/无匹配分支 |
| `E_CT_LIMIT` | 编译期循环超限 |
| `E_STATIC_ASSERT` | 静态断言失败 |
| `E_COMPILE_ERROR` | `@compile_error` |
| `E_DUP_MOD` | 控制流修饰符重复 |
| `E_UNKNOWN_MOD` | 未知控制流修饰符 |
| `W_COMP_ALIAS` | 使用 `::com` 旧别名 |
| `W_DEPRECATED` | 调用废弃符号；manifest 未写 `features` 且 `import std` 时提示旧写法等价于 `features = ["full"]` |
| `W_MUST_USE` | `@must_use` 返回值被丢弃 |
| `E_REVERSE_ORDER` | `@reverse` 后使用早于声明 |
| `E_MOD_CONFLICT` | 注解组合冲突 |
| `E_LABEL` | 未知循环标签 |
| `E_FMT_SPEC` | f-string 格式非法 |
| `E_FMT` | f-string 类型与 spec 完全不匹配 |
| `E_CT_IMPURE` | CTFE 调用 `@rt_only` 或非纯函数 |
| `E_DERIVE_UNSUPPORTED` | `@derive(Hash/Ord)` 遇不支持字段 |
| `E_NAMED_DUP` / `E_NAMED_UNKNOWN` | 命名参数重复 / 未知 |
| `E_EXPORT_GENERIC` | 共享库导出集合中出现泛型声明/实例，或 async 符号 |
| `E_AWAIT_OUTSIDE_ASYNC` | `await` 出现在 async 函数或 async 块之外 |
| `E_AWAIT_NOT_FUTURE` | `await` 的操作数不是 `Future<T>` |
| `E_AWAIT_BAD_TYPE` | `await` 操作数类型无法解析 |
| `E_DL_OPEN` / `E_DL_SYMBOL` / `E_DL_VERSION` / `E_DL_RELOAD` | 动态库打开、取符号、版本符号、热重载失败（含加载器原文） |
| `E_SIMD_UNAVAILABLE` | `@simd_require` 请求的 ISA 在目标架构/CPU 上不可用 |
| `E_URING_UNAVAILABLE` | `@require_uring` 目标非 Linux，或运行时 `io_uring_setup` 失败 |
| `E_LITE_VIOLATION` | `// @lite` / std-lite 模块使用堆、线程、FS 或浮点 |
| `E_LITE_MIX` | 同一模块同时导入 `std.lite.*` 与 `std` / `std.*` |

## 6. 测试

`tests/cases/features/`、`tests/cases/deprecated/`、
`tests/cases/compile_error_bad/`、`tests/cases/static_assert_bad/`、
`tests/cases/reverse_bad/` 覆盖了本文的主要路径。
契约、derive、f-string、pragma、defer 异常路径与未实现注解分别由
`contracts/`、`derive/`、`fmt_spec/`、`unroll_simd/`、`defer_exc/`、
`comptime_warn/`、`not_implemented_bad/` 覆盖。

动态库 ABI 由 `tests/cases/shared_abi/` 覆盖：Sinter 动态库导出
`Point` / `Buffer` / 带载荷 `Color`，Sinter 消费者调用类型与方法，C 客户端
链接 `.so` 调用构造/方法/析构并读取 tag 与载荷；`abi_check.sh` 额外断言
`.sinterlib` 可独立 parse、ABI 头文件可独立编译。泛型导出闸门由
`tests/cases/shared_abi_generic_bad/` 覆盖（`E_EXPORT_GENERIC`）。

async / await 由 `tests/cases/async/` 覆盖：基本 await、并发 join、`when` /
`if::not` / 循环 / `defer` 中的 await、async 作用域块、async for、超时、
取消与 select；`async_await_bad/` 断言 `E_AWAIT_OUTSIDE_ASYNC`，
`async_export_bad/` 断言 async 共享库导出被 `E_EXPORT_GENERIC` 拒绝。
manifest features 由 `features_manifest/` 覆盖 `hasFeature`、`@cfg` 与死分支
import 裁剪；`std.dl` 由 `dl/` 覆盖插件加载、版本符号、热重载与 `E_DL_*`。
std-lite 的编译期约束由 `lite_bad/` 与 `std_lite_bad/` 覆盖
（`E_LITE_VIOLATION`），正向往返与边界由 `std_lite/` 覆盖，
`std.lite.*` 与 `std.*` 混用由 `lite_mix/` 覆盖（`E_LITE_MIX`）。
ROM 预算报告：`packages/std-lite/rom_report.sh`（输出每模块与总计字节数）。
G1 分层库的每模块正向/边界/预期错误用例位于 `tests/cases/std/<group>/`；
`tests/cases/std/simd_boundary/` 与 `std/uring_boundary/` 分别覆盖零长度、
单车道尾部以及最小 ring / 零长度 I/O / 非法 fd。

`tests/check.sh` 额外支持可选的 `expect_warn.txt`：每行都必须出现在构建日志中，
用于断言告警存在但构建仍然成功；可选 `abi_check.sh` 在构建后执行额外的
产物级断言。旧 manifest 的兼容告警由 `feature_compat_warn/` 覆盖。
`tests/cases/std/simd/` 在 x86_64 上实际执行 i32 加法和 f32 点积；
`std/simd_unavailable/` 用 `@simd_require("sve2")` 断言
`E_SIMD_UNAVAILABLE`。`std/uring/` 在支持的内核上执行 open/write/read/close，
并用非法 setup 标志断言运行时 `E_URING_UNAVAILABLE`；不支持的内核只打印
`io_uring: unsupported`。`std/uring_unavailable/` 用
`@require_uring("windows")` 断言构建期 `E_URING_UNAVAILABLE`。

测试驱动默认按 `getconf _NPROCESSORS_ONLN` 并行执行互不依赖的用例
（`SINTER_TEST_JOBS` 可覆盖），每个用例使用独立的 `$WORK/<case>` 目录并以
“源文件哈希 + 编译器哈希 + VERSION + CC”为键缓存通过结果
（`SINTER_TEST_CACHE` 可覆盖，空值可禁用增量）。目标文件编译走
`tool/cc_cache.sh`（按编译器、规范化参数、源文件和头文件内容缓存 `.o`，
`SINTER_CC_CACHE` 可覆盖），CMake 生成器在 `ninja` 可用时自动选择 Ninja，
每个用例的 `build/` 在复制后强制清理以避免陈旧产物。`tests/check_sinter.sh`
的 stage2 -> stage3 固定点仍严格串行。

未使用新语法的源码，其生成 C 与扩展前保持一致；`tests/check_sinter.sh` 的
stage2/stage3 固定点仍然逐字节比较。
