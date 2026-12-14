#!/usr/bin/env python3
"""トレイアイコン（src/icons/us.ico, jis.ico）を生成する。

  pip install pillow
  python tools/make_icons.py [フォントファイル]

US配列モード = 青地に「US」、JIS配列モード（補正オフ）= 灰地に「JP」。
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "src" / "icons"
FONT_CANDIDATES = [
    "C:/Windows/Fonts/arialbd.ttf",
    "C:/Windows/Fonts/segoeuib.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/Library/Fonts/Arial Bold.ttf",
]
SIZES = [16, 20, 24, 32, 48, 64, 256]


def find_font() -> str:
    if len(sys.argv) > 1:
        return sys.argv[1]
    for f in FONT_CANDIDATES:
        if Path(f).exists():
            return f
    raise SystemExit("フォントが見つかりません。引数で .ttf を指定してください")


def draw(text: str, bg: str, size: int, font_path: str) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = max(2, size // 6)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=bg)
    # 文字が枠いっぱいになる最大サイズを探す
    fs = size
    while fs > 4:
        font = ImageFont.truetype(font_path, fs)
        l, t, rgt, b = d.textbbox((0, 0), text, font=font)
        if rgt - l <= size * 0.86 and b - t <= size * 0.62:
            break
        fs -= 1
    l, t, rgt, b = d.textbbox((0, 0), text, font=font)
    d.text(((size - (rgt - l)) / 2 - l, (size - (b - t)) / 2 - t), text, font=font, fill="white")
    return img


def main() -> None:
    font = find_font()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, text, bg in [("us", "US", "#1f6feb"), ("jis", "JP", "#6e7681")]:
        frames = [draw(text, bg, s, font) for s in SIZES]
        frames[-1].save(OUT / f"{name}.ico", sizes=[(s, s) for s in SIZES],
                        append_images=frames[:-1])
        print("wrote", OUT / f"{name}.ico")


if __name__ == "__main__":
    main()
