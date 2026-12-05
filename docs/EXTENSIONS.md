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
| `@tailcall` 尾递归 | 同上（`tailcall`、`tailcall_boundary`、`tailcall_non_tail_bad`、`tailcall_async_bad`） |
| `@stack` 栈分配 | 同上（`stack`、`stack_boundary`、`stack_escape_bad`、`stack_too_large_bad`、`stack_conflict_bad`） |
| `@arena` 区域分配 | 同上（`arena`、`arena_escape_bad`、`arena_free_bad`） |
| `@sync` 同步 | 同上（`sync`、`sync_await_bad`、`sync_reentry_bad`） |
| v3 语义钉死 | 同上（`invariant_scope`、`post_return_forms`、`fmt_spec_mismatch`、`unroll_const`、`simd_platform`、`derive_hash_ord`、`rt_only_ctfe`、`embed_c_in_fn`、`named_args_order`） |
| v3 表达式/解构/范围 | 同上（`if_expr`、`when_expr`、`try_expr`、`trailing_lambda`、`let_destructure`、`with_block`、`range_sugar`） |
| v3 作用域函数/别名 | 同上（`apply_also`、`typealias`、`fn_ref`、`cfg_attr`、`use_alias`） |
| v3 属性访问器 | 同上（`accessor`） |
| 动态库稳定 ABI | 同上（`shared_abi`、`shared_abi_generic_bad`）；C 客户端在 `abi_check.sh` 中编译链接 |
| 内建 `bytes` 二进制类型 | 同上（`bytes`、`bytes_bad`）；`shared_abi` 覆盖 C ABI 往返 |
| std.audio | `std/audio` 正例/边界/预期错误、`std/audio_mini`、`std/audio_disabled`；feature `audio[_mini|_full]`，miniaudio 静态编入 |
| std.image | `std/image` 正例/边界/预期错误、`std/image_disabled`；feature `image`，stb 五件套静态编入 |
| std.archive | `std/archive` 正例/边界/预期错误；LZ4 1.10.0 (`lz4.c`+`lz4hc.c`) 与 Zstandard 1.5.7 单文件源码内置，无 `.so`/系统 `.a` |
| `Image` / `Pcm` ABI | `std.core.media`；`shared_abi_media` 直接导出标准视图，C 侧读取字段并双重 `_del` |
| std.simd | `std/simd`、`std/simd_boundary`、`std/simd_unavailable`（`E_SIMD_UNAVAILABLE`） |
| std.sys.uring | `std/uring`、`std/uring_boundary`、`std/uring_unavailable`（`E_URING_UNAVAILABLE`） |
| Android 平台事实 | `std.plat.android`：`isAndroid()` / `apiLevel()` / `abi()` 编译期求值；`@cfg(target_api = "24")` |
| Android 链接审计 | `sinter --print-link`：只允许 libc/liblog/libandroid/libm/libdl 以 `.so` 出现，否则 `E_ANDROID_UNSUPPORTED` |
| Android 工具链 | `tools/android/android.toolchain.cmake` + `tools/android/build.sh --probe`（NDK 28/30，ABI 四选一，API 24） |
| Android std 分支 | `std/android_asset`、`android_fd`、`android_fd_future`、`android_log`、`android_pki`、`android_process` |
| Android 静态第三方 | `tools/android/prebuilt/<abi>`（mbedTLS 3.6.7 + LZ4 1.10.0，四 ABI） |
| Android 真机冒烟 | `tools/android/device_smoke/run.sh`：asset/SAF（content:// 与 file://）/eventfd/timerfd/liblog/CA，JNI 附加线程；`--bench` 成本曲线，`--limit-test` 验证 `E_ANDROID_ASYNC_THREADS` |
| std-lite Android | `std_lite_android`、`std_lite_android_bad`；`rom_report.sh --android` |
| std 分层库 | `tests/cases/std/` 下 core/alloc/collections/iter/algo/text/io/fs/net/time/log/crypto/codec/archive/task/sync/process/sys/ffi/libc/test/diag，每组含正向、边界与预期错误 |
| async / await | 同上（`async`、`async_scale`、`async_await_bad`、`async_export_bad`）；默认 CPS 后端 |
| manifest features | 同上（`features_manifest`） |
| 运行时动态加载 | 同上（`dl`） |
| std-lite 约束 | 同上（`std_lite`、`std_lite_bad`、`lite_bad`、`lite_mix`）；独立实现、`E_LITE_VIOLATION` / `E_LITE_MIX`、ROM 报告 |
| 自举固定点 | `CC=clang sh tests/check_sinter.sh "$BIN"` |
| LSP | `sh tests/check_sinter_lsp.sh` |
| VS Code 扩展 | `vscode-plugin/`：官方前端，仅调用 `sinter-lsp`；`npm run build`、`npm test`；语法源为仓库 `tmlanguage.json` |
| Kate 插件 | `kate-plugin/`：KF6/KF5 官方前端，仅调用 `sinter-lsp`；`cmake` + `ctest`；`syntax/sinter.xml` 构建期与 `tmlanguage.json` 校验；五套 `.kateproject` 模板 |
| CLion 插件 | `clion-plugin/`：官方前端，仅调用 `sinter-lsp`；Gradle `buildPlugin`；TextMate 语法三源校验；`.sinter` 与 C/C++ 文件类型分离；五套 `.idea/` 模板 |

