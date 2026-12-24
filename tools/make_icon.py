"""Gera o ícone da App Carro (1024×1024, sem transparência): um conta-rotações com ondas de som.

Uso: python3 tools/make_icon.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 4  # desenha em ponto grande e reduz, para as linhas ficarem suaves
OUT = Path(__file__).resolve().parent.parent / "AppCarro/Assets.xcassets/AppIcon.appiconset/icon-1024.png"


def main() -> None:
    s = SIZE * SCALE
    img = Image.new("RGB", (s, s))
    draw = ImageDraw.Draw(img)

    # Fundo escuro em degradé vertical.
    for y in range(s):
        t = y / s
        draw.line([(0, y), (s, y)], fill=(int(18 + 10 * t), int(20 + 8 * t), int(30 + 14 * t)))

    cx, cy, r = s / 2, s * 0.54, s * 0.33
    box = [cx - r, cy - r, cx + r, cy + r]
    width = int(s * 0.055)
    # Arco de 270° (PIL conta os ângulos no sentido dos ponteiros a partir das 3 horas).
    draw.arc(box, 135, 405, fill=(70, 74, 90), width=width)
    draw.arc(box, 135, 330, fill=(255, 140, 0), width=width)
    draw.arc(box, 350, 405, fill=(230, 40, 40), width=width)

    # Marcas da escala.
    for i in range(11):
        a = math.radians(135 + 27 * i)
        r1, r2 = r * 0.78, r * 0.88
        draw.line(
            [(cx + r1 * math.cos(a), cy + r1 * math.sin(a)), (cx + r2 * math.cos(a), cy + r2 * math.sin(a))],
            fill=(220, 220, 230),
            width=int(s * 0.012),
        )

    # Ponteiro.
    a = math.radians(300)
    tip = (cx + r * 0.8 * math.cos(a), cy + r * 0.8 * math.sin(a))
    draw.line([(cx, cy), tip], fill=(255, 255, 255), width=int(s * 0.022))
    hub = s * 0.04
    draw.ellipse([cx - hub, cy - hub, cx + hub, cy + hub], fill=(255, 255, 255))

    # Ondas de som por baixo do centro.
    for k, rr in enumerate([0.12, 0.19, 0.26]):
        rad = s * rr
        draw.arc(
            [cx - rad, cy + s * 0.05 - rad, cx + rad, cy + s * 0.05 + rad],
            60, 120,
            fill=(255, 140, 0) if k == 0 else (255, 180, 80),
            width=int(s * 0.018),
        )

    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((SIZE, SIZE), Image.LANCZOS).save(OUT, "PNG")
    print(f"Ícone gravado em {OUT}")


if __name__ == "__main__":
    main()
