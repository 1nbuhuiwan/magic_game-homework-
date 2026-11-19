# 希尔薇（Sylwen）素材包 · 引擎对接说明

本包**只含希尔薇本人**的角色素材，两套动画路线并存、互不覆盖。
两套都在 64×64 画布、15 FPS、1px `#1E1826` 描边、官方 16 色板下产出。

---

## 0. 先回答那个问题：能不能配骨架？

| 素材 | 能否绑骨 | 说明 |
|---|---|---|
| `sylwen_*.png`（21 张全身帧） | **不能** | 整张图是一层，没有分层、没有关节锚点。引擎只能逐帧播。 |
| `rig/parts/*.png`（22 个分件） | **能** | 每个分件是独立图层，`rig.json` 给了骨骼、pivot、槽位顺序、动画关键帧。 |

两套不是替代关系：**全身帧给 3D/2.5D 场景用（billboard 逐帧），分件给需要混合、加弹簧骨、换装、或者 Spine 工作流时用。**

---

## 1. 包内结构

```
sylwen/
├─ sylwen_idle_00..03.png      4 帧 全身帧 · idle
├─ sylwen_walk_00..05.png      6 帧 全身帧 · walk
├─ sylwen_attack_00..04.png    5 帧 全身帧 · attack
├─ sylwen_death_00..05.png     6 帧 全身帧 · death
├─ sheet_sylwen_idle.png       横排对照图（非引擎用）
├─ sheet_sylwen_walk.png       横排对照图（非引擎用）
├─ _review_all.png             总览（非引擎用）
│
├─ rig/                        ★ 可绑骨版
│  ├─ rig.json                 骨骼 27 / 槽位 22 / clip 3
│  ├─ rest_pose.png            静置合成图（对照用）
│  ├─ parts/                   22 个分件 PNG，即 22 个 slot attachment
│  ├─ clips/                   由骨架烘焙出的 24 帧预览（idle10/walk8/attack6）
│  └─ spine/                   ★ Spine 3.8 工程
│     ├─ sylwen_spine.json     bones / slots / skins / animations
│     ├─ sylwen_atlas.atlas    图集描述
│     ├─ sylwen_atlas.png      图集（256×39，22 区）
│
├─ godot/                      ★ Godot 4 对接资源
│  ├─ sylwen_frames.tres       全身帧 → SpriteFrames（idle/walk/attack/death）
│  ├─ sylwen_rig_frames.tres   rig/clips → SpriteFrames（idle/walk/attack）
│  ├─ sylwen_sprite.tscn       全身帧场景（AnimatedSprite3D，billboard）
│  ├─ sylwen_rig.tscn          可绑骨场景（Node2D + 运行时骨架）
│  └─ sylwen_rig.gd            运行时骨架播放器
│
└─ README_对接说明.md
```

---

## 2. 导入

### 2.0 最短路径（三步）

解压包 `sylwen_pack_v1.zip`，里面有两个东西：
`sylwen/` 素材目录 + `install_sylwen.ps1` 安装脚本。

**方式一 · 放标准位置（最快）**

把 `sylwen/` 整个文件夹拖到工程的 `assets/sprites/actors/` 下面。
路径正好是 `res://assets/sprites/actors/sylwen/`，包内所有资源路径都写死成这个，
拖完就能用，**不需要改任何路径**。

**方式二 · 放任意位置**

```powershell
powershell -ExecutionPolicy Bypass -File install_sylwen.ps1 `
  -PackPath ".\sylwen" -ProjectRoot "D:\你的游戏工程" `
  [-InstallSubPath "assets\sprites\actors"] `
  [-GodotExe "D:\Godot_v4.7.2-stable_win64_console.exe"]
```

脚本会：复制到目标目录 → 把包内所有 `res://` 路径重写成实际安装位置 →
跑一次 `godot --headless --import` 生成 `.import` 文件（工程打开时就不会再卡扫描）。

**然后拖这两个场景进你的场景**：

