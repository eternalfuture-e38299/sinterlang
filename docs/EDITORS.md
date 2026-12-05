# 编辑器配置

Sinter 提供 stdio LSP：`sinter-lsp`。编译安装后确保它在 `PATH` 中，或使用绝对路径
`src/sinter-lsp/build/cmake/sinter-lsp`。

本轮覆盖 Neovim、Helix、官方 VS Code 扩展（`vscode-plugin/`）、官方 Kate 插件
（`kate-plugin/`）与官方 CLion 插件（`clion-plugin/`），四者都只作为 `sinter-lsp`
前端。CLion 插件用 Gradle `buildPlugin` 构建，TextMate 语法来自仓库根
`tmlanguage.json`，项目配置写入 `.idea/`。不提供 Zed 插件。

## Neovim 0.10+

```lua
vim.lsp.config('sinter', {
  cmd = { 'sinter-lsp' },
  filetypes = { 'sinter', 'c' },
  root_markers = { 'sinter.toml', '.git' },
})

vim.filetype.add({
  extension = { sinter = 'sinter' },
})

vim.lsp.enable('sinter')
```

常用操作：

- `gd`：跳转定义
- `K`：hover
- `gr`：引用
- `<leader>rn`：重命名
- `<leader>ca`：代码动作（删除/添加 import）
- `:Format`：调用 `sinter fmt`，或把 LSP `textDocument/formatting` 绑定到格式化命令

## Kate / KWrite

```sh
cd kate-plugin
cmake -S . -B build
cmake --build build -j
(cd build && ctest --output-on-failure)
cmake --install build --prefix "$HOME/.local"
```

插件安装到 KTextEditor 的 `kf6/ktexteditor` 目录，语法定义安装到
`share/org.kde.syntax-highlighting/syntax`。重启 Kate 后从
**View → Tool Views → Sinter** 打开工具视图。KF5 使用 `-DKATE_PLUGIN_KF5=ON`。
插件只连接 `sinter-lsp`，版本从 `docs/VERSION` 注入；`.kateproject` 由项目向导生成。

## Helix 24.07+

`languages.toml`：

```toml
[language-server.sinter-lsp]
command = "sinter-lsp"

[[language]]
name = "sinter"
scope = "source.sinter"
injection-regex = "sinter"
file-types = ["sinter"]
comment-token = "//"
indent = { tab-width = 4, unit = "    " }
language-servers = ["sinter-lsp"]

[[language]]
name = "c"
language-servers = ["sinter-lsp"]
```

Helix 中 `gd` 跳转定义、`space+k` 显示 hover、`space+r` 引用、
`space+a` 代码动作、`:format` 格式化。

## 验证

```sh
"$BIN/sinter-lsp" --version   # 1.3.0
sh tests/check_sinter_lsp.sh "$BIN"
```
