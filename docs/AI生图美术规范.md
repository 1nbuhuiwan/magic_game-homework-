# AI 生图美术规范 v1

> 给「文生图 / 图生图」用的**美学与形状**规范。
> **不规定画布尺寸、像素网格、关节锚点**——那些由我们后期压缩/切图解决。
> **硬性要求：透明背景 PNG，或去底后的异形成品图。**

**一句话版**：单个主体 + 正面/俯视 + 粗深色轮廓 + 平涂有限色 + 透明底；**不写尺寸，不要求像素画**。

---

## 0. 和旧规范的关系

| | 旧版（分件，已归档） | 本版 |
| --- | --- | --- |
| 给谁 | 程序化像素画 / 手工分件 | AI 生图 |
| 规定 | 64×64、行号、枢轴、1px 描边 | **只规定美学、形状、剪影、配色** |
| 尺寸 | 精确到像素 | **不要求**，出图后我们自己压 |
| 风格 | 必须是像素画 | **不要求像素画**；插画 / 卡通 / 矢量感都行 |

旧版里「必须 64×64、脚底第 64 行、中轴第 32 列」这类硬指标，**不要写进 AI 提示词**——AI 做不到，只会把画面搞坏。尺寸在后期统一处理。

2026-11-16 起角色改为 **全身帧动画 15 FPS**（见第 7 节）；旧分件规格归档在 `docs/美术标准_分件旧版.md`。

---

## 1. 硬性输出要求（不满足就重出）

1. **单个主体**，完整入画，不裁切；四周留 8%~15% 空白。
2. **透明背景（alpha）**：不要白底、灰格、场景、地面、投影、边框、文字、水印、签名。
3. 主体与背景**分离干净**；异形轮廓（透明底上的剪影）最好。
4. 角色 / 怪物：头顶不切、脚底（或最低点）完整。
5. **不要画地面接触阴影**（引擎会按体型画）；也不要把光晕画到背景里。
6. 主体自身要有完整明暗，不靠背景衬托。

> **透明底不稳定时**：让模型画在**纯品红 `#FF00FF` 或纯绿 `#00FF00`** 的纯色底上（不要渐变、不要投影），后期一键抠掉。
> **不要用白底**——白边最难抠。

---

## 2. 统一美学（所有图共用）

- **2.5D 俯视世界里的立绘**：角色 / 怪物 / 道具是**正对镜头**的广告牌，不是 3/4 场景插画。
- **剪影优先**：缩到 64 像素还认得出是谁 / 是什么。先看形状，再看细节。
- **硬边、平涂、有限色阶**：每种材质 3~4 档明暗；允许轻微笔触 / 噪点，但不要照片写实、不要 3D 渲染、不要景深、不要复杂渐变。
- **粗深色外轮廓**（`#1E1826` 系）：出图分辨率下 2~4px 即可，后期会缩成 1px。
- **左上方来光**：亮部在左上、暗部在右下；不要从背后打光。
- **配色克制**：一张图 3~4 个主色 + 描边；最多一个高饱和强调色（眼睛 / 宝石 / 酸囊 / 火焰核心）。
- **正面站姿**：角色双脚分开、双臂自然下垂或微张；**不要攻击 / 奔跑 / 跳跃姿势**（游戏里要动）。
- **不要**：多主体、镜像复制、分屏、UI 框、文字、标签、签名、背景装饰。

**风格词建议**：
```text
stylized 2.5D game asset, flat colors, chunky readable silhouette,
thick dark outline, limited palette, clean alpha cutout
```
**不要**把 `pixel art` 当唯一风格词（模型容易过度像素化、直接缩成 64px）。可以加 `pixel-art-inspired` 作为弱修饰。

---

## 3. 形状语言

### 3.1 角色（法师 / 维度主角）

- 正面站立，头身比约 **1 : 4 ~ 1 : 5**（头略大，剪影更可读）。
- 身份特征必须**正面可辨**：尖顶帽、长耳朵、背鳍、垂发、骨角、泥壳、火焰头发……
- 长袍 / 披风：A 字下摆，**不要完全盖住腿**（要能看出腿的轮廓）。
- 五官简化：眼白 + 瞳孔，或两个发光眼点；不要写实鼻子 / 嘴唇 / 牙齿。
- 手可以简化成 2~3 根手指 / 手套 / 鳍。
- 武器如果画，单独一根、竖直或斜握，不要横跨整个画面。
- **整身像优先**；如果要做动画，按第 7 节的**全身帧 / pose sheet** 出（idle / walk / attack / death）——**不要拆 5 件 rig**；15 FPS 是播放帧率，不是每动作 15 张。

