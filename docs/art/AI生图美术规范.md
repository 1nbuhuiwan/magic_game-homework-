# AI 生图美术规范 v2 · Sylwen 精灵版（2026-11-21）

> **这份文件可以直接交给 AI 生图工具。**
> 本版取代 v1 的“四法师”提示词；森林唯一主角是 **Sylwen（希尔薇）**。
> 四元素改为 **火 / 冰 / 风 / 秘法微精灵**，只做 UI/开局/殿堂图标，不再做四个可玩法师。
>
> **先记两个尺寸：**
> - AI 生成：**1536×1024**，6 列 × 4 行，每格 **256×256**。
> - 最终入库：**768×512**，6 列 × 4 行，每格 **128×128**；Sylwen 共 **21 帧**。
> - 四元素微精灵：最终 **96×96**；AI 可出 **1024×1024 的 2×2 图标表**（每格 512）。

![Sylwen 当前 21 帧参考](../screenshots/sylwen_pose_sheet_reference.png)

**参考图用途**：这是游戏内已经验收并替换的 **攻击试装版 21 帧**（768×512，2026-11-21），用来锁 Sylwen 的造型、法杖、比例、配色、描边和动作表布局。旧书版已废弃。
**参考图 walk 是攻击试装版，仍须按 1.3 的 6 帧交替循环验收；参考图与 1.3 冲突时以 1.3 为准。**
**不是让你直接复制这张图**；用它做 img2img / 角色参考，生成新的 1536×1024 版本。

---

## 1. 直接生成：Sylwen 1536×1024 动作表

### 1.1 精确规格

| 项目 | AI 生成 | 最终入库 |
| --- | --- | --- |
| 整张画布 | **1536×1024** | **768×512** |
| 网格 | **6 列 × 4 行** | 6 列 × 4 行 |
| 单格 | **256×256** | **128×128** |
| 角色中轴 | 每格 x=128 | 每格 x=64 |
| 脚底基线 | 每格 y=254 | 每格 y=127 |
| 可视身高 | 232 px | 116 px |
| 头顶留白 | 约 22 px | 约 11 px |
| 背景 | 透明；不稳定时纯品红 #FF00FF | 透明 RGBA |
| 帧率 | — | **15 FPS** |
| 帧数 | 21 个姿势 + 3 空格 | 21 帧 + 3 空格 |

### 1.2 6×4 格子映射（必须严格按这个放）

| 行（y） | 列 0 | 列 1 | 列 2 | 列 3 | 列 4 | 列 5 |
| --- | --- | --- | --- | --- | --- | --- |
| 第 1 行 y=0–255 | idle 0 | idle 1 | idle 2 | idle 3 | 空 | 空 |
| 第 2 行 y=256–511 | walk 0 | walk 1 | walk 2 | walk 3 | walk 4 | walk 5 |
| 第 3 行 y=512–767 | attack 0 | attack 1 | attack 2 | attack 3 | attack 4 | 空 |
| 第 4 行 y=768–1023 | death 0 | death 1 | death 2 | death 3 | death 4 | death 5 |

- 空格必须完全透明，不能画占位小人、文字、网格线、编号。
- 每一格的角色比例、服装、配色、线宽、光源完全一致。
- 帧内不要画位移；脚底/中轴每格一致。

### 1.3 Walk 6 帧强制循环（必须照做）

**不能再出现“6 帧几乎一样、只有一条腿在迈”的 walk。**
6 帧必须是完整交替步态：接触 → 下沉 → 过腿 → 反向接触 → 反向下沉 → 反向过腿 → 回到第 0 帧。

| 帧 | 相位 | 屏幕左腿 | 屏幕右腿 | 身体/脚底 |
| --- | --- | --- | --- | --- |
| walk_00 | 接触 A | 前脚向前（脚 x≈48, y≈124） | 后脚在后（x≈80, y≈127） | 身体基准；双脚分开 |
| walk_01 | 下沉 A | 前脚踩实（x≈56, y≈127） | 后脚脚跟抬起（x≈76, y≈118） | 身体下沉 2px |
| walk_02 | 过腿 A | 支撑腿（x≈62, y≈127） | 膝盖抬起、脚离地（x≈74, y≈108） | 身体抬高 2px |
| walk_03 | 接触 B | 后脚在后（x≈48, y≈127） | 前脚向前（x≈80, y≈124） | **walk_00 的镜像** |
| walk_04 | 下沉 B | 后脚脚跟抬起（x≈52, y≈118） | 前脚踩实（x≈72, y≈127） | **walk_01 的镜像** |
| walk_05 | 过腿 B | 膝盖抬起、脚离地（x≈54, y≈108） | 支撑腿（x≈66, y≈127） | **walk_02 的镜像；接回 walk_00** |

