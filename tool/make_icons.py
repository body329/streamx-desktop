"""Draws the StreamX launcher icon and writes every Android mipmap size.

Run after `flutter create` (needs Pillow):  python tool/make_icons.py
"""
import os
from PIL import Image, ImageDraw

SIZE = 1024
VIOLET = (124, 92, 255)
PINK = (255, 77, 157)


def gradient(size):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(int(VIOLET[i] + (PINK[i] - VIOLET[i]) * t) for i in range(3))
    return img


def draw_icon(rounded):
    base = gradient(SIZE).convert("RGBA")
    d = ImageDraw.Draw(base)
    # play triangle, optically centred
    cx, cy, h = SIZE * 0.53, SIZE * 0.5, SIZE * 0.36
    d.polygon([(cx - h * 0.62, cy - h / 2 * 1.35), (cx - h * 0.62, cy + h / 2 * 1.35), (cx + h * 0.78, cy)], fill=(255, 255, 255, 255))
    if not rounded:
        return base
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], radius=int(SIZE * 0.22), fill=255)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.paste(base, (0, 0), mask)
    return out


def main():
    res = os.path.join("android", "app", "src", "main", "res")
    sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    icon = draw_icon(True)
    for name, px in sizes.items():
        folder = os.path.join(res, f"mipmap-{name}")
        os.makedirs(folder, exist_ok=True)
        icon.resize((px, px), Image.LANCZOS).save(os.path.join(folder, "ic_launcher.png"))
    # Remove adaptive-icon xml if a newer template ships one, so our PNG is used.
    for folder in ("mipmap-anydpi-v26", "mipmap-anydpi-v33"):
        p = os.path.join(res, folder, "ic_launcher.xml")
        if os.path.exists(p):
            os.remove(p)
    print("icons written")


if __name__ == "__main__":
    main()
