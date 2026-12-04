# Sinter LSP 能力状态

> 本文记录 `src/sinter-lsp` 当前实际实现，不把“协议支持”写成“功能完整”。
> 编译器是诊断的最终来源；LSP 只做轻量、只读分析。
> 验收：`sh tests/check_sinter_lsp.sh "$BIN"`。

## 总览

| 能力 | 状态 | 说明 |
|---|---|---|
| initialize / shutdown / exit | 已有 | 标准生命周期 |
| 全量同步 didOpen/didChange/didSave/didClose | 已有 | `textDocumentSync: 2` |
| publishDiagnostics | 已有 | 轻量分析器；见下方诊断码对齐 |
| documentSymbol | 已有 | 跨文件工程符号 |
| workspace/symbol | 已有 | 支持重名符号 |
| hover | 已有 | 含类型、签名、std 文档、Deprecated 标记 |
| definition / typeDefinition / implementation | 已有 | 支持跨项目 |
| completion | 已有 | 成员、导入、局部、符号、关键字、类型、代码片段、deprecated tag |
| signatureHelp | 已有 | 参数与当前参数高亮 |
| references / documentHighlight | 已有 | 工程范围、去重 |
| prepareRename / rename | 已有 | `WorkspaceEdit`，限制在相关工程 |
| semanticTokens/full | 已有 | legend 覆盖声明、类型、成员、关键字、注释、字符串、数字、运算符 |
| formatting / rangeFormatting | 已有 | 全文件走 `formatSinterWith`；范围格式化只清理行尾空白 |
| foldingRange | 已有 | 块、导入、注释折叠 |
| documentLink | 已有 | 模块/文件路径 |
| callHierarchy / typeHierarchy | 已有 | incoming/outgoing、父子类型 |
| textDocument/diagnostic | 已有 | 拉取诊断 |
| workspace/diagnostic | 已有 | 工作区诊断 |
| codeAction | 已有（最小） | 删除未使用 import；为 unknown-type 添加 import |
| executeCommand | 已有 | 当前无公开命令 |

## 分阶段结论

### P0：诊断、定义、悬停、补全

四项均已有实现和 LSP 脚本断言。定义支持同文件、跨文件、跨项目；悬停包含
`@deprecated` 信息；补全包含成员、导入、标准库符号。

### P1：引用、重命名、语义 token、code action、格式化

全部已有。`codeAction` 只提供两个保守、可验证的 quickfix：

- `Remove unused import <module>`：扫描 AST 的 `Import` 节点，模块名在文档中只出现在
  导入行时，删除整行。
- `Add import <module>`：仅当 `unknown-type` 诊断中的类型能在工作区唯一解析时，
  在文件头插入 `import <module>`。

没有可用修复时返回 `[]`，不伪造 action。

### P2：折叠、高亮、签名帮助、工作区符号

全部已有，并有检查脚本覆盖。另外还实现了调用层级与类型层级。

## 诊断码对齐

LSP 的 `Diagnostic.code` 与 `check.sh` 的 Sinter 诊断码使用同一套命名。当前轻量分析器
会直接产生：

| 码 | 触发 |
|---|---|
| `syntax` | 词法/语法错误 |
| `duplicate` | 重复声明 |
| `import` | 无法解析的模块 |
| `unknown-type` | 未知类型 |
| `unknown-member` | 类型没有该成员 |
| `E_NOT_IMPLEMENTED` | `inline fun`、`break value`、委托属性、扩展属性、联合类型、指针糖、`@tailcall`/`@stack`/`@arena` |
| `W_IGNORED` | `@sync`/`@nosync`/`@bounds`/`@no_bounds`/`@check`/`@reflect`/`@no_reflect` |

运行时 panic 码 `E_PRE`、`E_POST`、`E_INVARIANT`、`E_BOUNDS` **不会**由 LSP 产生；
它们只在编译产物运行时出现。

以下编译器诊断目前由 `check.sh`/编译器负责，轻量 LSP 分析器尚未复制，以免产生
与编译器不一致的误报：

`W_DEPRECATED`、`E_CT_COND`、`E_CT_IMPURE`、`E_FMT`、`E_FMT_SPEC`、
`W_FMT_SPEC_IGNORED`、`E_DERIVE_UNSUPPORTED`、`E_NAMED_DUP`、`E_NAMED_UNKNOWN`。

`@deprecated` 目前在悬停中显示；调用点诊断仍以编译器为准。

## 测试覆盖

`tests/check_sinter_lsp.sh` 现覆盖：

- 单文件诊断、documentSymbol、hover、deprecated hover
- 跨项目 definition/typeDefinition、workspace symbols、signatureHelp
- references、rename、implementation/type hierarchy、completion、semantic tokens
- document links、call hierarchy、多编辑 didChange
- C 语言诊断、定义、引用、拉取诊断、增量同步
- `E_NOT_IMPLEMENTED` 诊断
- `Remove unused import` code action

## 约束

- 只读调用编译器现有能力，不修改 `codegen`/`transformProgram`。
- 只支持全量同步；未实现增量同步。
- 不提供 VS Code、Zed、JetBrains 插件。
- 未实现或无法安全推断的请求返回 `null`/`[]`，不返回猜测结果。
