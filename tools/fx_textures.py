"""Текстуры эффектов попадания (декали): пятна крови, порезы, трещины на кости.
Рисуются многоугольниками — под low poly. Запуск: python3 tools/fx_textures.py → assets/textures/fx/*.png.
Потом redot --headless --path . --import."""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "fx")
S = 256


def blob(draw, cx, cy, r, color, points=9, jitter=0.35, rnd=random):
    pts = []
    for i in range(points):
        a = 2 * math.pi * i / points + rnd.uniform(-0.2, 0.2)
        rr = r * (1 + rnd.uniform(-jitter, jitter))
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    draw.polygon(pts, fill=color)


def splatter(name, seed, base, dark):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    blob(d, c, c, S * 0.2, base, 11, 0.4, rnd)
    for _ in range(5):
        blob(d, c + rnd.uniform(-30, 30), c + rnd.uniform(-30, 30), S * rnd.uniform(0.07, 0.12), base, 7, 0.4, rnd)
    # Брызги лучами от центра: капли тянутся и мельчают.
    for _ in range(rnd.randint(9, 13)):
        a = rnd.uniform(0, 2 * math.pi)
        dist = S * rnd.uniform(0.22, 0.44)
        for k in range(rnd.randint(1, 3)):
            t = dist * (0.75 + 0.18 * k)
            r = S * rnd.uniform(0.012, 0.035) / (1 + k * 0.6)
            blob(d, c + math.cos(a) * t, c + math.sin(a) * t, r, base, 6, 0.3, rnd)
    # Тёмная сердцевина.
    blob(d, c + rnd.uniform(-8, 8), c + rnd.uniform(-8, 8), S * 0.1, dark, 8, 0.35, rnd)
    img.save(os.path.join(OUT, name))


def slash(d, x0, y0, x1, y1, w, color):
    """Порез — вытянутый ромб, острый на концах."""
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    nx, ny = -(y1 - y0), x1 - x0
    n = math.hypot(nx, ny) or 1
    nx, ny = nx / n * w, ny / n * w
    d.polygon([(x0, y0), (mx + nx, my + ny), (x1, y1), (mx - nx, my - ny)], fill=color)


def cuts(name, seed):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i in range(3):
        y = S * (0.35 + 0.15 * i) + rnd.uniform(-10, 10)
        x0, x1 = S * rnd.uniform(0.12, 0.25), S * rnd.uniform(0.75, 0.9)
        y0, y1 = y + rnd.uniform(-35, -15), y + rnd.uniform(15, 35)
        slash(d, x0, y0, x1, y1, 9 - i * 2, (120, 12, 10, 235))        # края раны
        slash(d, x0 + 6, y0 + 2, x1 - 6, y1 - 2, 4 - i, (35, 0, 0, 255))  # глубина
        # Потёки вниз из середины пореза.
        for _ in range(rnd.randint(1, 3)):
            t = rnd.uniform(0.3, 0.7)
            px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            ln = rnd.uniform(12, 40)
            d.polygon([(px - 2.5, py), (px + 2.5, py), (px + 1, py + ln), (px - 1, py + ln)], fill=(90, 6, 6, 220))
            blob(d, px, py + ln, 3, (90, 6, 6, 220), 6, 0.2, rnd)
    img.save(os.path.join(OUT, name))


def cracks(name, seed):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    blob(d, c, c, 14, (40, 34, 28, 230), 7, 0.3, rnd)               # выбоина
    for _ in range(7):
        a = rnd.uniform(0, 2 * math.pi)
        x, y = c, c
        for seg in range(rnd.randint(3, 5)):
            a += rnd.uniform(-0.6, 0.6)
            ln = rnd.uniform(12, 26)
            nx, ny = x + math.cos(a) * ln, y + math.sin(a) * ln
            slash(d, x, y, nx, ny, max(3.0 - seg * 0.6, 1.0), (45, 38, 30, 230))
            x, y = nx, ny
    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(OUT, name))


os.makedirs(OUT, exist_ok=True)
splatter("blood_splatter.png", 3, (92, 8, 6, 235), (45, 2, 2, 250))
splatter("ichor_splatter.png", 7, (10, 10, 12, 235), (0, 0, 0, 250))
cuts("wound_cuts.png", 5)
cracks("bone_cracks.png", 11)
print("готово:", sorted(os.listdir(OUT)))