- 每帧至少一条腿的位置必须变化；**不允许重复帧/复制帧**。
- 0↔3、1↔4、2↔5 必须左右镜像；5 接回 0 时不能跳。
- 上表是**最终 128 坐标**；AI 的 256 格请把这些位移翻倍（脚离地 16~24px，身体上下 4px）。
- 至少一只脚离地 8~12px（最终 128）；双腿始终可见，裙子不能盖住膝盖/脚。
- 根节点不横移；帧内只画原地踏步。
- 法杖跟随身体上下，不要为了走路把法杖裁出画面。

---

## 2. Sylwen 设计锁（提示词必须写死）

**森林精灵，不是法师。**

- 白色/象牙色长发，尖耳，浅肤色，绿色眼睛。
- 墨绿色连衣裙/束腰短袍，A 字下摆，能看见腿。
- 棕色皮带；**右手握一根森林法杖**：深棕木杖，杖顶绿色叶形晶体/小藤蔓，杖底近地；不是法师的大水晶球杖。
- 腰间可挂小皮袋；**不再把法术书当武器**。
- 细枝/荆棘头冠（深棕）；灰褐色短靴。
- 3/4 正面全身；头身比约 1:4.5；五官简化。
- **禁止**：尖顶法师帽、长袍、胡子、法师塔、魔法阵背景、法术书当武器、写实皮肤、3D 渲染；法杖允许，但不要画成法师大水晶球杖。
- 身份必须正面可辨：**白长发 + 尖耳 + 绿裙 + 森林法杖 + 荆棘冠**。
- **法杖规格**：AI 256 格中，杖顶约 y=20、杖底约 y=252、杖身约 x=172、握点约 y=144、杖身 6~8px；最终 128 格中，杖顶约 y=10、杖底约 y=126、杖身约 x=86、握点约 y=72、杖身 3~4px。每一帧都要在画面内，攻击帧举杖/挥杖，不裁切。

### 配色

| 部位 | 主色 | 亮部 | 暗部 |
| --- | --- | --- | --- |
| 描边 | #1E1826 | — | — |
| 皮肤 | #F2CEA6 | #FFE1C0 | #C69870 |
| 头发 | #F5F1E8 | #FFFFFF | #C9C1B8 |
| 绿裙 | #2F6B3A | #3F8A4A | #1E4528 |
| 皮带/头冠 | #6A4A2A | #A56A3A | #3E2A18 |
| 法杖木 | #5B3A22 | #8A5A32 | #32200F |
| 杖顶晶体/叶 | #5FBF6A | #B8E89A | #2F6B3A |
| 靴子 | #3A3A3A | #5A5A5A | #202020 |
| 眼睛 | #7FBF6A | #B8E89A | #3F6A32 |

- 最终 16~24 色；1px 深色描边；左上光。
- 生成时可以更细，但后期会收敛到 24 色以内。

---

## 3. 可直接复制的 Prompt（英文）

> 把下面整段复制给 AI。若工具支持参考图，同时上传上方 `sylwen_pose_sheet_reference.png`。