### 已生效

- VS Code 扩展：官方前端只连接 `sinter-lsp`，不包含第二套解析器或代码生成；
  未由服务器声明的能力（inlay hints、code lens、completion resolve）在能力面板中标注
  为 unsupported；项目脚手架提供 hello/std_only/audio_image/embedded_std_lite/android_app
  五套模板。
- Kate 插件：KTextEditor 插件只启动 `sinter-lsp`，诊断码原样显示；跳转、引用、符号、
  重命名、补全、悬停、签名帮助均由服务器返回。服务器未声明的 inlay hints / code lens
  按钮置灰并标注 unsupported。`Create Project` 生成五套模板与 `.kateproject`（不生成
  `.vscode/`），构建期校验 `syntax/sinter.xml` 与 `tmlanguage.json` 对齐；插件命令与
  服务器 `executeCommandProvider.commands` 不同名，`Reindex (LSP)` 原样透传。
- CLion 插件：`clion-plugin/` 用 IntelliJ Platform LSP API 启动 `sinter-lsp`，不注册
  第二套 parser/highlighter/PSI/索引；`.sinter` / `.sinterlib` 是独立 TextMate 文件类型，
  不与 `.c/.h` 混合。构建期把仓库根 `tmlanguage.json` 复制进插件并同时校验 Kate
  `syntax/sinter.xml`，三源关键字/类型不一致即失败；版本从 `docs/VERSION` 注入。
  新项目生成五套共享模板和 `.idea/sinter.xml`（不生成 `.vscode/` 或 `.kateproject`），
  生成后运行一次 `sinter check`；服务器未声明的 inlay hints / code lens 标注 unsupported，
  插件 Action ID 与服务器命令不同名。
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
- `@tailcall`：只允许同函数的尾调用；参数先求值到临时变量再写回参数槽并
  `goto` 函数入口，1,000,000 层递归不增长 C 栈。非尾调用、defer 活跃、
  仍有待析构局部、跨 `try`、参数取地址/被修改、`async fun`、变参或
  extern/`.sinterlib` 声明都会报 `E_TAILCALL_SITE` / `E_ANNOTATION_CONFLICT`，
  不会静默退化为普通递归调用。
- `@stack`：局部 `val`/`var` 的对象用 `alloca` 存放，作用域退出时照常调用
  `_del`，但对象带 `__stack_owned` 标记，析构器跳过 `free`；`defer` 先于
  析构执行。逃逸（返回、存入字段/容器/全局、被 lambda 捕获、跨 `await`）、
  超过大小上限（默认 8 KiB，可用 `SINTER_STACK_LIMIT` 覆盖）以及
  `@stack` + `@arena` 分别报 `E_STACK_ESCAPE` / `E_STACK_TOO_LARGE` /
  `E_ALLOC_CONFLICT`。
- `@arena`：块或函数体进入独立的区域分配器，类对象由区域一次性分配；
  块结束时先执行 `defer`/析构，再整块释放。返回、存入字段/容器/全局、
  被 lambda 捕获报 `E_ARENA_ESCAPE`；块内手动 `del` 报 `E_ARENA_FREE`；
  与 `@stack` 叠加报 `E_ALLOC_CONFLICT`。
- `@sync`：类生成 `pthread_mutex_t __sync_mu`，构造/析构初始化和销毁，
  公开方法进出加锁；方法内 `await` 报 `E_SYNC_AWAIT`，直接递归报
  `E_SYNC_REENTRY`，与 `@tailcall` 叠加报 `E_ANNOTATION_CONFLICT`。
  标在局部/字段上时存储类型为 `_Atomic`，读写为原子访问。
