#!/usr/bin/env python3
"""Generate a clean, retina-ready macOS DMG installer background image (680x440 @2x = 1360x880).

Icon layout in Finder (logical 680x440 coordinates):
  - LakesideCottage.app : (175, 175)
  - Applications alias  : (505, 175)
"""

import os
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 1360, 880  # 2x Retina for 680x440 Finder window


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = [
        # macOS CJK system fonts
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/STHeiti Light.ttc",
        "/Library/Fonts/Arial Unicode.ttf",
        # Windows / Linux fallback for local testing
        "C:/Windows/Fonts/msyhbd.ttc" if bold else "C:/Windows/Fonts/msyh.ttc",
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                idx = 1 if (bold and path.endswith("PingFang.ttc")) else 0
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                try:
                    return ImageFont.truetype(path, size=size)
                except Exception:
                    continue
    return ImageFont.load_default()


def draw_rounded_rect(draw: ImageDraw.ImageDraw, box, radius: int, fill, outline=None, width: int = 2):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def build_background(out_path: str) -> None:
    img = Image.new("RGBA", (W, H), (14, 21, 33, 255))
    draw = ImageDraw.Draw(img)

    # Soft vertical twilight sky gradient
    for y in range(H):
        t = y / float(H - 1)
        r = int(14 + (24 - 14) * t)
        g = int(22 + (35 - 22) * t)
        b = int(36 + (54 - 36) * t)
        draw.line([(0, y), (W, y)], fill=(r, g, b, 255))

    # Subtle warm ambient glow behind the icon drop zone
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    for rad in range(360, 40, -18):
        alpha = int(12 * (1.0 - rad / 360.0))
        gdraw.ellipse((W // 2 - rad, 340 - rad // 2, W // 2 + rad, 340 + rad // 2), fill=(245, 192, 108, alpha))
    img = Image.alpha_composite(img, glow)
    draw = ImageDraw.Draw(img)

    # Top title
    font_title = load_font(38, bold=True)
    font_sub = load_font(23, bold=False)
    font_step_title = load_font(26, bold=True)
    font_step = load_font(22, bold=False)

    title_text = "Lakeside Cottage · 湖畔木屋"
    tb = draw.textbbox((0, 0), title_text, font=font_title)
    draw.text(((W - (tb[2] - tb[0])) // 2, 42), title_text, font=font_title, fill=(248, 243, 232, 255))

    sub_text = "将左侧图标拖入右侧「Applications」文件夹即可完成安装"
    sb = draw.textbbox((0, 0), sub_text, font=font_sub)
    draw.text(((W - (sb[2] - sb[0])) // 2, 96), sub_text, font=font_sub, fill=(238, 198, 128, 240))

    # Dashed drop-zone subtle card frames behind both icons
    # Left app at logical (175, 175) -> 2x (350, 350)
    # Right Applications at logical (505, 175) -> 2x (1010, 350)
    draw_rounded_rect(draw, (220, 210, 480, 495), radius=28, fill=(255, 255, 255, 14), outline=(255, 230, 180, 52), width=2)
    draw_rounded_rect(draw, (880, 210, 1140, 495), radius=28, fill=(255, 255, 255, 14), outline=(140, 205, 255, 60), width=2)

    # Warm golden drag arrow in the center (from x=555 to x=805, y=350)
    ay = 350
    draw.rounded_rectangle((555, ay - 16, 752, ay + 16), radius=16, fill=(242, 184, 92, 235))
    arrow_head = [
        (736, ay - 48),
        (812, ay),
        (736, ay + 48),
    ]
    draw.polygon(arrow_head, fill=(242, 184, 92, 245))

    # Bottom clear 3-step foolproof guide card
    card_box = (72, 558, W - 72, H - 44)
    draw_rounded_rect(
        draw,
        card_box,
        radius=24,
        fill=(10, 16, 26, 210),
        outline=(245, 200, 120, 95),
        width=2,
    )

    guide_head = "首次打开只需 3 步（无需打开终端 / 无需输入命令）："
    draw.text((108, 584), guide_head, font=font_step_title, fill=(250, 208, 126, 255))

    steps = [
        "1.  将上方「LakesideCottage」图标直接拖进右侧「Applications」文件夹",
        "2.  打开「应用程序」双击启动；若提示无法验证开发者，先点击「完成 / 好」",
        "3.  打开「系统设置 → 隐私与安全性」，滑到底部点击「仍要打开」即可畅玩！",
    ]
    sy = 640
    for line in steps:
        draw.text((108, sy), line, font=font_step, fill=(232, 238, 246, 245))
        sy += 62

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    img.convert("RGB").save(out_path, "PNG")
    print(f"Generated DMG background: {out_path} ({W}x{H})")


if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else "dmg-bg.png"
    build_background(target)