### 3.2 敌人

- **剪影先行的威胁感**：尖刺、大嘴、驼背、长臂、鼓包、酸囊——形状说明它怎么威胁你。
- **颜色 = 属性**：火橙、冰蓝、风青、水蓝、暗紫、秘法紫；身体主色 + 一个高饱和强调部位。
- 朝向：**朝右**画（代码用 `flip_h` 翻向左）；如果画正面，必须左右可辨。
- 脚底 / 最低点完整；史莱姆这类软体可以没有脚，但要有一个明确的"落地最低点"。
- 体型层级：小怪 < 精英 < BOSS；BOSS 要明显大一圈、轮廓更复杂。

### 3.3 场景道具

- **45° 俯视**：树冠 / 石头顶 / 井口 / 屋顶的顶面要看得见。
- 底部平、能"落地"；不要透视消失点。
- 单个道具、透明背景；**不要把地面、草丛、阴影一起画进图里**。
- 树 / 灌木 / 石头这类近似旋转体，正面和侧面差别要小（广告牌会转向相机）。
- 房子**不要用精灵**（引擎用几何体）；如果只是要一张概念图，可以画，但标注"仅参考"。
- 贴在别的东西上的细节（墙上的窗、桌上的蜡烛）**必须画进同一张母体图**——否则广告牌转向时会滑位。

### 3.4 法术 / 弹体 / 图标

- 中心对称、发光核心、**不要外框 / 底板**；透明背景。
- 图标：正对镜头、厚笔画、单色可辨；不要文字、不要细线、不要写实材质。
- 弹体：圆形 / 菱形 / 水滴形，核心亮、边缘暗；缩到 16px 仍能分辨属性色。

---

## 4. 调色板（建议值，不强制逐像素）

- **描边 / 墨色**：`#1E1826`
- **皮肤**：`#F2CEA6` / 暗 `#C69870`
- **属性主色**：

| 属性 | 主色 | 亮部 | 暗部 |
| --- | --- | --- | --- |
| 火 | `#C8543C` | `#FCBE6C` | `#7A2E24` |
| 冰 | `#6EA0D8` | `#D0EEFF` | `#3E5072` |
| 风 | `#60BAA8` | `#C6F8EA` | `#3A5C58` |
| 水 | `#6098E2` | `#A6CAEC` | `#3A5484` |
| 暗 | `#5E54B6` | `#AA9AF2` | `#3E325C` |
| 秘法 | `#9686EC` | `#C6C0D4` | `#4A4272` |

角色 / 怪物：每张 **3~4 个主色 + 描边**，不要彩虹渐变。

---

## 5. 通用提示词模板

```text
A single [SUBJECT], centered, full body, facing the camera, 10% margin.
Stylized 2.5D game asset for a top-down action game: chunky readable silhouette,
flat colors, 3-4 tone cel shading, thick dark outline (#1E1826), left-top light,
limited palette, crisp clean edges, no gradients, no photorealism, no 3D render.
Transparent background, isolated cutout, no ground, no shadow, no border,
no text, no watermark, one subject only.
```

**负面提示词**：
```text
background, floor, ground, shadow, gradient background, vignette, frame, border,
text, watermark, signature, multiple subjects, mirrored copy, photorealistic,
3D render, depth of field, blurry, noisy texture, cropped, cut off, extra limbs
```

> 透明底不稳定时，把最后一句换成：
> `solid pure magenta background (#FF00FF), no shadow, no gradient`，后期抠掉。

---

## 6. 分资产提示词示例

### 6.1 法师（火 / 冰 / 风 / 秘法）

```text
A single front-facing chibi wizard, full body, standing, arms slightly out.
Tall pointed wizard hat with the tip bent to one side, long A-line robe,
small round boots, simple face with two eyes, no weapon.
[ELEMENT] palette: robe [ROBE], trim [TRIM], beard [BEARD].
Chunky silhouette, flat colors, thick dark outline, left-top light,
transparent background, no ground, no shadow, no text.
```

