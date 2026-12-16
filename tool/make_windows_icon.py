"""Writes windows/runner/resources/app_icon.ico (run after `flutter create --platforms=windows`)."""
import os
from PIL import Image, ImageDraw

S = 256
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * 0.24), fill=(255, 181, 71, 255))
cx, cy, h = S * 0.53, S * 0.5, S * 0.36
d.polygon([(cx - h * 0.62, cy - h * 0.68), (cx - h * 0.62, cy + h * 0.68), (cx + h * 0.78, cy)], fill=(26, 18, 4, 255))
out = os.path.join("windows", "runner", "resources", "app_icon.ico")
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out, format="ICO", sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
print("windows icon written")
