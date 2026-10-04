"""生成占位美术。

骨架阶段先用手画的色块验证"3D 场景 + 2D 广告牌精灵"这套观感。
真美术资源到位后，直接替换 assets/sprites/ 下的同名文件即可，不用改任何场景。

用法：python3 tools/gen_placeholder_art.py
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "sprites"
SS = 4  # 超采样倍数：先放大画，再缩小，边缘才干净


def _canvas(w: int, h: int):
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _save(img: Image.Image, w: int, h: int, name: str) -> None:
    img.resize((w, h), Image.LANCZOS).save(OUT_DIR / name)
    print(f"wrote {name}")


def mage() -> None:
    """玩家：蓝袍、尖帽的魔法师。"""
    w = h = 64
    img, d = _canvas(w, h)
    s = SS

    # 长袍
    d.polygon([(21 * s, 60 * s), (43 * s, 60 * s), (38 * s, 33 * s), (26 * s, 33 * s)],
              fill=(72, 96, 196, 255))
    d.polygon([(27 * s, 60 * s), (34 * s, 60 * s), (33 * s, 33 * s), (29 * s, 33 * s)],
              fill=(54, 74, 164, 255))
    # 手
    d.ellipse([(15 * s, 39 * s), (24 * s, 48 * s)], fill=(242, 208, 172, 255))
    d.ellipse([(40 * s, 39 * s), (49 * s, 48 * s)], fill=(242, 208, 172, 255))
    # 头
    d.ellipse([(25 * s, 21 * s), (39 * s, 35 * s)], fill=(246, 212, 176, 255))
    # 尖帽
    d.polygon([(32 * s, 1 * s), (15 * s, 24 * s), (49 * s, 24 * s)], fill=(98, 58, 160, 255))
    d.ellipse([(12 * s, 20 * s), (52 * s, 29 * s)], fill=(116, 70, 184, 255))
    d.ellipse([(29 * s, 10 * s), (35 * s, 16 * s)], fill=(255, 226, 132, 255))
    _save(img, w, h, "player.png")


def slime() -> None:
    """最基础的敌人：史莱姆。"""
    w = h = 48
    img, d = _canvas(w, h)
    s = SS

    # 故意画成中性浅灰：怪物靠 modulate 染色来标属性，
    # 底色带绿的话火和冰染出来都是脏的。
    d.ellipse([(3 * s, 13 * s), (45 * s, 45 * s)], fill=(214, 218, 224, 255))
    d.ellipse([(3 * s, 29 * s), (45 * s, 45 * s)], fill=(160, 166, 175, 255))
    d.ellipse([(12 * s, 18 * s), (22 * s, 26 * s)], fill=(244, 247, 252, 255))
    for ex in (17, 30):
        d.ellipse([(ex * s, 25 * s), ((ex + 6) * s, 33 * s)], fill=(28, 42, 34, 255))
        d.ellipse([((ex + 2) * s, 27 * s), ((ex + 4) * s, 29 * s)], fill=(255, 255, 255, 255))
    _save(img, w, h, "enemy.png")


def npc() -> None:
    """可对话的村民。"""
    w = h = 64
    img, d = _canvas(w, h)
    s = SS

    d.polygon([(22 * s, 60 * s), (42 * s, 60 * s), (39 * s, 32 * s), (25 * s, 32 * s)],
              fill=(198, 130, 68, 255))
    d.rectangle([(25 * s, 32 * s), (39 * s, 37 * s)], fill=(180, 76, 76, 255))
    d.ellipse([(25 * s, 20 * s), (39 * s, 34 * s)], fill=(242, 208, 172, 255))
    d.chord([(23 * s, 15 * s), (41 * s, 31 * s)], 180, 360, fill=(94, 68, 50, 255))
    _save(img, w, h, "npc.png")


def projectile() -> None:
    """法术弹体：中心亮、边缘透明的发光球。"""
    w = h = 32
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = SS

    for radius, color in ((15, (150, 200, 255, 80)),
                          (11, (172, 216, 255, 140)),
                          (8, (216, 236, 255, 215)),
                          (4, (255, 255, 255, 255))):
        d.ellipse([((16 - radius) * s, (16 - radius) * s),
                   ((16 + radius) * s, (16 + radius) * s)], fill=color)
    _save(img, w, h, "projectile.png")


def shadow() -> None:
    """脚下的假阴影，用来把广告牌精灵"按"在地面上。"""
    w = h = 64
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = SS

    for i in range(12):
        t = i / 11.0
        rx = 30 - 26 * t
        ry = rx * 0.7
        alpha = int(28 + 112 * t)
        d.ellipse([((32 - rx) * s, (32 - ry) * s), ((32 + rx) * s, (32 + ry) * s)],
                  fill=(0, 0, 0, alpha))
    _save(img, w, h, "shadow.png")


def ground() -> None:
    """地面棋盘格，能直观看出角色在移动。"""
    w = h = 64
    img = Image.new("RGBA", (w, h), (44, 50, 44, 255))
    d = ImageDraw.Draw(img)

    light = (56, 64, 56, 255)
    dark = (39, 45, 39, 255)
    for y in range(2):
        for x in range(2):
            d.rectangle([x * 32, y * 32, x * 32 + 31, y * 32 + 31],
                        fill=light if (x + y) % 2 == 0 else dark)
    img.save(OUT_DIR / "ground_checker.png")
    print("wrote ground_checker.png")


def tree() -> None:
    """树。精灵底边贴地，用高度差来验证 45° 视角的透视和遮挡。"""
    w, h = 128, 160
    img, d = _canvas(w, h)
    s = SS

    # 树干
    d.polygon([(57 * s, 158 * s), (73 * s, 158 * s), (69 * s, 88 * s), (61 * s, 88 * s)],
              fill=(98, 68, 44, 255))
    d.polygon([(65 * s, 158 * s), (73 * s, 158 * s), (69 * s, 88 * s), (65 * s, 88 * s)],
              fill=(76, 52, 34, 255))
    # 两根分枝
    d.polygon([(63 * s, 106 * s), (40 * s, 80 * s), (46 * s, 74 * s), (67 * s, 100 * s)],
              fill=(90, 62, 40, 255))
    d.polygon([(67 * s, 100 * s), (90 * s, 74 * s), (95 * s, 80 * s), (70 * s, 106 * s)],
              fill=(90, 62, 40, 255))

    # 树冠
    leaf = (52, 112, 56, 255)
    leaf_light = (98, 162, 90, 255)
    leaf_dark = (34, 80, 42, 255)
    d.ellipse([(4 * s, 18 * s), (84 * s, 88 * s)], fill=leaf)
    d.ellipse([(44 * s, 6 * s), (124 * s, 78 * s)], fill=leaf)
    d.ellipse([(18 * s, 40 * s), (110 * s, 104 * s)], fill=leaf)
    d.ellipse([(38 * s, 20 * s), (96 * s, 60 * s)], fill=leaf_light)
    d.ellipse([(70 * s, 10 * s), (104 * s, 44 * s)], fill=leaf_light)
    d.ellipse([(62 * s, 66 * s), (118 * s, 102 * s)], fill=leaf_dark)
    d.ellipse([(10 * s, 62 * s), (52 * s, 96 * s)], fill=leaf_dark)
    _save(img, w, h, "tree.png")


def rock() -> None:
    """石头。低矮、横向，用来对照树的体积感。"""
    w, h = 96, 72
    img, d = _canvas(w, h)
    s = SS

    d.polygon([(8 * s, 62 * s), (20 * s, 28 * s), (44 * s, 12 * s),
               (74 * s, 22 * s), (90 * s, 48 * s), (84 * s, 64 * s)],
              fill=(120, 122, 130, 255))
    # 顶面（偏亮，暗示光从左上打来）
    d.polygon([(20 * s, 30 * s), (44 * s, 14 * s), (72 * s, 24 * s), (52 * s, 40 * s)],
              fill=(158, 161, 170, 255))
    # 右下暗面
    d.polygon([(52 * s, 40 * s), (72 * s, 24 * s), (90 * s, 48 * s),
               (84 * s, 64 * s), (56 * s, 62 * s)],
              fill=(92, 95, 104, 255))
    # 裂缝
    d.line([(44 * s, 20 * s), (50 * s, 44 * s), (40 * s, 60 * s)],
           fill=(78, 80, 88, 255), width=2 * s)
    _save(img, w, h, "rock.png")


def bush() -> None:
    """灌木。纯装饰，不挡路，用来把地面填得不那么空。"""
    w, h = 64, 48
    img, d = _canvas(w, h)
    s = SS

    leaf = (58, 118, 62, 255)
    leaf_light = (102, 164, 94, 255)
    leaf_dark = (42, 94, 50, 255)
    d.ellipse([(4 * s, 18 * s), (40 * s, 46 * s)], fill=leaf)
    d.ellipse([(22 * s, 10 * s), (60 * s, 46 * s)], fill=leaf)
    d.ellipse([(12 * s, 8 * s), (46 * s, 32 * s)], fill=leaf_light)
    d.ellipse([(34 * s, 20 * s), (58 * s, 42 * s)], fill=leaf_dark)
    _save(img, w, h, "bush.png")


def stone_tablet() -> None:
    """石碑。带一点顶面，用来检查斜面透视有没有说服力。"""
    w, h = 64, 96
    img, d = _canvas(w, h)
    s = SS

    d.polygon([(18 * s, 92 * s), (46 * s, 92 * s), (48 * s, 20 * s), (16 * s, 20 * s)],
              fill=(130, 128, 138, 255))
    d.polygon([(32 * s, 92 * s), (46 * s, 92 * s), (48 * s, 20 * s), (32 * s, 20 * s)],
              fill=(104, 102, 114, 255))
    # 顶面
    d.polygon([(16 * s, 20 * s), (48 * s, 20 * s), (44 * s, 9 * s), (20 * s, 9 * s)],
              fill=(160, 158, 168, 255))
    # 符文
    for i in range(4):
        y = 32 + i * 13
        d.rectangle([(24 * s, y * s), (40 * s, (y + 3) * s)], fill=(122, 198, 236, 255))
    _save(img, w, h, "stone_tablet.png")


def fog_vignette() -> None:
    """过湿时压在屏幕边缘的水汽。中心透明，越靠边越厚。"""
    w = h = 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c = (w - 1) / 2.0
    max_d = (c * c + c * c) ** 0.5
    for y in range(h):
        for x in range(w):
            d = (((x - c) ** 2 + (y - c) ** 2) ** 0.5) / max_d
            t = max(0.0, (d - 0.18) / 0.82)
            px[x, y] = (230, 241, 251, int(250 * (t ** 1.15)))
    img.save(OUT_DIR / "fog_vignette.png")
    print("wrote fog_vignette.png")


def heat_haze() -> None:
    """过干时飘在画面上的热浪条纹。首尾能无缝拼接。"""
    w = h = 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    tau = math.tau
    for y in range(h):
        for x in range(w):
            v = math.sin(x / w * tau * 3.0 + math.sin(y / h * tau) * 1.5)
            v += math.sin(y / h * tau * 2.0) * 0.6
            px[x, y] = (255, 238, 208, int(max(0.0, v) * 34))
    img.save(OUT_DIR / "heat_haze.png")
    print("wrote heat_haze.png")


if __name__ == "__main__":
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    mage()
    slime()
    npc()
    projectile()
    shadow()
    ground()
    tree()
    rock()
    bush()
    stone_tablet()
    fog_vignette()
    heat_haze()
