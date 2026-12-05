# Sinter LSP 能力状态

> 记录 `src/sinter-lsp` 的实际实现。LSP 只读编译器/分析结果，不修改
> `codegen` 或 `transformProgram`。
> 验收：`sh tests/check_sinter_lsp.sh "$BIN"`。

## 能力清单

| LSP 能力 | 方法 | 状态 |
|---|---|---|
| initialize / shutdown / exit | `initialize` / `shutdown` / `exit` | [已有] |
| 全量同步 | `textDocument/didOpen` / `didChange` / `didSave` / `didClose` | [已有] |
| 诊断 | `textDocument/publishDiagnostics` | [已有] |
| 文档符号 | `textDocument/documentSymbol` | [已有] |
| hover | `textDocument/hover` | [已有] |
| 跳转定义 | `textDocument/definition` | [已有] |
| 类型定义 / 实现 | `textDocument/typeDefinition` / `implementation` | [已有] |
| 引用查找 | `textDocument/references` | [已有] |
| 补全 | `textDocument/completion` | [已有] |
| 重命名 | `textDocument/rename` / `prepareRename` | [已有] |
| 语义 tokens | `textDocument/semanticTokens/full` | [已有] |
| 代码动作 | `textDocument/codeAction` | [已有] |
| 格式化 | `textDocument/formatting` / `rangeFormatting` | [已有] |
| 折叠 | `textDocument/foldingRange` | [已有] |
| 文档高亮 | `textDocument/documentHighlight` | [已有] |
| 签名帮助 | `textDocument/signatureHelp` | [已有] |
| 工作区符号 | `workspace/symbol` | [已有] |
| 配置 | `workspace/didChangeConfiguration` | [已有] |
| 拉取诊断 | `textDocument/diagnostic` / `workspace/diagnostic` | [已有] |
| 调用/类型层级 | callHierarchy / typeHierarchy | [已有] |
| 文档链接 | `textDocument/documentLink` | [已有] |
| 命令 | `workspace/executeCommand` | [已有] |

## 详细说明

### 诊断

`didOpen` / `didChange` 后由轻量只读分析器产生诊断，字段包括 `range`、
`severity`、`code`、`message`、`source: "sinter"`。诊断码与 `check.sh`
使用同一套命名；LSP 直接产生：`syntax`、`duplicate`、`import`、
`unknown-type`、`unknown-member`、`E_NOT_IMPLEMENTED`、`W_IGNORED`。

编译器仍是诊断的最终来源。以下码由编译器 `check.sh` 覆盖，LSP 不做
不完整猜测：`W_DEPRECATED`、`E_CT_COND`、`E_CT_IMPURE`、`E_FMT`、
`E_FMT_SPEC`、`W_FMT_SPEC_IGNORED`、`E_DERIVE_UNSUPPORTED`、
`E_NAMED_DUP`、`E_NAMED_UNKNOWN`。

运行时 panic 码 `E_PRE`、`E_POST`、`E_INVARIANT`、`E_BOUNDS` **不会**
由 LSP 产生。

### 跳转 / hover / 补全

- 定义支持同文件、跨文件、跨项目，返回声明 `Location`。
- hover 返回类型签名、所属类型/模块、文档注释；`@deprecated` 追加
  `**Deprecated**` 标记。
- 补全覆盖局部变量、当前文件符号、导入模块符号、模块成员、关键字、
  内置类型和代码片段；`@deprecated` 项带 LSP deprecated tag；输入
  `std.` 返回 `std.*` 模块成员补全。

### 引用 / 重命名 / 高亮

- 引用与高亮去重并限制在解析得到的相关工程内。
- `prepareRename` 只在可重命名符号上返回范围；`rename` 返回按 URI
  分组的 `WorkspaceEdit`。

### 语义 tokens

按 AST/token 映射 `namespace`、`type`、`class`、`struct`、`interface`、
`enum`、`parameter`、`variable`、`property`、`function`、`method`、
`keyword`、`comment`、`string`、`number`、`operator`。内置类型映射为
`type`，关键字映射为 `keyword`。

### 代码动作

- `Remove unused import <module>`：模块名只在 import 行出现时删除整行。
- `Add import <module>`：对 `unknown-type` 诊断解析类型所在模块并在文件
  头插入 import。

没有安全修复时返回 `[]`。

### 格式化 / 折叠

- 全文件格式化调用 `sfmt`（`formatSinterWith`），返回单个全量
  `TextEdit`；范围格式化清理行尾空白。
- 折叠覆盖函数体、类体、普通块、`embed C` 与多行注释。

### 签名帮助 / 工作区符号

- 签名帮助返回参数签名与当前参数下标。
- 工作区符号扫描所有 `.sinter` 文件，支持重名符号。

## 测试覆盖

`tests/check_sinter_lsp.sh` 断言：

- 诊断、`E_NOT_IMPLEMENTED`
- 跨文件 definition / typeDefinition / implementation
- hover 与 deprecated hover
- `std.` 补全与成员补全
- references / rename（prepareRename + WorkspaceEdit）
- semantic tokens（`keyword` + `type`）
- 两种 code action（删除未使用 import、添加缺失 import）
- formatting `TextEdit`
- foldingRange
- documentHighlight
- signatureHelp
- workspace/symbol
- C 语言诊断、定义、引用、拉取诊断、增量同步

## 约束

- 只读分析，不修改编译器 lowering。
- 只支持全量同步，不实现增量同步。
- 官方 VS Code 前端位于 `vscode-plugin/`，官方 Kate 前端位于 `kate-plugin/`，官方 CLion 前端位于 `clion-plugin/`，三者都只调用本 LSP；不提供 Zed 插件。
- 无法安全推断的请求返回 `null` / `[]`。