| 属性 | 长袍 | 装饰 / 滚边 | 胡子 |
| --- | --- | --- | --- |
| 火 | `#C8543C` | `#FCBE6C` | `#D88240` |
| 冰 | `#6EA0D8` | `#D0EEFF` | `#E6F0FA` |
| 风 | `#60BAA8` | `#C6F8EA` | `#AA9E62` |
| 秘法 | `#5E54B6` | `#AA9AF2` | `#C6C0D4` |

### 6.2 维度主角

| 主角 | 形状关键词 | 配色关键词 |
| --- | --- | --- |
| 精灵（森林） | 尖耳、尖顶帽、长袍、正面站姿 | 火 / 冰 / 风 / 秘法四选一 |
| 骷髅人（沙漠） | 风化骨架、破布风帽、肋骨可见、骨刀 | 骨白 + 沙黄，风属性青灰点缀 |
| 鲨鱼娘（海洋） | 背鳍当帽子、白肚、鳃裂、金眼、蹼足 | 蓝灰皮 + 白肚 + 深蓝鳍 |
| 泥人（污地） | 不规则泥壳、鼓包、滴落泥浆、短粗四肢 | 棕绿泥色 + 湿亮高光 |

> 鸟人（天空）与地下城·鼠人已删除，**不要再生成**。

### 6.3 敌人

| 敌人 | 形状关键词 | 配色 |
| --- | --- | --- |
| 史莱姆 | 水滴形、软体、顶部高光、无脚 | 半透明青绿 |
| 魔兽 | 四足、驼背、低头、蓄力前倾 | 棕毛 + 暗棕 |
| 哥布林 | 瘦小、大耳、长鼻、破布、扔石头 | 绿皮 + 土黄 |
| 喷酸怪 | 圆鼓肚子、酸囊、短腿、喷口 | 黄绿酸色 + 亮酸囊 |
| 森林巨熊（BOSS） | 巨大四足、肩高、厚毛、冰属性 | 棕毛 + 冰蓝高光 |
| 神秘人（剧情） | 罩身长袍、兜帽全黑、两点发光眼、下摆散成雾 | 深紫 + 冷蓝眼 |

### 6.4 场景道具

| 道具 | 形状关键词 |
| --- | --- |
| 树 | 锥形 / 团状树冠，短树干，顶面可见 |
| 石头 | 圆钝，顶面平，底部宽 |
| 灌木 | 低矮团状，轮廓毛糙 |
| 仙人掌 | 柱状 + 侧臂，顶部圆 |
| 珊瑚 | 分叉，顶部圆钝 |
| 泥堆 | 低矮鼓包，表面湿 |
| 熔岩岩 | 黑岩 + 橙色裂缝 |
| 冰锥 | 尖锥，蓝白，半透明感 |
| 水井 / 木桶 / 栅栏 / 路牌 | 顶面可见，底部平 |

### 6.5 图标 / 弹体

- **魔法书**：皮革书封 + 单个字形 + 底部 1~3 个小方块；正对镜头，无文字。
- **技能图标**：粗字形 / 符号，单色 + 墨描边。
- **弹体**：中心亮、边缘暗，透明底。

---

## 7. 全身帧动画（15 FPS）

2026-11-16 起，角色不再做 5 件分件 / 骨骼；改为整张全身帧序列，15 FPS 播放。
旧分件流程已归档在 docs/美术标准_分件旧版.md，仅供参考。

### 7.1 目标

- 一个角色一张全身图，不拆头/手/腿。
- 每个动作 4~6 张全身帧；15 FPS 播放（单帧 66.7ms）。
- 15 FPS 是播放帧率，不是每个动作 15 张。
- 帧内不画位移；脚底/中轴每帧一致。

### 7.2 帧数

| 动作 | 帧数 | 15 FPS 时长 | 循环 |
| --- | --- | --- | --- |
| idle | 4 | 267ms | loop |
| walk | 6 | 400ms | loop |
| run | 6 | 400ms | loop（可选） |
| attack | 5 | 333ms | once |
| hit | 2 | 133ms | once（可选） |
| death | 6 | 400ms | once，停最后一帧 |
| spawn | 4 | 267ms | once（可选） |

最低四套：idle / walk / attack / death。

### 7.3 生成流程

> **2026-11-18 已落地**：提示词模板 + 抠底/切图/对齐/压缩脚本 +
> 验收脚本，见 [全身帧生产流程.md](全身帧生产流程.md)。
> 实测有效的做法：**纯品红底**（不要白底、不要棋盘格）+ 基准图做 img2img 参照
> + 3×2 pose sheet。

