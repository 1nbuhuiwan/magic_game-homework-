# tests/ · 自动测试约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/02-测试规范.md](../review/02-测试规范.md)。接缝表：[README.md](README.md)（每个套件覆盖什么、不覆盖什么）。

## 目录结构
- `suites/<能力>_test.tscn` + 同名 `.gd`（+ Godot 生成的 `.gd.uid`）：**一个能力一个套件**，`tests/run.sh` 自动发现，不需要登记。
- `support/`：测试辅助（`screenshot.gd` 的 `Shot.shot(self, "user://xxx.png")` 等）。
- `run.sh`：唯一入口。发现 `tests/suites/*_test.tscn` 与 `tools/*_test.py`；每个套件前备份并清空 `user://` 的存档/圣殿进度、跑完恢复；把实际断言条数和 `baseline.tsv` 比较；日志写 `tests/.artifacts/`（gitignored）。
- `baseline.tsv`：每个套件期望的断言条数；**只由 `make baseline` / `bash tests/run.sh --update-baseline` 生成**。

## 输出契约（硬约束）
- 每条断言一行：`TEST PASS  <说明>` 或 `TEST FAIL  <说明>`（两个空格）。
- 结尾必须 `print("PROBE DONE fails=" + str(_fails))` 再 `get_tree().quit()`。
- 套件是 `extends Node` 场景；入口 `_ready()` 用 `_run.call_deferred()`。
- 只断言可重复的接缝结果；截图不是断言的一部分；headless 下不依赖渲染。

## 写法
- **只打接缝**：调用方和测试走同一接口（关卡场景、`HeroStats`、`Skills`、`SpellBook`、`GameState`、`SaveSystem`、`TempleProgress`、`EventBus`、组 `enemy`/`player`）。不摸私有字段（`_xxx`）做断言——拿不到就加公开查询方法。
- 期望值来自规格/手算（例：`hero_ult_test` 的 150×2=300），不要用被测函数自己算。
- **全局状态复位**：`GameState.reset_all()`、`HeroStats.setup(id)`、`PlayerEffects.set_swimming(false)`、`PlayerEffects.set_zone(1.0, 1.0)`、`TempleProgress.cleared.clear()`、`Skills.reset()`。
- **切场景用 holder**：`var holder := Node.new(); get_tree().root.add_child(holder); get_tree().current_scene = holder`（避免 `change_scene` 打断当前测试）。
- **去抖动**：计时用 `create_timer(略大于冷却)`；移动/翻转用物理帧（`skeleton_test.gd`）；按键用 `Input.action_press()` + await 几帧后断言、`action_release()` 收尾（`hero_ult_test.gd`）；弹体计数只数己方 `MagicBolt`（敌弹同容器）。
- **清理**：`queue_free()` + `await get_tree().process_frame`；清空自己创建的靶子/波形（`ult_wave` 组等），避免串到下一用例。
- 不写仓库文件：截图/临时产物写 `user://`；临时探针脚本用完删。

## 覆盖的接缝（详见 README.md 表）
森林/沙漠/海洋/污地/火山/冰川/圣殿关卡流程、主角专属数值（`HeroStats`）、O 大招/手动攻击/键位、怪物帧契约、魔法书/附魔、存档、HUD、维度选择、圣殿门选项、输入映射等；共 **24 个 Godot 套件 + 2 个 Python 单测**（`tools/_feishu_*_test.py`），断言基线以 `tests/baseline.tsv` 实际值为准（覆盖估算见 `docs/process/测试覆盖报告.md`）。

## 常用命令
```bash
make test                                 # 全量（= bash tests/run.sh）
make test-one SUITE=hero_ult              # 关键词匹配（不用全名）
bash tests/run.sh --list                  # 列出全部套件
make baseline                             # 断言数变了之后更新基线
```
- CI：`../ci/tests.yml`（GitHub Actions 副本，启用方法见文件头）。
- 改键位：`tests/suites/input_map_test.gd` 先红 → `project.godot` → README/玩法教学（三处同步）。