```text
Create ONE 1536x1024 px RGBA sprite sheet, exactly 6 columns x 4 rows, 256x256 px per cell,
no gutters, no grid lines, no borders, no text, no labels.

Character: Sylwen, a forest elf girl. Long ivory-white hair, pointed ears, pale skin,
green eyes, dark green belted tunic dress with A-line hem, brown leather belt,
a slender natural wooden staff in her right hand: dark brown shaft, a small green
leaf-shaped crystal at the top, thin vine wrap; the staff is visible in every frame
and spans from near the top of the cell (y≈20) to the ground (y≈252).
No spellbook in her hands. Use the attached reference for the same face, hair, dress,
staff, palette and proportions.
A thin brown thorn-branch circlet, grey-brown short boots.
No wizard hat, no long robe, no beard, no giant crystal orb on the staff.
Full body, front 3/4 view, centered in every cell at x=128, feet baseline y=254,
visible body height 232 px, top of head around y=22.

Same character, same outfit, same palette, same proportions, same lighting in every cell.
Chunky readable silhouette, flat colors, 3-4 tone cel shading, thick dark outline (#1E1826),
left-top light, crisp pixel-art-inspired edges, no anti-aliasing at final size.

Layout:
Row 1 y=0-255: idle 0, idle 1, idle 2, idle 3 in cells 0-3; cells 4-5 completely empty/transparent.
Row 2 y=256-511: walk 0, walk 1, walk 2, walk 3, walk 4, walk 5 in cells 0-5.
WALK CYCLE (critical): these 6 walk frames must be a real alternating cycle, NOT six copies:
walk 0 contact A (front foot forward, back foot back, both feet separated);
walk 1 down A (front planted, back heel lifted, body down 4px in 256 = 2px final);
walk 2 passing A (back knee lifted 16-24px in the 256 cell = 8-12px final, body up 4px in 256 = 2px final);
walk 3 contact B (mirror of walk 0);
walk 4 down B (mirror of walk 1);
walk 5 passing B (mirror of walk 2, loops back to walk 0).
Every frame must visibly change at least one leg; both legs and boots visible; no duplicate poses; no sliding; root stays in place.
The attached reference is the latest version; still follow the WALK CYCLE table below exactly.
Row 3 y=512-767: attack 0, attack 1, attack 2, attack 3, attack 4 in cells 0-4; cell 5 empty.
She raises/swings the staff in the attack poses, keeping it inside the cell.
Row 4 y=768-1023: death 0, death 1, death 2, death 3, death 4, death 5 in cells 0-5.

Transparent background. No ground, no shadow, no frame, no text, no watermark.
```

### 负面 Prompt

```text
wizard hat, pointed hat, long robe, beard, spellbook, book as weapon,
wizard staff with a giant crystal orb, mage, wizard, multiple characters,
duplicate walk poses, identical leg positions, same leg only, both feet together,
sliding walk, hidden legs, walk without foot lift, changing outfit, different palette,
changing proportions, 3D render, photorealistic skin,
strong perspective, background, floor, ground shadow, text, watermark, frame, border,
grid lines, labels, extra limbs, cropped head, cut feet, blurry, anti-aliased edges
```

### 透明底不稳定时

把最后一句换成：

```text
solid pure magenta background (#FF00FF), no shadow, no gradient, no ground
```

后期抠品红，不要用白底。

### 如果工具最大只能 1024×1024

不要擅自把 6×4 压成 170px 格。改为：
- 按动作分 4 张：idle / walk / attack / death，每张 1024×1024 的 3×2 pose sheet；
- 仍然同一角色、同一套配色/比例；
- 最终按本文 6×4 / 128 规则重排。
但如果工具支持 1536×1024，**优先直接出本文的 6×4**。

---

## 4. 四元素微精灵图标（96×96）

四个旧“法师”不再画。要画的是 **非人形元素小精灵**：漂浮、结晶核心、没有脸/帽子/长袍/胡子/法杖。

### 4.1 AI 生成规格

| 项目 | 值 |
| --- | --- |
| AI 图 | **1024×1024 RGBA**，2×2，每格 512×512 |
| 最终 | **96×96 RGBA**，每张单独导出 |
| 主体 | 一个漂浮元素精灵；透明底；无地面/阴影/文字/边框 |
| 风格 | 同 Sylwen：平涂、粗深色描边、左上光、3~4 档明暗 |

### 4.2 四格设计

| 格 | 元素 | 造型 | 主色 |
| --- | --- | --- | --- |
| 左上 | 火 | 小火苗/余烬精灵，红色结晶核心，短火尾 | #C8543C / #FCBE6C / #7A2E24 |
| 右上 | 冰 | 冰晶/雪花精灵，青白结晶核心，冷雾 | #6EA0D8 / #D0EEFF / #3E5072 |
| 左下 | 风 | 青绿旋风/羽毛精灵，风环核心 | #60BAA8 / #C6F8EA / #3A5C58 |
| 右下 | 秘法 | 紫色符文球/星尘精灵，金色符文核心 | #9686EC / #C6C0D4 / #4A4272 |

