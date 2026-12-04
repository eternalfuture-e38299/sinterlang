# std.algorithm 吃狗粮记录

## 范围

只改 `packages/std/src/std/algorithm.sinter`，不改编译器。每次改动后跑
`tests/check.sh` / `tests/check_sinter.sh` 固定点。

## 行数

| 项目 | 行数 |
|---|---:|
| 重构前 | 300 |
| 重构后 | 300 |

最终净变化 0 行（`git diff --stat` 为 6 insertions / 6 deletions，集中在
`takeIf` / `takeUnless`）。

## 实际保留的改动

- `takeIf<T>`：`if (pred(v)) { ret v } ...` 改为 `when (pred(v))` 表达式。
- `takeUnless<T>`：同样的 `when` 表达式。
- 两处都是 5 行 -> 5 行，主要收益是分支形式统一，不是减少行数。

## 尝试后回滚的改动

| 函数 | 尝试 | 结果 |
|---|---|---|
| `all<T>` | `=> none<T>(xs, fun (v: T): bool => !pred(v))` | 泛型 lambda 参数类型未单态化，生成 `__lambda( v_v)` 缺类型；回滚 |
| `count<T>` | `=> countIf<T>(xs, fun (x: T): bool => x == v)` | 同类泛型 lambda 问题，并引用不到外层 `v`；回滚 |
| `allEqualI64` | 用 `all<i64>` + 捕获 `xs` 的 lambda | lambda 捕获 `xs` 后调用 `xs.get(0)` 报 `method call needs a class object`；回滚 |

这些回滚说明：当前尾 lambda 对泛型参数和外部捕获的支持仍有限，不能在
泛型标准库函数里安全替代显式循环。

## 未使用的特性

- 隐式 `it`：parser 把尾 lambda 的 `it` 固定为 `i64`，泛型 `(T) -> bool`
  场景不安全。
- `apply` / `also`：算法函数没有自然的接收者链，使用会降低可读性。
- `let` 解构：这些函数没有多字段返回值。
- `typealias`：没有足够长的重复类型需要命名。

## 固定点

- `CC=clang sh tests/check.sh /tmp/opencode/bin5/sinter`：95 pass / 0 fail。
- `CC=clang sh tests/check_sinter.sh /tmp/opencode/bin5/sinter`：19 pass / 0 fail，
  stage2/stage3 生成 C 逐字节一致。
- `tests/cases/vector` build --run：PASS。

## 可读性评分

3 / 5。`when` 表达式让两个 scope helper 的分支更统一，但整体行数和结构变化
很小；泛型 lambda 的限制使更大规模的替换不可行。

## 结论

行数减少为 0%，远低于 20% 门槛。按任务规则：

> 新特性在 std 上收益不足，暂不重构编译器热点，精力转向生态建设。

因此不进入第五步的编译器热点重构。