- 内建 `bytes`：堆拥有的二进制缓冲区（`data`/`len`/`cap`），提供构造、切片、
  `str.toBytes()` / `bytes.toString(enc)` 显式转换与幂等释放；不参与字符串插值。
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
- `std.audio` / `std.image`：header-only 的 miniaudio 0.11.26 与 stb 五件套
  直接 vendor 在对应功能目录 `packages/std/src/std/{audio,image}/`（不设仓库根部
  `third_party/`），构建时生成
  `miniaudio_impl.c` / `stb_impl.c` 的静态目标，不下载也不链接任何 `.so`。
  feature 门控：`audio` / `audio_full`（缺省，启用 `ma_engine`）、`audio_mini`
  （保留 API 但引擎调用报 `E_AUDIO`）和 `image`；显式 `features = []` 时 facade 为空、实现源
  不进入 CMake，`--print-link` 看不到厂商库。解码/编码/缩放/字体/图集
  输入输出全部走 `bytes`，结构化元数据走 `Image` / `Pcm`。miniaudio 内置
  解码覆盖 wav/mp3/flac，`std.audio.encode` 可把 16-bit PCM 编回 RIFF/WAVE；
  Vorbis 需要额外的 `stb_vorbis.c`（未纳入五件套），
  因此 Vorbis 输入明确报 `E_AUDIO`，不做静默回退。
- `std.core.media`：`Image` / `Pcm` 及借用视图 `ImageView` / `PcmView`
  （布局见 3.5）。拥有型视图析构释放 `data`，借用视图不释放；`_del` 幂等。
- `std.dl`：`dlopen` / `dlsym` / `dlclose`、`RTLD_*` 标志、带版本符号
  (`dlSymVersion`) 与可热重载的 `Plugin`；失败抛 `E_DL_OPEN` / `E_DL_SYMBOL` /
  `E_DL_VERSION` / `E_DL_RELOAD`。它是 std 中唯一允许运行时加载动态库的模块；
  `std.net.tls` 的库加载也复用它。
- `std.crypto.pki`：RSA / ECDSA 密钥生成、SHA-256 签名与验签、X.509 解析与
  （链 + 主机名 + 有效期）校验，后端为**静态链接的 mbedTLS 3.x**，
  `pkiBackend()` 返回 `"mbedtls"`。构建前端只在项目 import 该模块时加入
  `-Wl,-Bstatic mbedtls mbedx509 mbedcrypto`，未使用 crypto 的工程不受影响。
  私钥/签名使用 PEM / 原始签名字节，证书解析返回 subject/issuer/serial/有效期；
  非法密钥或证书抛 `error[E_PKI]`。
- `std.archive.lz4` / `std.archive.zstd`：与音频/图像相同的内置源码集成。
  LZ4 1.10.0（`lz4.c`、`lz4hc.c`）和 Zstandard 1.5.7 单文件实现位于
  `std/archive/vendor/`，构建前端仅在模块被 import 时把对应 `.c` 加入目标，
  不查找系统 `.a`、不加载 `.so`。`lz4Available()` / `zstdAvailable()` 为 true，
  提供 `lz4Compress` / `lz4CompressHC` / `lz4Decompress` 与
  `zstdCompress` / `zstdDecompress`，输入输出均为 `bytes`；损坏或截断数据抛
  `error[E_LZ4]` / `error[E_ZSTD]`。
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
- CTFE 求值 `std.plat.android` 时新增 `androidApiLevel()` 内置谓词（见 `sem`）；
  它只在 `if::compilation` / `@cfg` 中有效，运行时调用不是公开 API。
- `@cfg(target_api = "N")` / `@cfg(api_level = "N")` 只表达 Android API level；
  非 Android 目标该值为 `0`，因此不会误命中。
- CTFE 结果不写入 `<gen>/ctfe.cache`，也不跨构建环境复用；结果只由源码与
  `SINTER_TARGET` 决定。
- `while::compilation` 只展开能由 CTFE 求值的条件；循环体通过 AST 复制和
  `emit` 插入，复杂控制流会被拒绝或截断。
- 异常路径的 `defer` 只有在不引用 try 作用域局部变量时才安全重放；
  其余会报 `W_DEFER_EXC`。
- `@comptime fun` 目前仍生成普通运行时函数，并报 `W_COMPTIME_RUNTIME`。
- `@derive(Hash)` 生成 FNV-1a `hash(): u64`；`@derive(Ord)` 生成按字段字典序的
  `compare(other): i32`。不支持字段类型报 `E_DERIVE_UNSUPPORTED`。
- `bytes` 与 `str` 没有隐式转换：`str + bytes`、`println(bytes)`、字符串插值中的
  `bytes`、以及把 `bytes` 传给 `str` 参数都会报 `E_BYTES_TEXT`。必须显式调用
  `toString("utf8")` / `toBytes()`。`bytes.toString` 只接受 `"utf8"` / `"utf-8"`，
  并按严格 UTF-8 校验输入，不生成替换字符。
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