| 拖这个 | 得到什么 |
|---|---|
| `sylwen/godot/sylwen_demo.tscn` | 3D billboard 角色（路线 A），自带相机+灯光，拖进去按 F5 就能看 |
| `sylwen/godot/sylwen_demo2d.tscn` | 2D 运行时骨架角色（路线 B），同上 |

演示场景按键：`1` idle / `2` walk / `3` attack / `4` death，`A` 翻转朝向。

### 2.1 放置（手动）

整个 `sylwen/` 目录放进工程：

```
res://assets/sprites/actors/sylwen/
```

`.tres` 与 `.tscn` 里的资源路径写死为
`res://assets/sprites/actors/sylwen/...`，**换路径需要重新生成**：

```powershell
powershell -ExecutionPolicy Bypass -File _tools\build_godot_resources.ps1 `
  -SpriteDir <你的目录> -ResRoot res://你的/目录
```

### 2.2 导入设置（重要）

| 设置 | 值 | 原因 |
|---|---|---|
| Filter | **Nearest** | 双线性会把 1px 描边糊成灰边 |
| Mipmaps | **关** | 像素图开 mipmap 远景会糊 |
| Compression | **Lossless** | 有损压缩会污染调色板 |
| Alpha | 保留 | 已是二值 alpha，无半透明边 |

> **工程级设置（不改角色就会糊）**
> Godot 默认纹理过滤是 Linear。请在
> `项目设置 → 渲染 → 纹理 → 默认纹理过滤` 改成 **Nearest**，
> 或在 `project.godot` 里加：
> ```ini
> [rendering]
> textures/canvas_textures/default_texture_filter=0
> ```
> `sylwen_sprite.tscn` 里已经给节点设了 `texture_filter = 1`（Nearest），
> 路线 A 不受影响；**路线 B 的骨架是运行时 `Sprite2D`，吃工程默认设置，
> 不改的话头发和描边会发虚。**

---

## 3. 路线 A · 全身帧（AnimatedSprite3D）

直接实例化 `godot/sylwen_sprite.tscn`。节点原点 = **脚底**。

```gdscript
@onready var spr: AnimatedSprite3D = $SylwenSprite

func _physics_process(_d):
    spr.flip_h = velocity.x < 0
    if not spr.is_playing() or spr.animation == &"attack":
        spr.play("walk" if velocity.length() > 1.0 else "idle")

func attack():
    spr.play("attack")          # 5 帧 / 15fps ≈ 0.33s，非循环
func die():
    spr.play("death")
