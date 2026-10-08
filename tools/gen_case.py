"""背包（打开的皮箱）框 + 法器（法杖）图标。

皮箱按 600x360 画、再 NEAREST ×2 成 1200x720 ——
和界面里其它美术一样，先小画布画干净再整数倍放大。

用法：python3 tools/gen_case.py
规格见 docs/美术标准.md 的「背包 · 皮箱」一节。
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PIL import Image, ImageDraw          # noqa: E402

from gen_art_pixel import OUT_DIR, _art, _box, _ink_outline, _save   # noqa: E402

UI = OUT_DIR / "ui"

LEATHER = (108, 68, 46, 255)
LEATHER_D = (74, 44, 30, 255)
LEATHER_L = (142, 94, 62, 255)
LINING = (62, 42, 40, 255)
LINING_D = (44, 29, 30, 255)
BRASS = (196, 158, 84, 255)
BRASS_D = (140, 106, 52, 255)
STITCH = (214, 186, 132, 255)


def case_frame() -> None:
    """打开的皮箱。左右两页各留一块内衬，界面把网格摆进去。"""
    w, h = 600, 360
    img, d = _art(w, h)

    # 箱体
    d.rounded_rectangle(_box(18, 26, 582, 336), radius=18, fill=LEATHER)
    d.rounded_rectangle(_box(18, 26, 582, 336), radius=18, outline=LEATHER_D, width=4)
    # 上沿提亮，下沿压暗
    d.rounded_rectangle(_box(24, 30, 576, 60), radius=14, fill=LEATHER_L)
    d.rounded_rectangle(_box(24, 300, 576, 332), radius=14, fill=LEATHER_D)
    # 左右两侧的提手
    for x0 in (2, 566):
        d.rounded_rectangle(_box(x0, 148, x0 + 24, 212), radius=12, fill=LEATHER_D)
        d.rounded_rectangle(_box(x0 + 4, 152, x0 + 20, 208), radius=10, fill=LEATHER)
    # 中缝（书脊）
    d.rectangle(_box(288, 22, 312, 340), fill=LEATHER_D)
    d.line([(292, 30), (292, 332)], fill=LEATHER_L)
    d.line([(308, 30), (308, 332)], fill=LEATHER)
    # 中缝上的两个铜扣
    for y in (96, 250):
        d.rounded_rectangle(_box(284, y, 316, y + 26), radius=6, fill=BRASS)
        d.rounded_rectangle(_box(288, y + 4, 312, y + 22), radius=4, fill=BRASS_D)

    # 两页内衬：界面把网格摆在这两块上
    for x0, x1 in ((46, 276), (324, 554)):
        d.rounded_rectangle(_box(x0, 58, x1, 312), radius=8, fill=LINING)
        d.rounded_rectangle(_box(x0, 58, x1, 312), radius=8, outline=LINING_D, width=3)
        # 内衬缝线
        d.rounded_rectangle(_box(x0 + 5, 63, x1 - 5, 307), radius=6, outline=STITCH, width=1)

    _save(_ink_outline(img), 2, UI / "case_frame.png")


def staff_icon() -> None:
    """法杖图标。64x64 —— 杖身 + 杖头晶石，和角色手里那把同一个配色。"""
    img, d = _art(64, 64)
    # 杖身：斜着从右下到左上
    d.polygon([(20, 60), (28, 60), (46, 22), (38, 22)], fill=(122, 84, 50, 255))
    d.polygon([(24, 60), (28, 60), (46, 22), (42, 22)], fill=(88, 58, 34, 255))
    for i in range(4):
        y = 30 + i * 7
        d.line([(26 + i, y), (40 + i, y)], fill=(88, 58, 34, 255))
    # 杖头的托
    d.polygon([(30, 24), (46, 12), (52, 22), (40, 32)], fill=BRASS)
    d.polygon([(40, 32), (52, 22), (52, 28), (42, 36)], fill=BRASS_D)
    # 晶石
    d.polygon([(46, 4), (56, 14), (48, 26), (38, 16)], fill=(196, 152, 236, 255))
    d.polygon([(46, 4), (50, 14), (46, 20), (42, 14)], fill=(228, 206, 250, 255))
    _save(_ink_outline(img), 2, UI / "staff.png")


def main() -> None:
    UI.mkdir(parents=True, exist_ok=True)
    case_frame()
    staff_icon()
    print("皮箱框 + 法杖图标 →", UI)


if __name__ == "__main__":
    main()