- `@nosync` / `@bounds` / `@check` / `@reflect` 等建议性注解仍报 `W_IGNORED`（不影响构建）。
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
| `@tailcall` | 函数 | 同函数尾调用复用当前栈帧（`goto` 回入口） |
| `@stack` | 局部 `val`/`var` | 对象存储放在 `alloca` 上，析构不 `free` |
| `@simd_require("isa", ...)` | 声明 | 目标架构/CPU 不满足时报 `E_SIMD_UNAVAILABLE` |
| `@require_uring` | 声明 | 非 Linux 目标或 Android 报 `E_URING_UNAVAILABLE`；可带目标 OS 参数 |
| `@deprecated` | 声明 | 调用点 `warning[W_DEPRECATED]` |
| `@allow_deprecated` | 块 | 块内不报弃用警告 |
| `@pre(c)` | 函数/方法 | 入口插入 `E_PRE` 检查 |
| `@post(r: T => e)` | 函数/方法 | 每个返回点插入 `E_POST` 检查 |
| `@invariant(c)` | 类型/方法 | 构造后、析构前、方法进出插入 `E_INVARIANT` 检查 |
| `@reverse` | 块/函数 | 反转顶层语句顺序 |
| `@derive(Eq/Clone/Debug/Hash/Ord)` | 类型 | 按项生成 `equals`/`copy`/`toString`/`hash`/`compare` |
| `@unroll(N)` | 循环 | 生成 `#pragma unroll N` / `#pragma GCC unroll N` |
| `@simd` | 循环 | GCC/Clang 生成 `#pragma omp simd`，MSVC 生成 `#pragma loop(hint_parallel(0))` |
| `@arena(name)` | 块/函数 | 区域分配，整块释放；逃逸/手动删除报错 |
| `@sync` | 类/字段/局部 | 类方法互斥、局部原子访问 |
| `@ct_only` | 函数 | 不生成运行时 C |
| `@rt_only` | 函数 | CTFE 调用点 `E_CT_IMPURE`；运行时调用不报 |
| `@comptime` / `comptime fun` | 函数 | 标记为编译期函数（解析/保留） |

`@arena` 的逃逸/手动释放分别报 `E_ARENA_ESCAPE` / `E_ARENA_FREE`；
`@sync` 的跨 `await`、重入、与 `@tailcall` 冲突分别报
`E_SYNC_AWAIT` / `E_SYNC_REENTRY` / `E_ANNOTATION_CONFLICT`。
`@nosync` 等建议性注解仍报 `W_IGNORED`；`@rt_only` 在 CTFE 调用点报 `E_CT_IMPURE`。
`@tailcall` / `@stack` 的误用分别报 `E_TAILCALL_SITE` / `E_STACK_LOCAL`。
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

### 2.4 `@tailcall`

```sinter
@tailcall
fun sumTo(n: i64, acc: i64): i64 {
    if n == 0 { ret acc }
    ret sumTo(n - 1, acc + n)
}
```

- 只对**同一函数**的尾位置调用生效。生成的 C 在一个临时块里求出所有实参，
  写回参数槽后 `goto __sinter_tail_entry_N`；递归路径不再包含对该函数的调用。
- 非尾位置（赋值、实参、条件等）上的自调用不是优化机会，而是错误：
  `error[E_TAILCALL_SITE]`，并说明原因（not in tail position / defer active /
  owned local pending destruction / cross-try / address of parameter / mutable
  argument dependency / inside lambda）。
- 不能与 `async fun`、泛型函数、变参函数、extern 或无函数体的 `.sinterlib`
  声明组合；这些组合报 `error[E_ANNOTATION_CONFLICT]`。`@tailcall` 放在非函数
  节点上报 `error[E_TAILCALL_SITE]`。

### 2.5 `@stack`

```sinter
fun render(): void {
    @stack val scratch = Buffer(256)
    defer flush()
    // scratch 在 defer 之后、作用域退出时析构
}
```

- 仅允许局部 `val` / `var`；放在函数、类型或字段上报
  `error[E_STACK_LOCAL]`。当前实现支持类引用类型的局部绑定；泛型实例等
  没有固定 C 布局的绑定报 `error[E_STACK_UNSUPPORTED]`，不会静默退回堆分配。
- 存储由 `SINTER_STACK_ALLOC`（GCC/Clang 的 `__builtin_alloca`）提供，对象仍
  走正常构造/析构路径。生成类结构体时追加 `__stack_owned`；`_del` 在
  `__stack_owned` 为真时跳过 `free`，因此不会释放 alloca 地址。
- 逃逸分析在 `sem` 阶段完成：返回、写入字段/容器/全局、lambda 捕获、跨
  `await` 都报 `error[E_STACK_ESCAPE]`。
- 大小上限按字段布局估算，默认 8192 字节；超过报
  `error[E_STACK_TOO_LARGE]`。环境变量 `SINTER_STACK_LIMIT=<bytes>` 可覆盖。
- `@stack` + `@arena` 报 `error[E_ALLOC_CONFLICT]`。

### 2.6 `@arena`