```

关键参数（已在 .tscn 里写好）：

- `texture_filter = 1` → Nearest
- `alpha_cut = 1` → DISCARD，避免半透明排序问题
- `billboard = 1` → 始终面向相机
- `pixel_size = 0.03125` → 64px 角色 = 2 个世界单位高，按需改
- `offset = Vector2(0, -32)` → 把 64×64 画布抬到原点上方，脚落地

> **这条路线接不上骨架。** 要弯曲、要混合，走路线 B。

---

## 4. 路线 B · 可绑骨（rig.json）

### 4.1 骨架规格

- **27 根骨**，层级：
  `root → hips → {spine→torso→chest→{neck→head→{hair_left, hair_right}, arm_l→forearm_l→cuff_l, arm_r→forearm_r→cuff_r, collar}, arm_l→pauldron_l, arm_r→pauldron_r}, sash, thigh_l→shin_l, thigh_r→shin_r, skirt, belt→pendant}`
  `forearm_r → book`
- **22 个槽位**，绘制顺序（后→前）：
  `hair_left, hair_right, thigh_l, thigh_r, boot_l, boot_r, skirt, torso, sash, collar, belt, pendant, upperarm_l, upperarm_r, pauldron_l, pauldron_r, forearm_l, forearm_r, cuff_l, cuff_r, head, book`
- **3 套 clip**（15 FPS）：
  `idle` 10 帧 loop / `walk` 8 帧 loop / `attack` 6 帧 once
- **头身比按建模图 v2（`_ai_gen/sylwen_model_v2.jpg`）**：超 Q 版，头部占上半，绿色长袍裙在下半身，脚底 y=63、中轴 x=32。
- **头发是 2 根独立骨 + 相位差正弦**：`hair_left` / `hair_right` 挂在 `head` 骨下（pivot 在头顶两侧 y=10），idle 幅度 2.4°、walk 2.6°，两者相位差 0.06 个周期，所以看起来是头发在"跟"身体，而不是跟身体同步硬摆。
- **荆棘树冠烘进 `head` 分件**：AI 单独画的荆棘冠缩到几像素会塌成黑框，所以冠部直接画在头部图层上，没有独立槽位。
- **服饰细节**（8 个独立槽位）：立领 `collar`、45° 斜挎带 `sash`（奶油白 + 金扣）、吊坠 `pendant`（绿水晶）、左右肩甲 `pauldron_l/r`、左右袖口 `cuff_l/r`。`pendant` 有 3.2°~3.8° 的钟摆式次级摆动，`sash` / `collar` 跟身体呼吸微摆。
- **分件刻意重叠 1~3px**（裙盖住大腿根、靴口塞进大腿下缘、头压住躯干顶、肩甲压住上臂顶、袖口压住前臂底），骨骼大角度旋转时不会露出缝。
- **色板双层锁**：① `FamilyOf` 按 hue 族判定材质（奶油白 / 粉白分别判给 hair 族）；② 逐部件 `pal=` 白名单（斜挎带钉奶油+金、躯干钉中绿、荆棘冠排除鲑肉红）。

### 4.2 rig.json 字段

```jsonc
{
  "canvas": 64,
  "baseline_y": 63,        // 脚底所在行
  "axis_x": 32,            // 角色中轴

  "bones": [
    { "name": "head", "parent": "neck", "pivot": [32, 28], "slot": "head" }
    // pivot = 该骨在画布坐标系里的旋转中心
  ],

  "slots": [
    {
      "name": "head", "bone": "head", "file": "parts/head.png",
      "pivot": [0.5, 1.0],           // 分件内 pivot 的**归一化**位置
      "offset": [20, 8],             // 分件左上角在画布里的位置（静止姿态）
      "size": [24, 20]               // 分件像素尺寸
    }
  ],

  "clips": [
    {
      "name": "walk", "fps": 15, "loop": true, "frames": 6,
      "keys": [ { "thigh_l": { "rot": 16, "dx": 0, "dy": 0 } }, ... ]
      // keys[帧号][骨名] = { rot:度, dx, dy }；缺省即 0
    }
  ]
}
```

**摆放公式**（分件 pivot 像素落在哪）：

```
pivot_px = (pivot.x * size.x, pivot.y * size.y)
anchor   = offset + pivot_px                  // 画布坐标
world    = 骨骼做正向变换后的矩阵
sprite.transform 使得 world*anchor 对上 pivot_px
```

旋转方向：`rot > 0` = 屏幕顺时针（画布 y 向下）。

### 4.3 Godot 运行时骨架

`godot/sylwen_rig.gd` 在 `_ready()` 里读 `rig.json`，为 22 个 slot 各建一个
`Sprite2D`，每帧按骨骼层级算 world transform。用法：

```gdscript
extends Node2D
@onready var rig = $SylwenRig        # 或 preload("res://.../sylwen_rig.tscn").instantiate()

func _ready():
    rig.build_character()
    rig.play("idle")

func _physics_process(_d):
    rig.set_facing_right(velocity.x >= 0)
    if Input.is_action_just_pressed("attack"):
        rig.play("attack")
