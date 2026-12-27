# resources/ · 数据资源（.tres）约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/05-美术与场景资源.md](../review/05-美术与场景资源.md)。

## 内容
- `resources/mages/*.tres`：四位森林微精灵（`00_pyromancer` `01_cryomancer` `02_aeromancer` `03_arcanist`）的 `MageData`：`display_name`、`description`、`spell`（引用 `resources/spells/*.tres`）、`sprite_tint`、`element_resistance`、`tolerance_bonus`、`attack/defense/speed`（纯展示，不参与计算）、`skill_names`（占位名）。
- `resources/spells/*.tres`：`SpellData`：`display_name`、`description`、`element`、`damage`、`cooldown`、`mana_cost`、`projectile_scene`、`projectile_speed`、`self_push` 等。
  - `ember_bolt`（火）/`ice_bolt`（冰）/`gale_bolt`（风）/`magic_bolt`（秘法）/`basic_bolt`（森林 K 普攻，无元素）。当前 damage：17 / 14 / 11 / 14 / 10。
- 维度主角的法术不建 `.tres`：由 `scripts/core/dimensions.gd` 的 `const HEROES` 现场生成 `MageData`/`SpellData`（`hero_mage(id)`），避免出现在森林选人卡片列表。

## 约束
- `.tres` 只放数据，不放脚本逻辑；脚本 `class_name`（`SpellData`/`MageData`）在 `scripts/core/`。
- 改数值（damage/cooldown/speed/mana_cost/self_push 等）必须：同步引用方（`scripts/core/dimensions.gd`、`scripts/core/mage.gd`）、受影响测试（`hero_ult_test` 校验元素弹数值；`forest_level_test`/`monster_contract` 等）与文档数值表（`docs/design/关卡设计手册.md` §3、§10；`docs/design/设计说明.md`）。流程见 `skills/godot-balance-tuning/SKILL.md`。
- `element` 用 `Elements.Kind` 枚举（`scripts/core/elements.gd`）；不要写裸数字（`1/2/3/4`）。
- `.tres` 文本保持 LF/无行尾空白（`make style` 检查）。
- 新增法术资源后 `make import`（如需）并跑 `make test-one SUITE=forest`、`make test-one SUITE=hero_ult`、`make check`。
