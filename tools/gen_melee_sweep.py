"""Melee sweep sprite: a flat, pale fan-arc (bright middle, faded tips).

Output: assets/sprites/melee_sweep.png (drawn 32x32, upscaled 2x to 64x64).
In game it is a flat quad facing the attack direction; the arc sits at the
melee reach (radius 2.6m / half angle 100deg).

Usage: python3 tools/gen_melee_sweep.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "melee_sweep.png"

CENTER_DEG = 270.0


def sweep() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    # three layers, wide+faint to narrow+bright, so the tips fade out
    for width, half_span, alpha in (
            (3, 100.0, 70),
            (4, 80.0, 150),
            (5, 55.0, 255),
    ):
        layer = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.arc((2, 2, 29, 29), CENTER_DEG - half_span, CENTER_DEG + half_span,
              fill=(255, 246, 226, alpha), width=width)
        img.alpha_composite(layer)
    return img


def main() -> None:
    img = sweep()
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(OUT)
    print("wrote", OUT.name)


if __name__ == "__main__":
    main()
