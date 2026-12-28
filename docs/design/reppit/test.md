# RePPIT 测试报告

> **历史文档（2026-11-21 前后的记录，仅作过程留档）**：术语与现状以 [GLOSSARY.md](../../../GLOSSARY.md) 和 [README](../../README.md) 为准；文中出现的旧称（主法师 / 祝福法师 / 新森林 / 自检 / 沼泽 / 神殿 等）对照 GLOSSARY 的「术语迁移」。

## 森林关 Sylwen 角色表现与魔法书成长闭环

> 对应调研：research.md
> 对应方案：proposal.md
> 对应计划：plan.md
> 测试时间：2026-11-22
> 测试环境：macOS + Godot 4.7.2，headless 模式，1600 × 900 截图。

## 1. 测试目标

验证森林关的核心闭环是否成立：

- 森林地图能生成、能走、水能挡、桥能过；
- Sylwen 21 帧能载入、脚底不漂、左右朝向正确；
- K/J 施法、长按连发、TAB 切换加护正常；
- 魔法书 6 格/3 星/3 法杖槽的数据能生效；
- 死亡后能暂停、显示面板、重开/回城，不卡死；
- 美术资源在游戏内可读，无白边/阴影/网格线。

## 2. 测试范围

### 2.1 自动化测试

- 现有 10 个模块测试场景，共 230 个断言；
- 森林冒烟测试 tests/suites/forest_level_test.tscn，16 个断言；
- 死亡流程复现：血量归零 → paused → 死亡面板；
- 美术资源检查：帧数、尺寸、透明通道、参考表。

### 2.2 手工检查

- 游戏内角色比例、脚底、朝向、HUD 图标；
- 森林地面/河道/桥的可读性；
- 死亡面板的视觉层级和可点击性；
- 1600 × 900 截图的整体观感。

### 2.3 不在本次范围

- 全维度（沙漠/海洋/污地/殿堂）完整回归；
- 长时间 30 分钟以上稳定性；
- 手柄/触屏；
- 正式经济与掉落。

## 3. 测试方法

### 3.1 模块测试

逐个运行 tools 下的测试场景，统计 TEST PASS / TEST FAIL：

    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/skeleton_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/shark_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/swamp_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/dimension_flow_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/shop_enchant_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/melee_combat_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/progression_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/debug_mode_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/projectile_test.tscn
    /Applications/Godot.app/Contents/MacOS/Godot --headless --path . tests/suites/temple_level_test.tscn

### 3.2 森林冒烟

    /Applications/Godot.app/Contents/MacOS/Godot --path . tests/suites/forest_level_test.tscn

该场景会加载森林，检查按键、玩家、朝向、K/J、长按，并在最后复现死亡流程，输出截图和 fails 计数。

### 3.3 美术检查

- 检查 assets/sprites/actors/sylwen_player/ 下的 21 张 PNG；
- 检查 assets/sprites/ui/portrait_fire/ice/wind/arcane.png 四张 96 × 96；
- 检查 docs/sylwen_pose_sheet_reference.png 是否为 768 × 512、4 行 4/6/5/6；
- 检查透明通道和游戏内显示。

## 4. 测试用例

| 编号 | 用例 | 方法 | 预期 | 结果 |
| --- | --- | --- | --- | --- |
| T01 | 模块测试基线 | 运行 10 个测试场景 | 230 PASS / 0 FAIL | 通过 |
| T02 | 森林加载 | 加载 forest_level.tscn | 玩家、HUD、敌人容器存在 | 通过 |
| T03 | 玩家生成 | get_first_node_in_group("player") | 非空 | 通过 |
| T04 | 朝向左移 | rig.set_motion(1.0, true) | flip_h = true | 通过 |
| T05 | 朝向右移 | rig.set_motion(1.0, false) | flip_h = false | 通过 |
| T06 | K 普攻 | caster._forest_attack(basic_bolt, false, true) | 生成弹体 | 通过 |
| T07 | K 不推温度 | 比较施法前后 temperature | 不变 | 通过 |
| T08 | J 元素攻击 | caster._forest_attack(primary_spell, true, false) | 生成弹体 | 通过 |
| T09 | J 推温度 | 比较施法前后 temperature | 变化 | 通过 |
| T10 | K 长按连发 | 按住 scroll_cast 1.4 秒 | basic_casts >= 2 | 通过 |
| T11 | J 长按连发 | 按住 elemental_attack 1.4 秒 | elemental_casts >= 2 | 通过 |
| T12 | TAB 加护 | Mage.acquire(1) + cycle_active | active_index = 1 | 通过 |
| T13 | 键位映射 | N/M/I/TAB 检查 | 与 README 一致 | 通过 |
| T14 | 死亡暂停 | 血量归零 | paused = true | 通过 |
| T15 | 死亡面板 | 检查 DeathScreen._root.visible | true | 通过 |
| T16 | 死亡无脚本错误 | 检查运行输出 | 无 SURVIVE_TIME 报错 | 通过 |
| T17 | 21 帧完整 | 统计 idle/walk/attack/death | 4/6/5/6 | 通过 |
| T18 | 四精灵 | 检查 portrait_*.png | 4 张 96 × 96 | 通过 |
| T19 | 参考表 | 检查 768 × 512 | 4 行 4/6/5/6 | 通过 |
| T20 | 透明/无阴影 | 检查 alpha 与游戏内 | 无白底/烘焙阴影 | 通过 |

