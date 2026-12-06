# tools/ —— 开发工具

这里**只放工具**：生成美术、截验收图、修数据、同步文档。**测试不放这里**
（测试在 [tests/](../tests/)，由 `tests/run.sh` 发现并执行）。

工具有两类：Python 脚本（离线生成/检查资源）和 Godot 工具场景（在引擎里截图或探针）。
Godot 工具一律**显式**运行，不进 `make test`，因为它们要写盘（截图写到 `docs/` 或 `user://`）。

## 美术生成器（Python）

全部是"跑一次重新生成整套素材"的脚本，产出直接覆盖 `assets/` 下的文件，所以**跑之前先看 diff**。

| 脚本 | 产出 |
| --- | --- |
| `gen_art.py` / `gen_art_pixel.py` | 早期像素风素材：敌人、道具、图标、弹体 |
| `gen_actor_frames.py` / `actor_art.py` / `actor_post.py` | 角色全身帧（idle/walk/attack/death）与后处理 |
| `check_actor_frames.py` | 帧序列契约检查（尺寸、帧数、脚底对齐） |
| `gen_dimension_heroes.py` | 七个维度主角的帧 |
| `gen_dimension_props.py` | 维度边界摆件（仙人掌 / 珊瑚 / 泥堆 / 熔岩 / 冰锥） |
| `gen_melee_sweep.py` | 近战扇形弧光贴图 |
| `gen_mage.py` / `gen_mage_hi.py` | 法师立绘 / 头像 |
| `gen_book_icons.py` / `gen_ui_icons.py` / `gen_icon.py` | 魔法书、技能、应用图标 |
| `gen_case.py` | 皮箱背包 UI |
| `gen_level1_forest.py` / `gen_town.py` / `gen_town_scenes.py` / `gen_menu_scene.py` | 早期关卡 / 城镇 / 菜单布局 |
| `gen_boss.py` | BOSS 素材 |
| `cut_ref_sprites.py` / `split_hero_parts.py` | 从参考图切图 / 拆分件 |

## Godot 工具场景（`res://tools/*.tscn`）

截图类：跑完写 `docs/` 或 `user://`，用来看"现在长什么样"，**不做断言**。

| 场景 | 作用 |
| --- | --- |
| `_uishot.tscn` | 逐屏 UI 截图（主菜单 / 维度 / 对话框 / 暂停 / 结算 / 魔法铺 / 背包） |
| `_mapshot.tscn` | 森林俯视整图（`docs/forest_map_ingame.png`） |
| `_mapedge.tscn` | 森林小地图特写（`docs/ui_screens/08_map_edge.png`） |
| `_dimshots.tscn` | 七个维度关卡各拍一张 |
| `_templeshot.tscn` | 圣殿截图 |
| `_shotgun.tscn` | 弹幕扇形→整圈的对比图 |
| `_monsters.tscn` | 所有怪物的动画首帧合影 |
| `_bag.tscn` / `_boss.tscn` | 背包 / BOSS 界面截图 |
| `capture_preview.tscn` | 不同相机俯角下的画面预览 |

探针类（只在终端打印，用来排查"东西乱飘 / 节点泄漏"）：

| 场景 | 作用 |
| --- | --- |
| `_fxlive.tscn` | 长时间实战 soak：统计全屏发白占比、有没有活太久的特效 |
| `_fxcheck.tscn` | 数一数有没有活得太久的特效节点 |
| `_sweepdir.tscn` | 方向感知：三次不同朝向挥刀，量亮像素重心对不对 |

## 文档检查（Python）

| 脚本 | 作用 | 命令 |
| --- | --- | --- |
| `check_terms.py` | 术语一致性：现行文档不许出现 GLOSSARY「术语迁移」里的旧称，历史文档豁免 | `make terms` |
| `check_docs.py` | 文档引用：相对链接能打开、`res://` 路径存在、`docs/` 与 `tests/` 索引不漏 | `make docs-check` |
| `check_style.py` | 风格：UTF-8 无 BOM、LF、末尾换行、行尾无空白（规则同 `.editorconfig`） | `make style` |
| `check_scripts.gd/.tscn` | 编译检查：工程里每个 `.gd` 都真编译一遍（带 autoload 上下文） | `make lint-scripts` |

## 飞书文档同步（Python）

- `feishu_docs.py`：把指定的 md 发布/更新到飞书云文档（走官方 `lark-cli`，不存密钥）。
- `_feishu_docs_test.py`：**离线单测**（假 CLI，不联网），由 `tests/run.sh` 一起跑。
- `feishu_sync.example.json`：配置样例；真实配置 `feishu_sync.config.json` 与状态文件
  `feishu_sync.json` 只在本地用（后者已 gitignore）。

用法见 [docs/飞书同步说明.md](../docs/process/飞书同步说明.md)。

## 约定

- 新脚本加进本目录时，**先在本文件表格里登记一行**（不然半年后没人知道它是干什么的）。
- 会写仓库文件的工具，输出路径写在文件头注释里。
- 临时排障脚本用完就删，不要留在 `tools/`（历史上有过 `_frametest.gd` 这种只剩脚本没有场景的孤儿）。