```sinter
fun render(): void {
    @arena("frame") {
        val a = Buffer(256)
        val b = Buffer(64)
        // 退出块时先执行 defer/析构，再一次性释放整个区域
    }
}
```

- 允许标在块或函数上；区域使用生成目录中的 `sinter_arena_runtime.c`，
  只有使用 `@arena` 的程序才会生成该文件。
- 区域内的类对象通过 `sinter_alloc0` 分配；`_del` 仍执行析构逻辑，但
  `sinter_dealloc` 对区域指针是空操作，最终由 `sinter_arena_destroy` 整块释放。
- 返回、写入字段/容器/全局、lambda 捕获报 `error[E_ARENA_ESCAPE]`；
  区域内手动 `del` 报 `error[E_ARENA_FREE]`；与 `@stack` 叠加报
  `error[E_ALLOC_CONFLICT]`。

### 2.7 `@sync`

```sinter
@sync class Counter {
    var value: i64
    Counter() { self.value = 0 }
    pub fun add(n: i64): void { self.value = self.value + n }
    pub fun get(): i64 => self.value
}
```

- 类结构体追加 `pthread_mutex_t __sync_mu`，构造函数初始化、析构函数销毁；
  公开方法在入口加锁、所有返回路径解锁。
- 默认非重入：方法直接递归调用自己报 `error[E_SYNC_REENTRY]`；方法内
  出现 `await` 报 `error[E_SYNC_AWAIT]`（跨 await 持锁不安全）。
- `@sync` 与 `@tailcall` 同用报 `error[E_ANNOTATION_CONFLICT]`。
- 标在局部变量或字段上时，存储类型加 `_Atomic`，读写为原子访问；
  普通（未标注）读写不报错，因为同一存储的访问全部来自该原子类型。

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

## 3.4 内建二进制类型 `bytes`

`bytes` 是一等内建类型，不是 `std.bytes` 里的 `ByteArray` 包装类。它的生成 C
布局固定为：

```c
typedef struct sinter_bytes {
    uint8_t* data;
    size_t   len;
    size_t   cap;
} sinter_bytes;
```

- **不是文本**：没有 NUL 结尾保证，不做 UTF-8 校验；不能用于字符串插值、`+`
  拼接或直接 `println`。与 `str` 的转换必须显式：`str.toBytes()` 复制原始字节，
  `bytes.toString("utf8" | "utf-8")` 复制并严格校验 UTF-8；非法编码名或非法
  UTF-8 序列抛 `E_BYTES_ENCODING` / `E_BYTES_UTF8`，绝不替换为 `U+FFFD`。
- **构造/访问**：`bytes(len)` 分配并清零 `len` 字节；`bytes.from(str | cstr | bytes)`
  复制输入；`len`、`data`/`ptr`、`b[i]`、`b.slice(start, end)`、`b.clone()`；
  `del b` 或运行时 `sinter_bytes_free(&b)` 幂等释放。
- **所有权**：构造/转换/切片/函数返回的 `bytes` 是拥有者；函数参数是借用，
  被调方不释放；返回借用值（参数/局部变量/字段）时自动深拷贝，返回临时值时
  转移所有权。局部变量、类字段以及表达式临时值都会在作用域结束时释放
  一次（`del` 后再清理也是安全的，因为 `free` 会把字段清零）。
- **切片边界**：`start` / `end` 必须满足 `0 <= start <= end <= len`；越界和
  负数长度抛 `E_BYTES_RANGE`，不会 clamp 或静默截断。
- **零长度**：`len == 0` 时 `data == NULL`；`toString`、切片和释放仍然安全。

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
- **字节 ABI**：`bytes` 在库边界是**按值传递的 `sinter_bytes` 结构**
  （`uint8_t* data; size_t len; size_t cap;`），非 NUL 结尾、无 `owned` 位。
  稳定导出函数：`sinter_bytes_new(int64_t)`、`sinter_bytes_from_data`、
  `sinter_bytes_from_string`、`sinter_bytes_clone`、`sinter_bytes_len`、
  `sinter_bytes_data`、`sinter_bytes_slice`、`sinter_bytes_to_string`、
  `sinter_bytes_free(sinter_bytes*)`。**布局与符号集合只允许追加**：不得改变
  字段顺序/类型，不得重命名或删除上述函数；新能力只能新增函数或新字段。
  参数按借用处理，返回的 `bytes` 归调用方所有，必须用 `sinter_bytes_free`
  释放；该析构函数幂等，重复调用安全。`bytes` 参数/返回类型不会触发
  `E_EXPORT_GENERIC`。
