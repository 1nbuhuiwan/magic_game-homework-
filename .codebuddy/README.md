# .codebuddy/ —— CodeBuddy 项目规则配置

本目录是给 CodeBuddy（腾讯云 AI 代码助手 / CodeBuddy IDE）使用的项目级 AI 规则配置，和根目录 `AGENTS.md`、`review/`、`skills/` 保持一致。

## 结构

| 路径 | 作用 | 生效方式 |
| --- | --- | --- |
| `.codebuddy/rules/00-project.md` | 项目总则：命令、完成定义、红线 | `alwaysApply: true`（始终加载） |
| `.codebuddy/rules/10-gdscript.md` | GDScript 编码/架构约束 | `globs: **/*.gd`（编辑 GDScript 时加载） |
| `.codebuddy/rules/20-tests.md` | 测试套件写法/基线 | `globs: tests/**, tools/*_test.py` |
| `.codebuddy/rules/30-docs.md` | 文档/索引/术语/链接 | `globs: **/*.md, docs/**` |
| `.codebuddy/rules/40-security.md` | 路径/输入/凭据/依赖/提示词注入 | `globs: tools/**, scripts/core/save_system.gd, scripts/core/temple_progress.gd, .codebuddy/**, skills/**` |

## 规则文件约定
- 每个规则文件是 Markdown + YAML 前置元信息：`description`（说明适用范围）、`globs`（适用的文件通配，逗号分隔）、`alwaysApply`（是否始终生效）。
- 规则只写**可执行约束**（命令、目录、禁止事项、检查项），不写空泛口号；示例路径必须真实存在（`make check` 会检查 Markdown 链接与 `res://` 路径）。
- 规则来源单一：细节规范在根 `AGENTS.md`（操作手册）、`review/`（评审规范）、`skills/`（技能）、各模块 `AGENTS.md`；这里只做 CodeBuddy 可消费的摘要并指向原文，改规则时两边同步。
- 不在规则文件里放任何密钥/令牌/真实账号；本目录不存放 MCP 密钥。
