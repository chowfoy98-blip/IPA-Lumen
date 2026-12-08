"""重新生成 App 图标：让 logo 尽可能占满画布。

读取 logo.imageset 里的 @3x 图，裁掉透明边距后按宽度铺满 1024 画布，
背景用深色径向渐变与 App 内背景一致。
输出必须是 24bpp 无 alpha 的 PNG（App Store 要求）。
"""
import os
from PIL import Image, ImageDraw

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(BASE, "MyApp", "Assets.xcassets", "logo.imageset", "logo@3x.png")
OUT = os.path.join(BASE, "MyApp", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")

CANVAS = 1024
BG_INNER = (20, 11, 22)     # 中心偏亮
BG_OUTER = (7, 6, 10)       # 边缘更深，与 App 背景一致

logo = Image.open(SRC).convert("RGBA")
bbox = logo.getbbox()
if bbox:
    logo = logo.crop(bbox)
print(f"logo 裁边后: {logo.size}")

# 按宽度铺满；上下留出的空白由渐变背景承接
w, h = logo.size
scale = CANVAS / w
new_size = (CANVAS, max(1, round(h * scale)))
logo = logo.resize(new_size, Image.LANCZOS)
print(f"缩放后: {logo.size}")

# 深色径向渐变底
bg = Image.new("RGB", (CANVAS, CANVAS), BG_OUTER)
draw = ImageDraw.Draw(bg)
cx = cy = CANVAS / 2
max_r = (CANVAS / 2) * 1.414
steps = 220
for i in range(steps, 0, -1):
    t = i / steps
    r = max_r * t
    # t 越大越靠外，颜色越暗
    k = 1.0 - t
    color = tuple(
        int(BG_OUTER[c] + (BG_INNER[c] - BG_OUTER[c]) * (k ** 1.6))
        for c in range(3)
    )
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)

# 居中合成
y_off = (CANVAS - new_size[1]) // 2
canvas = bg.convert("RGBA")
canvas.alpha_composite(logo, (0, y_off))

# 压成 24bpp 无 alpha
final = Image.new("RGB", (CANVAS, CANVAS), BG_OUTER)
final.paste(canvas.convert("RGB"), (0, 0))
final.save(OUT, "PNG", optimize=True)

size_kb = os.path.getsize(OUT) / 1024
print(f"已写入: {OUT}")
print(f"模式: {final.mode}  尺寸: {final.size}  大小: {size_kb:.1f} KB")