- **媒体视图 ABI**：`std.core.media` 的 `Image` / `Pcm` 是非泛型结构化视图，
  可直接进入 `.sinterlib` 与 C 边界。字段顺序固定：
  `Image { sinter_bytes data; int32_t w; int32_t h; int32_t channels; int32_t stride; }`，
  `Pcm { sinter_bytes data; int32_t frames; int32_t channels; int32_t sampleRate; int32_t bits; }`；
  结构体按 C 自然对齐，末尾同样带 `uint8_t __destroyed`。`stride` 单位是字节，
  `bits` 是单样本位宽。`Image` / `Pcm` 拥有 `data`，`_del` 幂等释放；
  `ImageView` / `PcmView` 是同布局的**借用**视图，析构只释放视图自身，不释放
  `data`。**布局与符号只允许追加**：不得改变字段顺序/类型，新字段只能加在
  `__destroyed` 之前并提升 ABI 版本。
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
| `E_BYTES_TEXT` | `bytes` 被隐式当作文本使用（插值、拼接、打印、`str` 参数） |
| `E_BYTES_ENCODING` | `bytes.toString` 的编码名不是 `"utf8"` / `"utf-8"` |
| `E_BYTES_UTF8` | 运行时把非法 UTF-8 字节序列转为 `str` |
| `E_BYTES_RANGE` | 负数长度或切片边界越界 |
| `E_BYTES_FROM` | `bytes.from` 的实参不是 `str` / `cstr` / `bytes` |
| `E_AWAIT_OUTSIDE_ASYNC` | `await` 出现在 async 函数或 async 块之外 |
| `E_AWAIT_NOT_FUTURE` | `await` 的操作数不是 `Future<T>` |
| `E_AWAIT_BAD_TYPE` | `await` 操作数类型无法解析 |
| `E_DL_OPEN` / `E_DL_SYMBOL` / `E_DL_VERSION` / `E_DL_RELOAD` | 动态库打开、取符号、版本符号、热重载失败（含加载器原文） |
| `E_AUDIO` | miniaudio 解码/设备/引擎/捕获失败（无设备、格式错误、越界帧） |
| `E_IMAGE` | stb 解码/编码/缩放/字体/图集失败（空数据、尺寸/stride 非法、不支持格式） |
| `E_SIMD_UNAVAILABLE` | `@simd_require` 请求的 ISA 在目标架构/CPU 上不可用 |
| `E_URING_UNAVAILABLE` | `@require_uring` 目标非 Linux（Android 也拒绝），或运行时 `io_uring_setup` 失败 |
| `E_ANDROID_UNSUPPORTED` | Android 链接行出现非 libc/liblog/libandroid/libm/libdl 的 `.so`，或 NDK 缺失 / 平台 API 不可用 |
| `E_ANDROID_ASSET` | `std.plat.android.asset` 找不到 APK 资产 |
| `E_ANDROID_SANDBOX` | `std.process.exec` 目标越出 Android app-private 沙箱 |
| `E_ANDROID_ASYNC_THREADS` | Android thread async 后端的存活 Future 达到上限（默认 256，`SINTER_ANDROID_ASYNC_THREADS` 覆盖） |
| `E_LITE_VIOLATION` | `// @lite` / std-lite 模块使用堆、线程、FS 或浮点 |
| `E_ARENA_ESCAPE` / `E_ARENA_FREE` | `@arena` 对象逃出块 / 在块内手动 `del` |
| `E_SYNC_AWAIT` / `E_SYNC_REENTRY` | 跨 `await` 持锁 / 非重入锁重入 |
| `E_TAILCALL_SITE` / `E_STACK_ESCAPE` / `E_STACK_TOO_LARGE` | 尾调用位置非法 / 栈对象逃逸 / 超过上限 |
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
`.sinterlib` 可独立 parse、ABI 头文件可独立编译。该用例同时覆盖 `bytes`
往返：Sinter 构造字节缓冲、C 读取并回传、C 侧连续调用 `sinter_bytes_free`
两次，验证布局与幂等析构。泛型导出闸门由
`tests/cases/shared_abi_generic_bad/` 覆盖（`E_EXPORT_GENERIC`）。

