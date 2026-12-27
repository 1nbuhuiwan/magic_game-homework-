# 像素资产验收清单

- [ ] 尺寸/模式符合该品类标准（例如传送门门：144×192 RGBA；立绘/怪物帧按美术标准目录）。
- [ ] 透明底干净：无白边/黑边/品红残留；`getbbox()` 在画布内、底边落点正确。
- [ ] 调色板/像素密度与同类资产一致（16-bit 像素、NEAREST、无模糊渐变）。
- [ ] 命名与目录符合映射表（如 `assets/sprites/temple/gates/<dimension_id>.png`，`dimension_id` ∈ forest/desert/ocean/swamp/volcano/glacier）。
- [ ] 资源被代码/场景引用；缺图时旧视觉有回退分支（不崩溃、不消失）。
- [ ] `make import` 已生成 `.import`，并且随图片一起提交。
- [ ] 实机截图：站在正常游戏视角看比例、遮挡、标签不重叠、亮度正常。
- [ ] 相关测试套件断言更新并通过（映射、尺寸、回退分支、状态样式如封印压暗/解锁恢复）。
- [ ] 美术标准文档（`docs/art/**`）与 `docs/README.md` 索引更新；`make check` 绿。
- [ ] 临时探针脚本删除；`git status` 只含预期文件；未 `git add -A`。
