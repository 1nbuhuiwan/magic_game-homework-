---
description: 自动测试写法与断言基线约束
globs: "tests/**, tools/*_test.py"
alwaysApply: false
---
# 测试规则

- 位置：`tests/suites/<能力>_test.tscn` + 同名 `.gd`（+ `.gd.uid`，自动发现）；Python 单测放 `tools/*_test.py`（`unittest`）。
- 输出契约：每条断言 `TEST PASS  <说明>` / `TEST FAIL  <说明>`；结尾 `print("PROBE DONE fails=" + str(_fails))` 后 `get_tree().quit()`；入口 `_ready()` → `_run.call_deferred()`。
- 只打接缝：走公开接口（关卡场景、`HeroStats`、`Skills`、`SpellBook`、`GameState`、`SaveSystem`、`TempleProgress`、`EnemyBase.take_damage`、组）；不摸私有字段；期望值来自规格/手算，不用被测函数自证。
- 隔离：`GameState.reset_all()`、`HeroStats.setup(id)`、`PlayerEffects.set_swimming(false)`、`PlayerEffects.set_zone(1.0, 1.0)`、`TempleProgress.cleared.clear()`；切场景用 holder 当 `get_tree().current_scene`。
- 去抖动：冷却用 `await get_tree().create_timer(略大于冷却).timeout`；移动/翻转用物理帧；按键 `Input.action_press()` 后 await 几帧再断言、`action_release()` 收尾；弹体计数只数己方 `MagicBolt`。
- 清理：`queue_free()` + `await get_tree().process_frame`；不同用例之间清空靶子与 `ult_wave` 组等残留节点。
- 不写仓库文件：截图用 `tests/support/screenshot.gd` 的 `Shot.shot(self, "user://xxx.png")`（headless 自动跳过），不要直接 `save_png`；临时探针用完删除。
- 断言数变化：跑 `make baseline`（或 `bash tests/run.sh --update-baseline`）更新 `tests/baseline.tsv`（不要手改），并在 `tests/README.md` 接缝表登记新套件。
- 验收：`make test-one SUITE=<name>` → `make check` → `make test` 全绿。