`bytes` 语言行为由 `tests/cases/bytes/` 覆盖：零长度、构造与 `bytes.from`、
`str.toBytes` / `bytes.toString("utf8"|"utf-8")`、切片、越界/负长度与非法
UTF-8/编码的运行时错误、`str`/`bytes` 分离；`tests/cases/bytes_bad/` 断言
字面量非法编码在编译期报 `E_BYTES_ENCODING`。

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
`std.audio` 由 `tests/cases/std/audio/`（WAV 解码、PCM 采样/DSP、设备枚举、
捕获与可选引擎）、`audio/boundary/`、`audio/expected_error/`、
`audio_disabled/` 与 `audio_mini/`（关闭 `ma_engine` 的裁剪档）覆盖；`std.image` 由 `tests/cases/std/image/`（PNG 解码、
RGBA/stride、缩放、PNG/JPG/BMP/TGA 回读、TrueType 字形、矩形图集）、
`image/boundary/`、`image/expected_error/` 与 `image_disabled/` 覆盖。
两个 disabled 用例在 `features = []` 下断言生成 C 与 CMake 不引用
`sinter_audio_*` / `sinter_image_*`、`miniaudio_impl.c` / `stb_impl.c`。
`std/archive/` 与 `archive/boundary/` 用含 `0x00`/`0xFF` 的二进制夹具验证
LZ4、LZ4HC 与 Zstandard 往返，并覆盖空缓冲与截断帧的 `E_LZ4` / `E_ZSTD`。
`shared_abi/` 另外验证本地 `Image` / `Pcm` 镜像的字段布局与双重 `_del`；
`shared_abi_media/` 直接从 `std.core.media` 导出 `Image` / `Pcm`，生成的
`.sinterlib` 自动带上 `import std.core.media`，C 客户端读取字段、调用方法、
连续两次 `_del`，证明标准媒体视图真正跨动态库 ABI。
Android 分支由 `tests/cases/std/android_asset`、`android_fd`、
`android_fd_future`、`android_log`、`android_pki`、`android_process` 覆盖，
其中 eventfd 用例真实跨线程唤醒 Future；std-lite Android 档由
`std_lite_android` 与 `std_lite_android_bad` 覆盖，ROM 报表见
`packages/std-lite/rom_report.sh --android`。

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
每个用例的 `build/` 在复制后强制清理以避免陈旧产物。整轮没有源码/编译器变化时，
worker 会批量处理多个用例以减少进程启动开销；有变化时退回小批量以保持负载均衡。
`tests/check_sinter.sh` 的 stage2 -> stage3 固定点仍严格串行。
`check_sinter.sh` 复用同一个 `SINTER_TEST_CACHE`：stage0→1/1→2 的生成 C 与
二进制按“源码树 + 编译器 + VERSION + CC”缓存，命中时只重跑对比与工具链用例；
每个 stage 的生成 C 用 `xargs -P $SINTER_STAGE_JOBS` 并行编译为目标文件后统一
链接（`ccache` 在 PATH 中时自动包住 C 编译；查看命中率用 `ccache -s`）。
`tests/bench_sinter.sh` 以全新 stage 缓存分别测串行与默认并行的墙钟和加速比，
再复用并行缓存测一次无变更增量（`WARM`）；设置 `SINTER_BASELINE_MS` 时同时
打印冷启动与增量相对该基线的降幅。本轮实测 `check_sinter.sh` 冷启动
**283,205 ms**（21/0），相对 `8f9a6c2` 的 **446,217 ms** 下降 **36.5%**；
`tests/bench_sinter.sh` 实测串行 **300,643 ms** / 并行 **285,569 ms**
（1.05x）/ 复用并行缓存的 WARM **106,365 ms**，相对基线冷启动下降
**36.0%**、增量下降 **76.2%**。串行/并行差距较小是因为 stage2 -> stage3
固定点与 stage0/1 自举本身有顺序依赖，只有生成 C 的编译和工具链项目可以并行；
因此脚本记录加速比，但以相对基线的实际降幅作为 O3 门槛。

H6 的性能判据是**吞吐比**与**全缓存增量时间**，而不是固定的绝对秒数：
`tests/bench_throughput.sh` 在同一组代表用例上分别以 `SINTER_TEST_JOBS=1`
（串行）和默认并行各跑一次全新用例缓存，要求串行墙钟 / 并行墙钟 **>= 2.5x**；
随后先跑一次全量套件填充缓存，再要求无变更的全量增量运行 **< 2s**。
本机（16 逻辑核）实测代表子集串行 67,227 ms / 并行 8,156 ms，吞吐比 **8.24x**；222 用例全缓存增量 **1,585 ms**。绝对墙钟不再作为通过条件；报告仍打印
串行/并行毫秒数与用例数，便于比较不同机器。

未使用新语法的源码，其生成 C 与扩展前保持一致；`tests/check_sinter.sh` 的
stage2/stage3 固定点仍然逐字节比较。

## 7. Android 平台适配（Task J/K）

三态严格按实际代码标注；没有真机运行验证的路径会明确写为“编译/链接已验证”。

### 已生效

- `std.plat.android`（`packages/std/src/std/plat/android.sinter`）：
  `isAndroid()`、`apiLevel()`、`abi()`、`describe()` 全部由
  `if::compilation` / `when::compilation` 在编译期折叠，生成 C 只含字面量。
- `@cfg(target_os = "android")`、`@cfg(target_api = "30")` /
  `@cfg(api_level = "30")`：值来自 `SINTER_ANDROID_API` 或
  `...-android<api>` 三元组，缺省 24；非 Android 目标为 0。