### 4.3 可直接复制的 Prompt

```text
Create ONE 1024x1024 px RGBA icon sheet, exactly 2 columns x 2 rows, 512x512 px per cell,
no gutters, no grid lines, no text, transparent background.

Four floating elemental micro-spirits, NOT humanoid, NO faces, NO wizard hats, NO robes, NO beards:
top-left: fire ember wisp with a red-orange crystal core and short flame tail;
top-right: ice crystal wisp with a cyan-white crystal core and cold mist;
bottom-left: wind swirl wisp with a teal-green ring core and feather-like swirl;
bottom-right: arcane rune orb with a violet crystal core and golden rune ring.
Each spirit centered in its cell, single subject, chunky readable silhouette,
flat colors, thick dark outline (#1E1826), left-top light, 3-4 tone cel shading,
crisp edges, no ground, no shadow, no frame, no text.
```

### 4.4 负面 Prompt

```text
human, humanoid, face, wizard hat, robe, beard, staff, mage, character, background,
ground, shadow, text, watermark, frame, border, grid lines, multiple subjects per cell,
photorealistic, 3D render, blurry
```

**最终导出：**

```text
assets/sprites/ui/portrait_fire.png     96×96
assets/sprites/ui/portrait_ice.png      96×96
assets/sprites/ui/portrait_wind.png     96×96
assets/sprites/ui/portrait_arcane.png   96×96
```

> 旧的 `portrait_*.png` 是尖帽法师头像，必须全部替换，不能继续用。

---

## 5. 后期处理（我们做，不是 AI 的要求）

1. 收 1536×1024 透明 PNG；品红底先抠底。
2. 按 6×4 切成 24 个 256×256 格；空格保留透明。
3. 只保留 21 个有效帧，按 idle/walk/attack/death 重命名。
4. 归一化：中轴 128→64，脚底 254→127，可视身高 232→116。
5. 缩到 128×128（NEAREST），收敛到 24 色以内，补 1px `#1E1826` 描边。
6. 去半透明毛边：alpha 二值化，边缘补实色。
7. 存单帧：`assets/sprites/actors/sylwen_player/<action>_<nn>.png`。
8. 归档完整 768×512：`sylwen_pose_sheet_768x512.png`。

---

## 6. 验收清单

- [ ] 整张 1536×1024，严格 6×4，每格 256；没有网格线/文字
- [ ] 角色是 Sylwen：白长发、尖耳、绿裙、**森林法杖**、荆棘冠
- [ ] **没有**法师帽/长袍/胡子/法术书当武器；**法杖在每一帧内，不裁切**
- [ ] 21 帧：idle4/walk6/attack5/death6；3 个空格透明
- [ ] walk 6 帧是完整交替步态：0/3、1/4、2/5 左右镜像，5 接回 0；没有 6 张重复/只迈一条腿
- [ ] walk 每帧至少一只脚离地 8~12px，身体有 2px 上下，双腿/靴子可见
- [ ] 每格脚底/中轴/比例/配色一致
- [ ] 透明底（或纯品红可抠）；无地面/阴影/文字/边框
- [ ] 最终 128×128、脚底 y=127、中轴 x=64、15 FPS
- [ ] 四微精灵 96×96、非人形、四元素可辨、无旧法师头像

## 7. 不要做的事

- ❌ 再画四个尖帽法师 / 四个换色法师
- ❌ 把 Sylwen 画成法师（尖帽、长袍、胡子、大水晶球法师杖）
- ❌ 法术书当武器；或照抄参考图里的书
- ❌ 画 6 张几乎一样的 walk / 只迈一条腿 / 双腿并在一起滑行
- ❌ 让 AI 直接出 64×64（本版 Sylwen 是 128；AI 出 1536 再缩）
- ❌ 多角色、四视图、角色设定表（pose sheet 除外）
- ❌ 白底/灰格底/场景底/地面阴影
- ❌ 写实皮肤、3D 渲染、景深、强透视
