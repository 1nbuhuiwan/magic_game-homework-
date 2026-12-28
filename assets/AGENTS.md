# assets/ · 美术与音频资源约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/05-美术与场景资源.md](../review/05-美术与场景资源.md)。

## 目录
- `assets/sprites/`：角色（`actors/`、`char/`、`hero/`）、怪物（`monsters/<monster_id>/<action>.png` 帧目录，见 `docs/art/怪物美术标准.md`）、Boss、敌人帧、道具/环境（`props/`、`environment/`）、地形（`terrain/`）、特效（`fx/`）、圣殿（`temple/`：`SolarNave.glb`、`nave.png`、`column.png`、`rose_wall.png`、`sun_floor.png`、`gates/<维度>.png`）、海洋（`ocean/`）。
- `assets/ui/`：UI 资源与 `astrolabe/` 占星盘 HUD 素材（`skill_n.png`、`skill_m.png`、`skill_i.png`、`skill_o_<hero>.png`（O 大招图标，48×48）、`skill_fire/ice/wind/arcane.png`（森林元素图标）、`slot.png`、`books.png` 等）、`ui/` 图标。
- `assets/audio/`（如存在）、字体等。

## 约束
- 像素风硬约定：`texture_filter = NEAREST`、关 mipmaps；不要抗锯齿/模糊/渐变；调色板对齐对应美术标准（`docs/art/`）。
- 新图先过对应品类标准（尺寸/透明底/bbox/pivot/命名），放进标准指定目录；**必须跑 `make import`** 生成 `.import` 并随图提交（提交 `.png` + `.png.import`，不要手改 `.import` 或 `.godot/`）。
- 圣殿门：`assets/sprites/temple/gates/<dimension_id>.png`，六个 id：`forest` `desert` `ocean` `swamp` `volcano` `glacier`；统一 **144×192 RGBA**、透明底、正面拱门 + 拱顶八芒金太阳徽记（详见 `docs/art/temple/圣殿美术标准.md` §5）。文件名 = 代码里的维度 id，不匹配就回退旧门。
- 大招图标：`assets/ui/astrolabe/skill_o_<hero>.png`（`shark` `skeleton` `mud` `flame` `frost`，48×48），由 `tools/gen_ult_icons*.py` 生成（改图标要重跑生成器并 `make import`）。
- 光波/特效贴图：`assets/sprites/fx/ult_wave_water.png`、`ult_wave_bone.png`（96×96，贴图上方 = 前进方向，`tools/gen_ult_wave.py`）。
- 第三方/AI 美术包：原始大图/预览不直接入仓库（`build/` 为 gitignored）；按标准裁剪量化后的成品入 `assets/`；不要提交带水印/白边/品红残底素材。AI 生图规范见 `docs/art/AI生图美术规范.md`。
- 大图/生成物不要手写；改图用 `tools/gen_*.py`（Pillow 依赖钉死在 `tools/requirements.txt`）。
- `assets/` 默认不参与 `check_style.py`（第三方素材豁免）；但新增文本资源仍要 LF/无行尾空白。
- 不提交临时截图（截图放 `docs/screenshots/` 或 `user://`）。