## 5. 测试结果

### 5.1 模块测试

| 套件 | PASS | FAIL | 说明 |
| --- | --- | --- | --- |
| _skeleton | 48 | 0 | 骨架/场景 |
| _shark | 43 | 0 | 海洋维度/鲨鱼娘 |
| _swamp | 46 | 0 | 污地维度/泥人 |
| _dim | 17 | 0 | 维度选择 |
| _shop | 20 | 0 | 商店/背包 |
| _melee | 14 | 0 | 近战/弹体 |
| _prog | 4 | 0 | 进度/存档 |
| _debug | 21 | 0 | 调试面板 |
| _bullet | 5 | 0 | 弹体 |
| _temple | 12 | 0 | 殿堂 |
| 合计 | 230 | 0 | 全量通过 |

### 5.2 森林冒烟

- tests/suites/forest_level_test.tscn：16 PASS / 0 FAIL；
- 截图输出 user://forest_new.png；
- 死亡复现输出：
  - DEATH paused=true dead=true；
  - DEATH screen=true visible=true；
  - PROBE DONE fails=0。

### 5.3 一次时序抖动

某一次全量运行中 _shark 出现 1 个 FAIL（38 PASS / 1 FAIL），其余套件正常。单独复跑 _shark 为 43 PASS / 0 FAIL，随后全量复跑恢复 230 PASS / 0 FAIL。判断为测试时序抖动，不是资源/逻辑回归；已在计划中保留观察项。

## 6. 缺陷记录

### D1：森林关死亡后卡死（已修复）

- 现象：角色血量归零后，死亡面板出现，但游戏表现为卡死。
- 根因：death_screen.gd 的 _refresh_stats() 直接访问 level.SURVIVE_TIME、level.phase、level.time_left；森林关只有 phase/time_left，没有 SURVIVE_TIME，运行时报错，死亡结算中断。
- 修复：用 level.get("SURVIVE_TIME")、level.get("time_left")、level.get("phase") 探测；没有生存关字段时显示“探索”。
- 回归：_forestshot 中把血量打到 0，检查 paused=true、DeathScreen 可见、无 SURVIVE_TIME 报错；通过。

### D2：Sylwen 朝向反了（已修复）

- 现象：向左走时角色朝右；换成试装图后又出现向右走朝左。
- 根因：FrameActor 假设素材朝右；不同版本的 Sylwen 素材方向不同，_art_faces_left 没有随素材更新。
- 修复：当前试装素材朝右，_art_faces_left = false；左移翻转、右移不翻转；两条朝向测试锁住。
- 回归：_forestshot 的“向左移动时翻转朝左”“向右移动时不翻成朝左”通过。

### D3：AI 图白边/阴影（已处理）

- 现象：JPEG 白底去背景后角色边缘残留白点；早期图还有脚下阴影。
- 处理：改用透明 PNG；alpha 连通域切图；逐帧去白；验收要求无白底/无烘焙阴影。
- 结果：当前透明版在 128 缩图后无明显白边，HUD 图标正常。

### D4：walk 腿部交替不足（待改进）

- 现象：某些 AI 版本的 walk 6 帧仍有一条腿重复，跑起来像滑步。
- 处理：美术标准已写死 6 帧交替循环（接触/下沉/过腿/反向），并提取免费角色包的 left 6 帧作为姿态参考。
- 状态：当前版本比旧版好，但还没有达到严格的 6 相位；作为已知限制保留。

## 7. 美术验收

| 项目 | 标准 | 结果 |
| --- | --- | --- |
| 单帧尺寸 | 128 × 128 RGBA | 通过 |
| 帧数 | idle4/walk6/attack5/death6 | 通过 |
| 脚底/中轴 | y=127，x=64 | 通过 |
| 播放帧率 | 15 FPS | 通过 |
| 法杖 | 完整在格内 | 通过 |
| 四精灵 | 96 × 96，非人形 | 通过 |
| 透明/阴影 | 无白底/无烘焙阴影 | 通过 |
| 朝向 | 左移朝左，右移朝右 | 通过 |

## 8. 已知限制

- 死亡面板在森林关只显示“探索”，没有生存关的存活时间/BOSS 阶段；
- 魔法书当前是测试阶段全给，正式掉落/经济未接；
- walk 还没有严格的 6 相位，后续需按美术标准重画；
- 只验证森林纵向切片，其他维度复用需单独回归；
- _forestshot 不在 10 个全量套件里，需要单独跑；
- 没有做 30 分钟以上的长时间稳定性测试；
- 远端 push 受网络影响，代码/文档的远端同步可能滞后。

## 9. 结论

本次核心闭环达到可玩、可测、可替换的交付标准：

- 地图、角色、魔法书、HUD、死亡边界都跑通；
- 全量 230 PASS，森林冒烟 16 PASS；
- 关键缺陷（死亡卡死、朝向反转）已修复并有回归；
- 美术资源满足 21 帧/4 精灵/透明/无阴影的基本验收。

后续优先级：

1. 用免费包 left 6 帧重画 Sylwen walk；
2. 把森林死亡面板从“探索”扩展为完整的本关统计；
3. 接正式魔法书掉落和经济；
4. 把森林方案复用到其他维度并补回归。
