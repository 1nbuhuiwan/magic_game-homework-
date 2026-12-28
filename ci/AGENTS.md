# ci/ · 持续集成配置约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/00-总则与流程.md](../review/00-总则与流程.md)。

## 内容
- `tests.yml`：完整的 GitHub Actions workflow（push/PR/dispatch 触发，Ubuntu + Godot 4.7.2 无头：checkout → 安装/缓存 Godot → `make import` → `make check` + `make test`）。
- **为什么不在 `.github/workflows/`**：推送 workflow 文件需要带 `workflow` scope 的 GitHub token，当前常用 token 没有该 scope（会被 GitHub 拒绝）。启用方法写在 `ci/tests.yml` 文件头：
  ```bash
  mkdir -p .github/workflows && cp ci/tests.yml .github/workflows/tests.yml
  gh auth refresh -s workflow   # 或换有 workflow 权限的 token
  git add .github/workflows/tests.yml && git commit -m "启用 CI" && git push
  ```

## 约束
- 所有 `uses:` 的 action 必须 **pin 到 commit SHA**（附 `# vX.Y.Z` 注释）；`make check` 的 `ci-pins`（`tools/check_ci_pins.py`）会校验，不许改成 `@v4` 这类 tag。
- 改动 `tests.yml` 时保持 `ci/tests.yml` 与启用说明一致；不要提交没有证据的"假 CI"配置，不要删除 `push`/`pull_request` 触发。
- CI 命令与本地 `make ci` 保持一致（`check` + 全量 `test`）；不要依赖本机专属路径（macOS 默认 `GODOT` 用 `GODOT ?=` 可覆盖；CI 里用环境变量/安装路径）。
- 启用了 `.github/workflows/` 后，本目录仍保留副本作为来源（改一边记得同步另一边，或改成符号链接/文档说明）。
- 不提交任何 token / secret；CI 不打印凭据；不执行外部下载的未固定版本脚本。
