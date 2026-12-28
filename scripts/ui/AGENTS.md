# scripts/ui/ · 界面层约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../../review/01-gdscript风格与架构.md](../../review/01-gdscript风格与架构.md)。

## 文件职责
- `hud.gd`：战斗 HUD。左上血/蓝/经验 + 维度主角表盘（`stat_gauge.gd` / `hero_gauge.gd`）、顶部横幅（关卡/护法/BOSS 血条）、底部技能栏（`SKILL_KEYS = ["N","M","I","O"]`）、右下书位（`SpellBook.MAX_EQUIP`）、状态行（`_update_status_line()`）、小地图（`show_minimap()`）。
  - 第 4 格（i==3）：森林控制（`_is_forest_controls()`）显示 J 元素图标；`HeroStats.has_ultimate()` 的鲨鱼娘/骷髅人（及泥人/火焰人/冰人）显示大招图标 `assets/ui/astrolabe/skill_o_<hero>.png` + 冷却 `ultimate_cooldown_left()`；其余角色是 O 键魔法书（图标/冷却来自 `SpellBook.active_id()/cooldowns`，普通卷轴显示 K）。
- `dimension_menu.gd`：维度选择界面（`Dimensions.DIMENSIONS`、`is_locked()`；圣殿卡：「通关任一维度后开放」；`_enter(id)` → `_enter_temple()` 用 `TempleProgress.temple_source()` 选主角 + `HeroStats.setup` + `Mage.set_hero/ set_loadout`）。
- `book_ui.gd`：背包/魔法书/卷轴/武器附魔（B 打开，R 切书位，Esc 逐层返回）；`ui_theme.gd`、`ui_bar.gd`、`bag_art.gd`：主题与绘制工具。
- `dialogue_box.gd`（组 `dialogue_box`，`show_choices(title, body, options, cb)` 由 `DialogueSystem` / 圣殿门调用；按钮文字被 `UITheme.apply_button` 包成子节点 `UILabel`，测试读 `UILabel.text` 不是 `button.text`）、`dialogue_system` 在 core。
- `main_menu.gd` `pause_menu.gd` `death_screen.gd` `magic_shop.gd` `player_nameplate.gd` `damage_number.gd` `dizzy_overlay.gd`。

## 约束
- UI **只读状态、不自己算时间/数值**：冷却/血量/经验/法力/倍率等读 `Skills.cooldown_left()`、`HeroStats.*`、`GameState`、`PlayerEffects`、`SpellBook.cooldowns` 等公开查询；不要复制一份计时器。
- 图标/文本更新做缓存：`_last_skill_path` 之类避免每帧 `load()`；文本只在变化时赋值。
- 所有 HUD 节点用 `Control` 布局按 1600×900 设计分辨率（`CanvasLayer`/锚点）；坐标与字体读 `ui_theme.gd` 常量，不散落魔法数。
- 新按钮用 `UITheme.apply_button()`；测试里取按钮文案读子节点 `UILabel`（见 `tests/suites/temple_gate_choice_test.gd` 的 `_button_text`）。
- 面板打开时不要让玩家输入穿过去：暂停/背包菜单设 `get_tree().paused` 或 `player` 输入锁（参考 `pause_menu.gd` / `book_ui.gd`）；关闭时恢复。
- 改键位/操作说明：README 与 `docs/design/玩法教学.md` 的键位表一起同步（`tests/suites/input_map_test.gd` 守护）。
- 界面场景在 `scenes/ui/`，脚本在 `scripts/ui/`；不要在 `.tscn` 里内嵌业务逻辑。

## 相关测试
`hud_test`、`book_ui` 相关（`shop_enchant_test` 等）、`temple_gate_choice_test`（选项文案）、`dimension_flow_test`（选关/圣殿入口）。
```bash
make test-one SUITE=hud
make test-one SUITE=dimension_flow
make check
```
