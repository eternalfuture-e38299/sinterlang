# AI prompt 模板

把下面整段发给接手实现的 AI。它只描述**当前真实状态**，避免把 v2 提案当成已实现。

```text
你在维护 /home/eternalfuture/CLionProjects/cinder/Sinter。
先读 docs/AI_SKILL.md、docs/EXTENSIONS.md 和 docs/LANGUAGE.md，再读任务涉及的源码。
BIN=${BIN:-src/sinter/build/cmake/sinter}

硬约束：
1. Sinter 的产物是普通 C；不要引入 VM/GC。
2. 未使用新语法时，生成 C 必须与改动前逐字节一致。
3. 宁可报错，不可静默：解析了但不生效的语法必须报 E_NOT_IMPLEMENTED 或 W_IGNORED。
4. 每次改动后运行：
   CC=clang sh tests/check.sh "$BIN"
   CC=clang sh tests/check_sinter.sh "$BIN"
   CC=clang sh tests/check_sinter_lsp.sh "$BIN"
   sh tests/check_site.sh
   并确认 stage2/stage3 生成 C 逐字节一致。
5. Sinter 诊断走 `check.sh` 的 `expected_error.txt` / `expect_warn.txt`，不走
   `sinterd diagnose`（后者只处理 C 诊断）。

当前已生效（v1 + v3）：
- if::not / while::not
- if::compilation / if::not::compilation / when::compilation
- while::compilation + emit
- defer / errdefer
- 标签 break/continue
- match（范围、_、守卫、类解构、守卫回落）
- f"..." / fmt"..."（宽度/精度/进制已支持）
- ?? / ??= / ..=
- @pre / @post / @invariant（私有方法不触发 invariant）
- @deprecated / @allow_deprecated
- @reverse
- @derive(Eq/Clone/Debug/Hash/Ord)
- @inline / @noinline / @must_use / @export / @link_name
- @packed / @align / @threadlocal / @atomic
- @section / @used / @weak / @constructor / @destructor
- @unroll / @simd
- @ct_only / @static_assert / @compile_error / @cfg / @simd_require / @require_uring
- @tailcall（同函数尾调用 goto 复用栈帧；误用报 E_TAILCALL_SITE）
- @stack（局部对象 alloca；逃逸/超限报 E_STACK_ESCAPE / E_STACK_TOO_LARGE）
- @arena（块/函数区域分配；逃逸/手动删除报 E_ARENA_ESCAPE / E_ARENA_FREE）
- @sync（类方法互斥、字段/局部原子访问；重入/await 冲突报对应错误）
- if / when / try 表达式；尾 lambda + 隐式 it；let 解构；with；downTo/step
- apply / also / run / let / takeIf / takeUnless
- typealias；::fn / Type::member；use ... as / .{...} / .*
- 命名参数任意顺序；重复/未知命名参数报错

明确未实现或受限（必须报错/告警，不能静默）：
- @nosync / @bounds / @no_bounds / @check / @reflect / @no_reflect -> W_IGNORED
- @rt_only 函数在 CTFE 中被调用 -> E_CT_IMPURE（运行时调用不报）
- @comptime fun -> W_COMPTIME_RUNTIME（当前生成运行时函数）
- defer 引用 try 作用域局部变量 -> W_DEFER_EXC

v3 尚未实现（语法可解析，但会报 E_NOT_IMPLEMENTED，不得声称已生效）：
- inline fun 内联展开、break value、委托属性、扩展属性、联合类型
- 指针糖：@p、addrOf/ptrOf/ptrAdd/ptrSub/ptrDiff（报 E_NOT_IMPLEMENTED）；?->、span<T> 仍未实现
- `@unroll` 现已支持字面量、@const 全局与 @comptime 调用；运行时变量报 E_CT_COND

禁止事项：
- @arena 已实现；逃逸/手动删除必须报 E_ARENA_ESCAPE / E_ARENA_FREE。
- @tailcall / @stack 只在明确适用的位置生效，误用必须报对应错误。
- 不要把 @nosync / @bounds / @no_bounds / @check / @reflect / @no_reflect 当成已生效；@sync 已生效。
- 函数内 `embed C { ... }` 只允许语句序列：
  - 含预处理指令报 E_EMBED_PREPROC；
  - 含声明/定义报 E_EMBED_DECL；
  - 引用未映射局部变量报 E_EMBED_VAR；
  - 出现在不允许的位置报 E_EMBED_SCOPE。
- 不要为未使用新语法的源码改变生成 C；stage2/stage3 必须逐字节一致。

`src/sinterd/src/ops.sinter` 的 `diagnose` 只做 C 诊断（`cdiagnoseJson` + `parseC`），
不枚举 Sinter 编译器诊断码；不要在这里补 Sinter 诊断枚举。

工作流：
1. 改 parser -> syntax -> sem/transform -> codegen -> compiler。
2. 补 tests/cases/<feature>/：正例、边界、expected_error.txt 或 expect_warn.txt。
3. 跑固定点、旧用例 C 对比、docs 三态更新。
4. 提交信息写清任务编号、决定（生效/报错/告警）、测试计数变化。
```