1. 先出一张全身基准图（正面/3/4 正面），锁死比例、配色、描边、光。
2. 用同一参考图/seed 出 pose sheet：一张图里 4~6 个姿势。
3. 不要逐帧单独抽卡；AI 保持不了一致性。
4. 1024 出图 → 抠品红底 → 按"站立姿势"归一化 → 缩到 64 → 固定调色板 → 补 1px 描边 → 对齐脚底/中轴。
5. Aseprite 开 15 FPS 时间轴 + onion skin：对齐脚底/中轴、修首尾循环、补 10~20 个像素。

### 7.4 提示词模板

pose sheet（推荐）：

    One character, [CHARACTER], front 3/4 view, a 3x2 pose sheet on a transparent background:
    idle, walk contact, walk passing, attack windup, attack release, death.
    Same outfit, same palette, same lighting, same proportions in every pose.
    Chunky silhouette, flat colors, thick dark outline, left-top light, no ground, no shadow, no text.

单帧（图生图/参考）：

    [CHARACTER], [ACTION] pose, front 3/4 view, full body, same outfit and palette as the reference,
    chunky silhouette, flat colors, thick dark outline, left-top light, transparent background,
    no ground, no shadow, no text.

负面词：

    different character, changing outfit, changing palette, 3D render, realistic skin, strong perspective,
    background, ground shadow, text, watermark, frame

### 7.5 后期对齐 / 循环

- 64×64；脚底第 64 行、中轴 x=32；每帧一致。
- 15 FPS；loop 动作首尾接得上；attack 末帧回 idle。
- 调色板 DB32 / Endesga 32；1px #1E1826 描边；NEAREST。
- 帧文件命名：assets/sprites/actors/<id>/<action>_<nn>.png。

### 7.6 验收

- [ ] 角色是全身帧，不是 5 件分件
- [ ] 每个动作 4~6 张，15 FPS 播放
- [ ] 脚底/中轴每帧一致
- [ ] 循环首尾接得上
- [ ] 同一角色跨帧比例/配色/线宽一致
- [ ] 透明底，无地面/阴影/文字

---

## 8. 后期压缩（我们做，不是 AI 的要求）

| 步骤 | 做法 |
| --- | --- |
| 1 | 收图：优先透明 PNG；品红底先抠底 |
| 2 | 裁剪到主体包围盒，留 2~4px 透明边 |
| 3 | 缩到目标尺寸：角色 / 小怪 64×64，BOSS 128×88，图标 64×64，道具按世界尺寸 |
| 4 | 缩小用 **NEAREST**（保硬边）；必要时先 2× 再缩 |
| 5 | 收敛调色板到 16~24 色；补 1px `#1E1826` 描边 |
| 6 | 去半透明毛边：alpha 二值化，边缘补实色 |
| 7 | 存 PNG（RGBA），放进 `assets/sprites/...` |

> 目标尺寸只在**后期**用；给 AI 的提示词里**不要写数字尺寸**。

---

## 9. 验收清单

- [ ] PNG 有 alpha 通道，背景全透明（或已去底）
- [ ] 单张资产只有一个主体；pose sheet 只重复同一个角色
- [ ] 缩到 64px 仍认得出剪影
- [ ] 3~4 个主色 + 深色描边，没有彩虹渐变
- [ ] 左上来光，暗部统一
- [ ] 没有地面、阴影、文字、水印、边框
- [ ] 单张资产是正面站姿；动画帧按第 7 节动作表出 pose
- [ ] 属性和配色对得上
- [ ] 如果是动画：同一角色同一朝向 / 比例 / 调色板
- [ ] 如果是动画：脚底 / 中轴一致，循环首尾接得上

---

## 10. 不要做的事

- ❌ 在提示词里写 `64×64`、`pixel grid`、`16-bit exact`、锚点行号
- ❌ 要求 AI 直接命中精确锚点 / 64×64（它做不到）；全身帧按第 7 节出，脚底/循环后期做
- ❌ 要求 AI 一次出 15 张精确帧；先出 pose sheet，再逐帧修
- ❌ 白底、灰格底、场景底、投影
- ❌ 多主体、拼图、四视图、角色设定表（pose sheet 除外：同一角色的动作姿势表可以）
- ❌ 写实皮肤 / 布料纹理、3D 渲染、景深、强透视
