---
name: godot-headless-test-suite
description: 在本项目里新增或修改 Godot 无头测试套件：识别接缝、写 tests/suites/<能力>_test.gd/.tscn、按 TEST PASS/FAIL 输出契约断言、去抖动、更新 tests/baseline.tsv 与 tests/README.md 接缝表，并跑 make check / make test-one / make test 验收。
---
# Godot 无头测试套件（Mage Odyssey）

## 何时使用
- 改了行为或修了 bug，需要补回归断言（「改了行为 → 对应测试套件有断言」是 DoD）。
- 新增一张维度/一个敌人/一个技能/一个 UI 面板，需要新的 `tests/suites/*_test.tscn`。
- 只跑单个套件：`make test-one SUITE=<关键词>`（走 `tests/run.sh` 关键词过滤）。

## 不适用
- 只想验证 GDScript 能否编译：跑 `make lint-scripts`（`res://tools/check_scripts.tscn`）即可。
- 只想改数值文档：不需要测试套件，但引用到的既有断言可能仍要跟着改。

## 输入
- 被测行为的来源：`scenes/world/*.tscn`、`scripts/world/*level.gd`、`scripts/core/{hero_stats,skills,dimensions,...}.gd`、`scenes/enemies/*.tscn`。
- 现有例子：`tests/suites/hero_ult_test.gd`（纯接口 + 计时器去抖动）、`tests/suites/temple_gate_choice_test.gd`（holder 当 `current_scene` 避免切场景中断）、`tests/suites/skeleton_test.gd`（物理帧驱动翻转/移动断言）、`tests/suites/desert_test.gd`（关卡时序）。
- 接缝表：`tests/README.md`（必须为新套件补行）。

## 工作流
1. **读接缝表**：确认已有套件没有覆盖同一接缝；优先在现有套件加断言，只有新能力才建新套件。
2. **建文件**：`tests/suites/<能力>_test.gd`（`extends Node`）+ 同名 `.tscn`（根节点挂该脚本）。Godot 会生成 `.gd.uid`，一并提交。
3. **骨架**：
   ```gdscript
   extends Node
   var _fails := 0
   func _ready() -> void: _run.call_deferred()
   func _run() -> void:
       await _case_xxx()
       print("PROBE DONE fails=" + str(_fails))
       get_tree().quit()
   func _check(ok: bool, label: String) -> void:
       print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
       if not ok: _fails += 1
   ```
   输出契约：每条断言一行 `TEST PASS  <说明>` / `TEST FAIL  <说明>`；结尾 `PROBE DONE fails=` 再 `quit()`。
4. **接缝而非私有字段**：通过公开方法/组/场景接口（`HeroStats.cast_ultimate()`、`EnemyBase.take_damage()`、`TempleProgress`、`SaveSystem`、`EventBus`）断言；期望值来自规格/手算，不要用被测函数自己算一遍。
5. **环境隔离**：`GameState.reset_all()`、`HeroStats.setup(id)`、`PlayerEffects.set_swimming(false)`、`PlayerEffects.set_zone(1.0, 1.0)`、`TempleProgress.cleared.clear()`；需要切场景的用 holder：`get_tree().root.add_child(holder); get_tree().current_scene = holder`。
6. **去抖动**（条件分支）：
   - 涉及冷却/计时 → `await get_tree().create_timer(<略大于冷却>).timeout`（留 10% 以上余量）；
   - 涉及移动/翻转/物理 → 用物理帧推进（参考 `skeleton_test.gd`）；
   - 涉及"按键按下"→ `Input.action_press("elemental_attack")` 后**先 await 几帧**再断言（参考 `hero_ult_test.gd`），松手 `Input.action_release(...)`；
   - 断言弹体/容器计数时只数己方 `MagicBolt`（敌弹在同容器里，会偶发混入）。
7. **清理**：`queue_free()` 后 `await get_tree().process_frame`；不同用例之间清空 `enemy` 组里的靶子与 `ult_wave` 组节点，避免上一用例残留弹体打中下一用例的靶子。
8. **登记**：在 `tests/README.md` 接缝表加一行（套件名 / 能力 / 覆盖内容 / 不覆盖什么）；新套件忘了登记 `check_docs.py` 会失败。
9. **基线**：跑 `make test-one SUITE=<name>` → 确认全绿 → `make baseline`（等价 `bash tests/run.sh --update-baseline`）→ 检查 `tests/baseline.tsv` 只改动预期行。
10. **验收**：`make check` 绿 + `make test` 全绿（至少受影响套件 + 全量一次）；无临时脚本/截图入库；提交信息中文并只 stage 自己改的文件。

## 护栏
- 测试不得写仓库文件：截图走 `tests/support/screenshot.gd`（`Shot.shot(self, "user://xxx.png")`；headless 拿不到图会跳过），不要 `save_png`。
- 不修改基线来掩盖失败；不删断言来"变绿"。
- 不改游戏代码去迁就测试（除非确实修 bug）；不 `git add -A`。
- `make test` 的 runner 会在每个套件前清空并恢复 `user://` 存档/圣殿进度，测试自身不要依赖旧档。
- Python 单测放 `tools/*_test.py`（`unittest`），会被 `tests/run.sh` 自动发现并计入基线（文件名需以 `_test.py` 结尾）。

## 输出
- `tests/suites/<name>_test.gd`、`.tscn`、`.gd.uid`（新套件）；必要时 `tools/*_test.py`。
- `tests/README.md` 新行；`tests/baseline.tsv` 更新。
- 验收记录：套件名、断言数、`make check`/`make test` 结果。
