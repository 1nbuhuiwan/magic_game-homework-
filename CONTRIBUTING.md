# 贡献指南

这份工程是单人/小组项目，规矩不多，但下面几条是**为了别再踩同一个坑**。

## 提交前

```bash
make ci            # 静态检查 + 全量测试，必须全绿（改了测试就 make baseline）
```

只跑相关套件也行（`bash tests/run.sh forest`），但**推之前跑一次全量**。
改了文档再跑一次 `make terms`（术语一致性检查，CI 也会跑）。

## 测试怎么写

- 测试放在 `tests/suites/<能力>_test.tscn` + 同名 `.gd`，由 `tests/run.sh` 自动发现。
- 断言打在**接缝**上：调用方和测试用同一个接口（`Progression`、`HeroStats`、关卡场景……），
  不要去摸私有字段。测私有实现的后果是重构一次、测试全红，而行为没变。
- 期望值要来自**独立来源**（标准文档、手算的样例、契约表），不要用被测代码自己算一遍再比。
- 新套件 -> `make baseline` 更新 `tests/baseline.tsv`。
- 不要在测试里写仓库文件：截图用 `Shot.shot(self, "user://...")`。

## 改键位 / 改界面

- 改键位：**测试 `input_map_test` 的红 → 改 `project.godot` → 改 README 操作表**，三步一起提交。
- 改 UI：先看 [docs/UI美术标准.md](docs/art/UI美术标准.md)；尺寸/9-slice/圆心这类硬约束写在里面。

## 改场景与美术

- 写代码前读 [docs/技术约定.md](docs/tech/技术约定.md)：广告牌、alpha cut、阴影 cull、
  "走人的平面上别摆 y>0 的薄板"这些坑都记在那儿。
- 美术标准见 [docs/](docs/README.md#美术标准)；新素材入库前按
  [docs/skills/godot-pixel-asset-acceptance/](docs/tech/skills/godot-pixel-asset-acceptance/) 走一遍验收。

## 术语：一项工作只用一种说法

- 同一个东西在文档、注释、提交信息里**用同一个词**。术语表是 [GLOSSARY.md](GLOSSARY.md)，
  旧称对照见它的「术语迁移」附录（例如 沼泽→污地、神殿→圣殿、新森林→森林关卡、
  自检→测试、主法师/祝福法师→已删除）。
- 具体到几个容易混的：**测试**（跑检查）/ **测试套件**（一个场景）；**表盘**（控件）/**色环**（数值弧）；
  **法器**（类别、槽位）/**法杖**（手上那一把）/**武器附魔**（菜单名）。
- 历史文档（HANDOFF、RePPIT、评审记录、0.1.0 的规格/可行性报告）**不改写**，
  统一加一行"历史文档"横幅指向 GLOSSARY；要读现状，看 README 和 docs/ 里的现行文档。

## 依赖方向

```
scripts/  ──>  引擎 / resources / data / assets
tests/    ──>  scripts/ 和场景
tools/    ──>  随便（工具可以碰任何东西）
```

游戏代码**不许** import `tests/` 或 `tools/`；测试和工具是在游戏代码外侧包一圈的东西。
如果发现游戏代码需要测试里的东西，说明该能力应该下沉到 `scripts/`。

## 提交信息

中文，一句话说清"改了什么、为什么"，例如：

```
刷怪不再落进河道：落点校验陆地 + 离主角 12m
桥面/河面画在地面着色器上，修站在桥上脚被切掉
```
