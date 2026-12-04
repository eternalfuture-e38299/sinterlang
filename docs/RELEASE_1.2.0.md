# Sinter 1.2.0 发布说明

> 发布日期：2026-12-04
> 版本：`1.2.0`
> 标准库：`std 1.7.0`
> 完整变更见 [`CHANGELOG.md`](../CHANGELOG.md)。

## 重点

- LSP 完成 13 项能力：诊断、跳转定义、hover、补全、引用、重命名、语义
  tokens、代码动作、格式化、折叠、文档高亮、签名帮助、工作区符号。
- 核心诊断码与 `check.sh` 对齐；未复制的编译器专属诊断见
  [`LSP_STATUS.md`](LSP_STATUS.md)。运行时 panic 码不由 LSP 输出。
- 文档清理：只保留人类与 AI 需要的文档，删除过时/重复内容；新增
  `EDITORS.md` 与 `LSP_STATUS.md`。
- 网站 Playground 增加 16 个示例（覆盖要求的 12 类）与分级学习路径，
  WASM 使用 1.2.0 编译器重建。
- 版本号：1.1.1 → 1.2.0；标准库 `std` 1.6.0 → 1.7.0。

## 下载

发布包位于源码树 `build/` 目录。每个 zip 包含：

```text
sinter
sinterd
sinter-lsp
install.sh
packages/std/
LICENSE
VERSION
README.txt
```

| 平台 | 架构 | 文件 | 大小 | SHA-256（前 16 位） |
| --- | --- | --- | ---: | --- |
| Linux | x86_64 | `linux.x64.zip` | 714 KB | `25be15a2832a42e0` |
| Linux | x86 | `linux.x86.zip` | 895 KB | `37c3b579a6893c26` |
| Linux | arm64 | `linux.arm64.zip` | 683 KB | `272eccb4fc178ca9` |
| Linux | arm | `linux.arm.zip` | 1448 KB | `c0070aa092c30765` |
| Windows | x86_64 | `windows.x64.zip` | 1385 KB | `d57b231d1772402c` |
| Windows | x86 | `windows.x86.zip` | 1677 KB | `45154c471ec9a263` |
| Windows | arm64 | `windows.arm64.zip` | 1191 KB | `99fdbee3e75b0f85` |
| macOS | x86_64 | `macos.x86.zip` | 805 KB | `2df58c84265026ce` |
| macOS | arm64 | `macos.arm64.zip` | 692 KB | `057bce6eb3429414` |
| Android / Termux | arm64 | `android.arm64.zip` | 689 KB | `22729d83b863a959` |
| Android / Termux | arm | `android.arm.zip` | 1451 KB | `edaddadfbe21eafa` |
| Android / Termux | x86_64 | `android.x64.zip` | 732 KB | `9d33b482accb94fc` |
| Android / Termux | x86 | `android.x86.zip` | 877 KB | `4a5a3b86a8a8b33d` |

完整哈希见 `build/SHA256SUMS`。校验：

```sh
cd build
sha256sum -c SHA256SUMS
```

## 安装

桌面平台：

```sh
unzip linux.x64.zip -d sinter && cd sinter
sh install.sh --prefix "$HOME/.sinter"
export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.7.0"
sinter --version        # sinter 1.2.0
sinter-lsp --version    # 1.2.0
```

Termux / Android：

```sh
unzip android.arm64.zip -d sinter && cd sinter
sh install.sh --prefix "$PREFIX"
export PATH="$PREFIX/bin:$PATH"
sinter --version
```

从源码安装：

```sh
git clone https://github.com/eternalfuture-e38299/sinterlang.git
cd sinterlang
sh install.sh
```

## LSP

1.2.0 的 LSP 已覆盖任务要求的 13 项能力，并保持全量同步：

- 诊断、文档符号、hover、定义、引用、补全、重命名
- 语义 tokens、代码动作、格式化、折叠、文档高亮、签名帮助、工作区符号

`tests/check_sinter_lsp.sh` 对每项能力都有断言。编辑器配置见
[`EDITORS.md`](EDITORS.md)。

诊断边界：

- LSP 直接输出语法、重复声明、导入、未知类型/成员、`E_NOT_IMPLEMENTED`、
  `W_IGNORED` 等诊断。
- `W_DEPRECATED`、`E_CT_COND`、`E_CT_IMPURE`、f-string、`@derive`、命名参数等
  编译器专属诊断仍以 `check.sh` 为准，详见 `LSP_STATUS.md`。
- 运行时 panic 码 `E_PRE`、`E_POST`、`E_INVARIANT`、`E_BOUNDS` 不由 LSP 输出。

## 网站

- Playground 共 16 个示例，覆盖 hello、fib、match、if/when/try 表达式、
  lambda、契约、derive、f-string、编译期分支、C 互操作、deprecated、
  sinterlib 等。
- 新增 `site/learn/` 分级学习路径，链接到 `LANGUAGE.md`、`EXTENSIONS.md`、
  `SELFHOST.md`、`LSP_STATUS.md` 和 `EDITORS.md`。
- `site/wasm/sinter_wasm.wasm` 使用 1.2.0 编译器重建，`site/std-sources.js`
  同步重新生成。

## 验证

```sh
BIN=${BIN:-src/sinter/build/cmake/sinter}
sh tests/check_sinter_lsp.sh "$BIN"
CC=clang sh tests/check.sh "$BIN"
CC=clang sh tests/check_sinter.sh "$BIN"
CC=clang sh tests/cross.sh
```

本次发布验证结果：

- `tests/check_sinter_lsp.sh`：PASS
- `tests/check.sh`：95/95 PASS
- `tests/check_sinter.sh`：19/19 PASS，stage2/stage3 生成 C 逐字节一致
- `tests/cross.sh`：6 个目标 × `sinter`/`sinterd`/`sinter-lsp` 全部 PASS
- `langfix` / `modern` / `sugar` 生成 C 与旧编译器一致
- Linux x86_64 发布包内 `sinter`、`sinterd`、`sinter-lsp` 均为 `1.2.0`

## 构建发布包

```sh
SINTER=/path/to/sinter sh tool/build_release.sh
cd build
sha256sum *.zip | sort -k2 > SHA256SUMS
```

`tool/build_release.sh` 默认构建 13 个平台/架构；也可以只构建指定目标：

```sh
sh tool/build_release.sh linux.x64 macos.arm64 windows.x64
```

## 已知边界

- LSP 只做全量同步，不实现增量同步。
- 轻量 LSP 分析器不复制全部编译器诊断；以 `check.sh` 为准。
- 不提供 VS Code / Zed / JetBrains 插件。
- 不修改编译器 `codegen` / `transformProgram`。
- Android 包是标准 PIE 可执行文件，仅依赖 bionic 的 `libc.so` / `libm.so` /
  `libdl.so`，可直接在 Termux 中运行。

## 升级注意

- `VERSION`、编译器、`sinterd`、`sinter-lsp` 统一为 `1.2.0`。
- 标准库独立版本为 `1.7.0`；项目依赖请使用 `std = "1.7.0"`。
- 旧版 `docs/RELEASE_1.1.0.md` 已删除，1.1.0 变更保留在 `CHANGELOG.md`。
- 旧版 `docs/DOGFOOD.md` 已删除，其结论已并入本发布说明与开发记录。
