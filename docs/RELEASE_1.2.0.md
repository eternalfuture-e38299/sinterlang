# Sinter 1.2.0 发布说明

> 版本：`1.2.0`；标准库 `std`：`1.7.0`。
> 完整变更见 [`CHANGELOG.md`](../CHANGELOG.md)。

## 重点

- LSP 完成 13 项能力：诊断、跳转定义、hover、补全、引用、重命名、语义
  tokens、代码动作、格式化、折叠、文档高亮、签名帮助、工作区符号。
- 核心诊断码与 `check.sh` 对齐；未复制的编译器专属诊断见 `LSP_STATUS.md`。
  运行时 panic 码不由 LSP 输出。
- 文档清理：删除过时/重复文档，新增 `EDITORS.md` 与 `LSP_STATUS.md`。
- 网站 Playground 增加 16 个示例（覆盖要求的 12 类）与分级学习路径，WASM 使用 1.2.0 重建。
- 版本号：1.1.1 → 1.2.0；`std` 1.6.0 → 1.7.0。

## 验证

```sh
BIN=${BIN:-src/sinter/build/cmake/sinter}
sh tests/check_sinter_lsp.sh "$BIN"
CC=clang sh tests/check.sh "$BIN"
CC=clang sh tests/check_sinter.sh "$BIN"
CC=clang sh tests/cross.sh
```

固定点：`check_sinter.sh` 19/19，stage2/stage3 生成 C 逐字节一致。

## 编辑器

Neovim / Helix 配置见 [`EDITORS.md`](EDITORS.md)。

## 已知边界

- LSP 只做全量同步，不实现增量同步。
- 轻量 LSP 分析器不复制全部编译器诊断；以 `check.sh` 为准。
- 不提供 VS Code / Zed / JetBrains 插件。
- 不修改编译器 `codegen` / `transformProgram`。
