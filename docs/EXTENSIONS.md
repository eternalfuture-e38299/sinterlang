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
  `@constructor`、`@destructor`、`@unroll`、`@simd`。
- 元注解：`@deprecated` / `@allow_deprecated`、`@reverse`、`@derive(Eq|Clone|Debug|Hash|Ord)`、
  `@ct_only`、`@static_assert`、`@compile_error`。
- f-string 宽度/精度/进制：生成 `snprintf` 辅助调用。
- 动态库 ABI：`artifact = "shared"` 的 `.sinterlib` 导出 `pub class` / `struct` /
  `data class` / `enum`（含带载荷枚举），并生成布局稳定的 C 头文件、构造/析构签名、
  方法表序号、枚举 tag 常量与 case 名字符串表。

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
| `W_DEPRECATED` | 调用废弃符号 |
| `W_MUST_USE` | `@must_use` 返回值被丢弃 |
| `E_REVERSE_ORDER` | `@reverse` 后使用早于声明 |
| `E_MOD_CONFLICT` | 注解组合冲突 |
| `E_LABEL` | 未知循环标签 |
| `E_FMT_SPEC` | f-string 格式非法 |
| `E_FMT` | f-string 类型与 spec 完全不匹配 |
| `E_CT_IMPURE` | CTFE 调用 `@rt_only` 或非纯函数 |
| `E_DERIVE_UNSUPPORTED` | `@derive(Hash/Ord)` 遇不支持字段 |
| `E_NAMED_DUP` / `E_NAMED_UNKNOWN` | 命名参数重复 / 未知 |
| `E_EXPORT_GENERIC` | 共享库导出集合中出现泛型声明或泛型实例 |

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

`tests/check.sh` 额外支持可选的 `expect_warn.txt`：每行都必须出现在构建日志中，
用于断言告警存在但构建仍然成功；可选 `abi_check.sh` 在构建后执行额外的
产物级断言。

未使用新语法的源码，其生成 C 与扩展前保持一致；`tests/check_sinter.sh` 的
stage2/stage3 固定点仍然逐字节比较。
