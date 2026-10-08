# 交接文档 · 2026-10-09

上一个对话（"讨论2.5D魔法割草游戏设计"）因为历史里塞了 170 张全尺寸截图、
请求体涨到 107MB，被 deepseek 接口以 `413 Payload Too Large` 拒收，救不回来了。
这份文档是它的接续说明。**新对话先读这份，不要试图去翻旧对话。**

## 这是个什么项目

`Mage Odyssey` —— 2.5D 俯视角魔法师割草游戏（类吸血鬼幸存者），Godot 4.7，PC。
画面固定为「3D 场景 + 2D 广告牌精灵 + 45° 俯视相机」。
差异化玩法是三条生存数值（温度/湿度/精神）压进快节奏战斗。
细节看 `README.md`、`docs/游戏说明.md`。

## 当前在做的功能：法器（法杖）+ 皮箱背包 + 祝福卷轴

上一轮用户的四个要求，**前三个已做完、第四个没做**：

1. ✅ 祝福卷轴插在法器上就一直插着，用法器放它**不消耗**（拔下来才回背包）。
2. ✅ 做了法杖：`STAFF` 常量 + `assets/sprites/ui/staff.png`（3 个卷轴槽 `WEAPON_SLOTS`）。
3. ✅ 做了皮箱背包 UI（`scripts/ui/book_ui.gd` 重写，`assets/sprites/ui/case_frame.png`）。
4. ❌ **还没做：让用户自己挑"现在卷轴里哪些是祝福卷轴"。**
   目前仍写死在 `scripts/core/spell_book.gd` 的 `SCROLL_KIND` 表里（6 个 BLESSED：
   greed / calm / insulation / dry_ward / vitality / focus，共 14 张卷轴）。
   要做成可交互的挑选界面，选完回写这张表。

## 未提交的改动（都在磁盘上，没丢）

```
 M scripts/core/spell_book.gd     # weapon_scrolls 槽位、attach/detach、_staff_bonus
 M scripts/ui/book_ui.gd          # 皮箱背包界面
?? assets/sprites/ui/case_frame.png  (+ .import)
?? assets/sprites/ui/staff.png       (+ .import)
?? tools/gen_case.py                 # 生成上面两张图
?? tools/_bag.gd / _bag.tscn         # 临时截图工具（下划线前缀，可留可删）
?? docs/bag_case.png                 # 背包截图
```

最近一次提交：`6949d48 新版 HUD：弧形数值表盘 + 转盘式魔法书 + 小地图，E 键放出战法术`
建议下一步先把这个 checkpoint 提交掉，再动功能。

## 上轮踩过的两个坑（别重蹈）

- `TextureRect` 要**先设 `expand_mode = EXPAND_IGNORE_SIZE`，再设 `size`**；
  顺序反了会被贴图最小尺寸（64×64）顶住，怎么缩都缩不小。图标溢出格子就是这个原因。
- 用 `python3 - <<'PY'` 改 .gd 文件时，嵌套三引号容易出语法错误导致整段没写进去。
  改文件优先用 `apply_patch`。

## 怎么验证

```bash
cd /Users/Admin/Documents/codex_game
# 跑起来没报错
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://scenes/town/town.tscn --quit-after 120 2>&1 | grep -iE "SCRIPT ERROR|ERROR:"
# 拍背包截图（写 docs/bag_case.png）
/Applications/Godot.app/Contents/MacOS/Godot --path . tools/_bag.tscn
```

## 一条硬规矩

**截图进对话前先压到小尺寸**（几百 KB 以内）。上一轮就是全尺寸 PNG 一张张攒进历史，
最后把上下文撑爆、整个对话报废。要贴图先缩，或者只把关键区域裁剪放大。
