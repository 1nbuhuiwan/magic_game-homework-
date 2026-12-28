# tools/ · 开发工具与检查脚本约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/04-安全与数据.md](../review/04-安全与数据.md)。

## 内容分工
- **美术/场景生成器**：`gen_*.py`（Pillow / numpy；如 `gen_ult_icons.py`、`gen_ult_wave.py`、`gen_art*.py`）；生成物落 `assets/` 对应目录并随 `.import` 提交。
- **静态检查**（`make check` 各步的实现）：
  - `check_terms.py` 术语（旧称黑名单；历史/旧版横幅豁免）
  - `check_docs.py` 文档相对链接、反引号 `res://` 路径、`docs/README.md` 索引、`tests/README.md` 接缝表
  - `check_style.py` BOM/LF/末尾换行/行尾空白（规则对齐 `.editorconfig`；跳过 `assets/`、`.godot`、`build`、`.venv-art`）
  - `check_ci_pins.py` CI action 必须 pin 到 commit SHA
  - `check_scripts.tscn/.gd` GDScript 全量编译（`make lint-scripts`）
- **截图/预览探针**：`_*.tscn/.gd`（如 `_uishot.tscn`、`_mapshot.tscn`、`_mapedge.tscn` 被 `make shots` 调用）；临时探针用完**删除**。
- **Python 单测**：`*_test.py`（`unittest`）被 `tests/run.sh` 自动发现并计入基线（如 `_feishu_docs_test.py`、`_feishu_sync_test.py`）。
- **飞书同步**：`feishu_docs.py`、`feishu_transport.py`、`feishu_sync.config.json`、`feishu_sync.example.json`、`feishu_sync.py`（本地脚本，可能未跟踪）；说明见 `../docs/process/飞书同步说明.md`。**未经用户要求不要实际同步/推送**；本地状态 `feishu_sync.json` 已 gitignore，绝不提交。
- **作业材料工具**：`code_stats.py`、`test_coverage_estimate.py`、`security/run_security_scan.sh`、`security/prompt_injection_scan.py`、`security/gdscript_rules.yaml`。
- 依赖：`requirements.txt` 固定 `Pillow==13.0.0`（仅工具链用，不进游戏包）。venv 为 `.venv-art/`（gitignored）。

## 约束
- 工具只读或写 `user://` / `build/` / `docs/`；**测试（`tools/*_test.py`）不写仓库**。
- 不 `git add -A`；生成的大图/临时文件不入库；探针脚本用完删除（含 `.gd.uid`）。
- 外部网络请求只允许 `https://`（`feishu_transport.py`、`feishu_docs.py` 已有前缀校验，不放宽）；不打印/提交 token、secret、folder token。
- 工具脚本用 `python3` 标准库 + `requirements.txt` 里的依赖；新脚本在文件头写用法（`用法：python3 tools/xxx.py`）。
- 新增检查脚本接进 `Makefile` 的 `check` 链（如适用）并保证 `make check` 全绿；改 `docs/` 生成物要同步 `docs/README.md` 索引（或祖先目录已列出）。
- 安全扫描输出在 `docs/process/security/raw/`（工具真实输出，提交入库；`scan-meta.txt` 记录时间与工具版本）；`bash tools/security/run_security_scan.sh` 可复现。
- 修改 `tools/` 下 Python 后跑 `bash tools/security/run_security_scan.sh`（bandit）与相关 `tools/*_test.py`。

## 常用命令
```bash
python3 tools/check_docs.py -v
python3 tools/check_terms.py -v
python3 tools/check_style.py -v
make check
bash tools/security/run_security_scan.sh
python3 tools/code_stats.py
python3 tools/test_coverage_estimate.py
```