```

导出参数：

| 参数 | 默认 | 说明 |
|---|---|---|
| `zoom` | `1.0` | 2D 场景保持 1；要放大用整数（2/3/4）保持像素锐利。放进 SubViewport 贴 Sprite3D 时改成 `0.03125` 对齐路线 A 的 `pixel_size` |
| `smooth` | `false` | `false` = 按帧整数步进，和烘焙 PNG 逐像素一致；`true` = 帧间插值，动作更顺但会出半像素 |
| `autoplay` | `idle` | 空串则不自动播 |

**限制**：`sylwen_rig.tscn` 根节点是 `Node2D`，给 2D 场景用。
如果你的场景是 3D+billboard（路线 A 那种），要么用 `rig/clips/` 的烘焙帧，
要么把 `SylwenRig` 塞进 `SubViewport` 再贴到 `Sprite3D` 上。

### 4.4 Spine

`rig/spine/sylwen_spine.json` 是 **Spine 3.8** 格式，可直接在 Spine 编辑器里
`Import Data` 打开，或交给 `spine-godot` / `spine-unity` 运行时。

坐标换算已做好：画布 y 向下 → Spine y 向上，`x' = x - 32`，`y' = 63 - y`，
旋转取反。

`skins.default.*` 里每个附件的 `x/y` 是**图片中心相对骨骼原点**的偏移；
`width/height` 是分件原始像素尺寸；图集里已按 1px padding、Nearest 过滤打好。

---

## 5. 两套路线怎么选

| 需求 | 选 |
|---|---|
| 2.5D 场景、只要四个基础动作 | **A 全身帧**（最省事，零运行时开销） |
| 要上半身/下半身分层混合 | B |
| 要加弹簧骨（头发、裙摆惯性） | B |
| 要换装 / 换武器 | B |
| 要在 Spine 编辑器里继续调 | B（`spine/`） |
| 角色数量多、性能优先 | A |
| 主角要做特写演出 | B |

---

## 6. 验收记录

- 21 张全身帧：64×64、二值 alpha、官方 16 色板、脚底 y=63、中轴 x=32；**全部为 AI 直接生图**（`_ai_gen/sylwen_sheet_*.jpg` → 抠底 → 缩到 64 → 锁色板）
- `rig.json`：合法 JSON，27 骨 / 22 槽 / 3 clip，可被 Godot `JSON.parse_string` 解析
- `sylwen_spine.json`：合法 JSON，`ConvertFrom-Json` 通过，3 个 animation 节点齐全
- `godot/*.tres`：Godot 4 `format=3`，`load_steps` 与 ext_resource 数量一致
- `rig/clips/`：24 帧全部渲染成功，静置姿态含荆棘树冠、绿瞳尖耳、两侧垂发、绿袍 + 奶油斜挎带 + 棕腰带 + 金绿吊坠、白袜棕靴、右手深绿书册
- 两条路线造型一致：都基于建模图 v2（`_ai_gen/sylwen_model_v2.jpg`）

## 7. 已知不足

1. 靴子分件来自 AI 的**侧视图**，已裁掉脚尖只留竖直靴筒，所以正面看是"方靴"而不是有脚尖的靴型。
2. `head` 分件上有一条原图自带的深色斜纹（AI 出图时留下的发丝阴影），在 64px 下会读成一道浅疤。
3. `attack` 只有右臂 + 书本的挥动，没有施法特效；特效在 `assets/sprites/fx/`。
4. 分件之间已做 1~3px 重叠，但骨骼超过 ±40° 时相邻分件仍可能露出 1px 缝隙。
5. 路线 A 的 `attack` 五帧已在 v4 姿势表（`_ai_gen/sylwen_sheet_attack_v4.jpg`）整体重出：挥臂时头发收成贴身的窄尾，不再出现"甩发白团"。代价是这 5 帧的画风与 idle（`_ai_gen/sylwen_sheet_idle_v3.jpg`）/ walk（`_ai_gen/sylwen_sheet_walk_v5.jpg`）/ death（`_ai_gen/sylwen_pose_sheet_death_v3.jpg`）略有差异，属同角色不同批次的正常抖动。
6. 路线 B 的 `head` 分件包含了荆棘冠，所以**换冠 / 摘冠**需要重出这一张分件；冠的角度跟着头骨一起转，不能单独调。
