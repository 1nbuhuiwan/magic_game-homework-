# Sylwen 精灵帧交付包 · v1

角色 **Sylwen**：白发绿眼、尖耳、荆棘树枝树冠、深绿高立领长袍、浅绿叶形肩甲、棕皮带铜扣、斜挎棕带、深灰靴、棕色皮面魔法书。

整套 **21 帧**由**同一张整卷源图**切出，**一条流水线**统一切割与统一调色，因此脸模、身材、配色在四套动作之间完全一致 —— 是同一个人。

---

## 1. 目录结构

```
sylwen_sprite_v1/
├─ frames/            21 张 128×128 PNG（引擎直接用这个）
│   ├─ idle_00..03.png      待机 4 帧
│   ├─ walk_00..05.png      行走 6 帧
│   ├─ attack_00..04.png    攻击 5 帧
│   └─ death_00..05.png     死亡 6 帧
├─ preview/           预览图（给人看的，不进引擎）
│   ├─ contact_sheet.png    4 套动作接触表，一眼看完整套
│   ├─ idle_strip.png
│   ├─ walk_strip.png
│   ├─ attack_strip.png
│   └─ death_strip.png
├─ src/
│   └─ sheet_all_v9.jpg    整卷源图 5376×2304（7 列 × 3 行 = 21 格）
│                          仅供追溯/重出，引擎不要用
├─ godot/
│   ├─ import_spriteframes.gd   一键生成 SpriteFrames 的 EditorScript
│   └─ import_settings.md       Godot 贴图导入参数（Nearest / 无 Mipmap 等）
├─ frames_manifest.csv  逐帧数据清单（脚底 y、中轴 x、色数、半透明检查结果）
├─ tools/             切片与验收脚本（可选，美术侧用）
│   ├─ slice_grid.ps1
│   ├─ SheetSlicer.cs
│   ├─ verify_sprite.ps1
│   └─ strip.ps1
└─ README.md          本文件
```

---

## 2. 技术规格（硬指标，已逐帧校验）

| 项目 | 值 |
| --- | --- |
| 画布 | **128 × 128** PNG，RGBA，**透明背景** |
| 脚底 | 全部贴底，**最底行 y = 127**（每帧一致） |
| 中轴 | **x = 64**（站立帧按身体轴线，躺姿帧按轮廓中心，均已对齐） |
| 描边 | **2 px**，颜色 `#1E1826` |
| 色数 | **24 色上限**，21 帧共用同一张调色板 |
| 半透明 | **0**（无半透明毛边，全部 alpha 0 或 255） |
| 地面/阴影/文字 | 无 |
| 帧内位移 | 无。走路的位移由引擎逻辑移动节点负责，帧只画原地姿势 |

自动验收结果：**frames = 21, failing = 0**
复跑方式：`powershell -File tools/verify_sprite.ps1 -Dir frames -Target 128`

---

## 3. 动画与播放参数

| 动作 | 帧数 | 播放 | 循环 | 备注 |
| --- | --- | --- | --- | --- |
| idle | 4 | 15 FPS | 是 | 待机呼吸 |
| walk | 6 | 15 FPS | 是 | 左右脚交替已做；**位移由引擎驱动**，帧内无位移 |
| attack | 5 | 15 FPS | 否 | 单次播放；末帧自然接回 idle |
| death | 6 | 15 FPS | 否 | 单次播放；**停在最后一帧** |

**15 FPS = 每帧 66.7 ms**。注意这是播放帧率，不是每个动作画 15 张。

---

## 4. 引擎接入

### Godot 4（推荐：SpriteFrames）

1. 把 `frames/` 整个目录复制到项目，例如 `res://assets/sprites/actors/sylwen/frames/`。
2. 在 Godot 里打开这些 PNG，等导入完成（会自动生成 `.import`）。
3. 新建 `SpriteFrames` 资源，添加 4 个动画：`idle` / `walk` / `attack` / `death`，按文件名顺序加帧。
4. 设置 **`animation_speed = 15`**（SpriteFrames 面板里是 FPS 栏）。
5. 贴图导入设置：**Filter = Nearest**（不插值），**Mipmaps = Off**，**Premult Alpha = Off**。