- `sinter --print-link`：Android 目标下只有
  `libc`/`liblog`/`libandroid`/`libm`/`libdl` 允许以 `.so` 出现，其他
  `-lfoo`/`libfoo.so` 报 `error[E_ANDROID_UNSUPPORTED]` 并退出非零。
- `tools/android/android.toolchain.cmake` / `build.sh`：NDK 28/30，
  `arm64-v8a`/`armeabi-v7a`/`x86_64`/`x86`，API 24，
  显式拒绝 `-static`。
- 预编译静态第三方：`tools/android/prebuilt/<abi>/lib` 提供 mbedTLS 3.6.7
  （mbedtls/mbedx509/mbedcrypto）与 LZ4 1.10.0，`-fPIC`、API 24、已 strip；
  `build_prebuilt.sh` 固定版本与 SHA256，`verify_prebuilt.sh` 对四个 ABI
  构建真实 PKI+LZ4 工程并通过 `--print-link`。
- `std.plat.android.asset`：`setContext(JavaVM*, Context)` 后
  `readAsset(name): bytes` 通过 `AAssetManager_fromJava` / `AAsset_read` 读取
  APK 资产，`listAssets(prefix)` 枚举；SAF 通过 `ContentResolver` 的
  `openInputStream` / `openOutputStream` 提供 `safReadBytes` /
  `safWriteBytes` / `safOpenInputStream` / `safDisplayName`。缺失资产报
  `E_ANDROID_ASSET`，无上下文或非 Android 报 `E_ANDROID_UNSUPPORTED`。
- `std.plat.android.fd`：`eventfdNew/Write/Read`、`timerfdNew/Set/Read`、
  `close/closeFd`；`awaitEventFd` / `awaitTimerFd` 返回由生成运行时完成的
  `Future`，host Linux 用例用真实 eventfd 唤醒验证。
- `std.log.logger`：Android 使用 `__android_log_print`（tag 为 logger 名，
  优先级映射），host 仍写 stderr；`logBackend()` 返回 `android-log` / `stderr`。
- `std.crypto.pki`：Android 读取
  `/apex/com.android.conscrypt/cacerts` 与 `/system/etc/security/cacerts`，
  `SINTER_ANDROID_CA` 可覆盖文件或目录；`certificateVerifyStrict` 在缺少
  信任库时报 `E_PKI`，`trustStoreReport` / `trustStoreLoaded` 可查询。
- `std.process.exec` Android 沙箱：`setAndroidSandbox(root)` 后 chdir 到
  app-private 根、`realpath` 限制在根内、清理 loader 环境变量、关闭继承 fd；
  API 34 使用 `posix_spawn` + `POSIX_SPAWN_CLOEXEC_DEFAULT`，更早版本
  fork/chdir/execve；越界或 shell 辅助报 `E_ANDROID_SANDBOX`。
- `std.async` 在 Android 默认且只能使用 thread 后端（bionic 没有 ucontext 的
  `getcontext/makecontext/swapcontext`）；显式 `--async-backend=cps` 报
  `E_ANDROID_UNSUPPORTED`。thread 后端默认最多 256 个存活 Future，可用
  `SINTER_ANDROID_ASYNC_THREADS` 调整，超限报 `E_ANDROID_ASYNC_THREADS`。
  真机 `tools/android/device_smoke/run.sh --bench/--limit-test` 覆盖成本曲线与
  超限诊断。
- 用例：`std/android_asset`、`std/android_fd`、`std/android_fd_future`、
  `std/android_log`、`std/android_pki`、`std/android_process` 在 host 上通过；
  asset/log/pki/process 的 Android 分支用 NDK 在 API 24/34 编译链接通过。

### 语义受限

- `apiLevel()` 枚举 21..36；未知值返回 0。`abi()` 只映射四个 NDK ABI。
- JNI/AAsset/SAF 路径只完成编译与链接验证，未在真机/模拟器执行；
  `safOpenInputStream` 只保证 file-backed provider，`listAssets` 只枚举一层。
- `std.net.tls` 仍通过 `dlopen` 找 OpenSSL；Android 没有系统 `libssl.so`，
  因此 `tlsAvailable()` 为 false，抛 `E_NOT_IMPLEMENTED`。
- Android CA 在每次验证时解析，未做进程内缓存；无系统 TLS 后端或随 APK
  打包的 BoringSSL。
- API 24–33 的 `std.process.exec` 走 fork/chdir/execve；进程组/会话/PTY
  未实现。
- Android 异步只有 thread 后端；1000 并发任务会创建线程，CPS 仅 host。
- APK 打包、instrumentation、backtrace 未验证。

### 未实现

- 系统 TLS 后端或 BoringSSL 随包。
- 真机 API 21–23 验证、SAF 的云盘 provider、APK 解压/资源热更新。
