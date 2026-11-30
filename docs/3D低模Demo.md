# 3D 低模 Demo（Quaternius / Poly Pizza）

一个独立的 Godot 场景，用来对比 **3D 低模 + 固定 45° 相机** 与现有 2D 像素分件路线。
不替换主线游戏，只做视觉与动画验证。

> **备选方案**：本 Demo 只做技术验证，不进入主线。当前主线是 **2D 全身帧动画 15 FPS**，见 [美术标准.md](美术标准.md)。

## 运行

```bash
"/Applications/Godot.app/Contents/MacOS/Godot" --path . res://scenes/demo/lowpoly_demo.tscn
```

操作：**WASD 移动**，**Space 施法**，**R 重开**。场景里也会每 2.8 秒自动施一次法。

## 做了什么

- 固定 45° 相机（和游戏主视角一致）。
- Quaternius 的 4 个带动画低模：Animated Wizard / Goblin / Skeleton / Slime。
- `StandardMaterial3D` 的 TOON 漫反射 + rim；暖主光、冷补光、背后轮廓光。
- 程序化低模树/石/草丛/地面色块/萤火虫/暗角。
- 自动施法：法杖动作 + 发光法球 + OmniLight。
- 顶部标题/操作提示，底部素材署名。

## 素材与许可

| 模型 | 作者 | 许可 | 来源 |
| --- | --- | --- | --- |
| Animated Wizard | Quaternius | **CC-BY 3.0** | https://poly.pizza/m/kttbFvCl2C |
| Goblin | Quaternius | CC0 1.0 | https://poly.pizza/m/OdCOFSmEhl |
| Skeleton | Quaternius | CC0 1.0 | https://poly.pizza/m/wODZYCgX5Z |
| Slime | Quaternius | CC0 1.0 | https://poly.pizza/m/LyjSUKHKnh |

- 下载自 Poly Pizza 的直链 GLB（免登录）。
- Animated Wizard 是 CC-BY 3.0，要求署名；本 README、Demo 左下角和 `docs/demo/lowpoly_demo.png` 都已标注。
- 模型/动画版权归 Quaternius；GLB 已内嵌贴图。

## 已知限制

- 蒙皮网格的反向外扩描边会炸成巨大的紫色色块，Demo 里**先关掉了**；要专业描边需要屏幕空间 outline（深度/法线边缘检测）。
- 地面/树/石是程序化低模占位，不是正式场景资产。
- 敌人没有 AI / 碰撞 / 战斗，只有 idle 与施法展示。
- 菜单、HUD、头像仍是 2D 像素；要和 3D 世界完全统一，需要重做 UI 或走「像素化 3D」路线。

## 结论

- **3D 低模 + 现成动画**，达到「正常能看」的门槛明显低于继续做 AI 2D 分件；4 个角色风格天然统一，动画免费。
- 但要做成正式游戏，还差：屏幕空间描边、正式场景/道具、3D 化的 UI 头像、相机/碰撞/性能。
- 如果必须保留像素风，3D 不是捷径；优先 2D 素材包或 128 画布。