或者用项目自带的导入脚本一步生成：

```gdscript
# 见 godot/import_spriteframes.gd —— 在 Godot 编辑器里运行即可
```

### Godot：AnimatedTexture（备选）

```gdscript
var anim := AnimatedTexture.new()
anim.speed = 15
anim.loop = true
for f in ["idle_00", "idle_01", "idle_02", "idle_03"]:
    anim.add_frame(load("res://assets/sprites/actors/sylwen/frames/%s.png" % f))
```

### Unity

- 每帧设 `Sprite Renderer`，`Pixels Per Unit` 建议 **100**（128px 角色 ≈ 1.28 世界单位高，按需缩放）。
- `Filter Mode = Point (no filter)`，`Compression = None` 或 `High Quality`，避免半透明插值破坏硬边。
- 用 `Animator` 或简单协程按 **15 FPS** 切帧。

### 通用

- **不要**再做缩放/重采样，128×128 已经是最终尺寸。若引擎里要放大，用 `Nearest` 过滤保持像素锐利。
- 角色节点原点建议放在**脚底**（即图像底部，y=128 处），这样贴地时 `offset.y = 64`（Godot 中 `Sprite2D.offset`）即可。

---

## 5. 注意事项（请务必读）

### 5.1 必须遵守

1. **不要二次缩放、不要重采样、不要加平滑过滤**。2px 描边是硬边，任何线性插值都会让描边发虚、出现半透明边。
2. **不要叠加地面阴影/椭圆底座**。本包不含阴影，引擎如需投影请单独做，不要画进精灵。
3. **不要在引擎里按每帧调整偏移**。脚底和中轴已对齐，每帧 y=127、x=64，直接播放即可。
4. **不要给 walk 加逐帧位移**。6 张行走帧是原地跑姿（双脚交替但重心不移动），位移必须由引擎的移动逻辑负责，否则会出现"滑步"或"抖动"。

### 5.2 已知取舍（可接受，但如果要改请回美术侧）

1. **树冠读作"棕色枝条编织的冠"**，不是完整的树形树冠。这是提示词与模型能力的折中；若要更强的"树冠"感，需要重出整卷源图（不能逐张改，否则会破坏同一人）。
2. **长袍下摆偏蓬**，肩甲呈圆叶形而非尖叶形。同样属于造型细节，若要改必须**整卷重出**。
3. **attack_02 的绿光已收敛为贴书的小火花**，不再有巨大光环。如果引擎需要更强的法术表现，建议**新增特效层**（单独的加色混合光效），不要改这张精灵 —— 改精灵会连带破坏整套的调色板一致性。
4. **death 帧为横躺姿态**，身体横跨接近画布宽度（124px）。这在 128×128 画布内正常，但如果你的游戏需要角色倒下后仍然完整可见，考虑给死亡动作单独用更大的画布或允许该动作临时放大节点。

### 5.3 变更纪律

> 这 21 帧来自**一张整卷源图**。任何一张帧被单独重画，都会立刻破坏"同一个人"的一致性。
> 需要调整造型 → **整卷重出**（`src/sheet_all_v9.jpg` 是当前定稿源图，提示词见 `tools/` 旁的文档），再用 `tools/slice_grid.ps1` 重切，重跑 `verify_sprite.ps1` 验收。

---

## 6. 验收清单（引擎侧接收时逐项确认）

- [ ] 21 张 PNG 全部 128×128，透明背景
- [ ] 每帧最底行 y=127，无一例外
- [ ] 每帧中轴 x=64
- [ ] 无半透明像素（alpha 只有 0 / 255）
- [ ] 每帧色数 ≤ 24，且 21 帧共用同一调色板
- [ ] 四套动作放在一起看是**同一个人**（对照 `preview/contact_sheet.png`）
- [ ] 贴图过滤为 Nearest
- [ ] idle / walk 循环播放无跳帧；attack / death 播完停在末帧
- [ ] walk 播放时角色没有自带位移（位移由引擎给）
