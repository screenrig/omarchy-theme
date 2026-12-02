#!/usr/bin/env python3
"""Build the screenRIG Plymouth and SDDM assets from the brand masters.

Run from anywhere: python3 boot/build-assets.py
Writes into ../plymouth and ../sddm/screenrig. Needs rsvg-convert, pycairo, PIL.
The logomark paths are the approved master's, verbatim; only the eyes move.
"""
import math
import shutil
import subprocess
from pathlib import Path

import cairo
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
THEME = HERE.parent
BRAND = THEME.parent / "marketing" / "brand"
PLY = THEME / "plymouth"
SDDM = THEME / "sddm" / "screenrig"

GROUND = "#2A3547"
WELL = (0x20, 0x2A, 0x38)
FG = (0xD3, 0xD8, 0xE0)
MUTED = (0x9C, 0xA3, 0xAF)
AMBER = (0xF8, 0xB3, 0x34)

FRAME = ("M40 40H216Q240 40 240 64V192Q240 216 216 216H40Q16 216 16 192V64Q16 40 40 40Z "
         "M108 60H220V168Q220 196 192 196H36V154L86 72Q94 60 108 60Z")
FACE = "M108 60H220V168Q220 196 192 196H36V154L86 72Q94 60 108 60Z"
EYE_L, EYE_R, EYE_R0 = (100, 118), (166, 118), 14
CLOSED_RY = 1.5  # a blink squashes the circles to a thin line


def ease(t):
    return 0.5 - 0.5 * math.cos(math.pi * max(0.0, min(1.0, t)))


def eye_timeline():
    """64 frames of (dx, dy, ry). Played at 12.5 fps: about 5 s per loop."""
    frames = []

    def hold(n, dx=0.0, dy=0.0, ry=EYE_R0):
        frames.extend([(dx, dy, ry)] * n)

    def move(n, a, b):
        for i in range(1, n + 1):
            t = ease(i / n)
            frames.append((a + (b - a) * t, 0.0, EYE_R0))

    hold(14)                                   # open, centred
    for i in range(1, 7):                      # slow blink: close 3, open 3
        k = abs(3 - i) / 3.0                   # 2/3,1/3,0,1/3,2/3,1
        frames.append((0.0, 0.0, CLOSED_RY + (EYE_R0 - CLOSED_RY) * ease(k)))
    hold(8)
    move(5, 0, -10); hold(7, -10)              # glance left
    move(7, -10, 10); hold(7, 10)              # glance right
    move(5, 10, 0); hold(5)                    # back to centre
    assert len(frames) == 64, len(frames)
    return frames


def mark_svg(dx=0.0, dy=0.0, ry=EYE_R0):
    eyes = "".join(
        f'<ellipse cx="{cx + dx:.3f}" cy="{cy + dy:.3f}" rx="{EYE_R0}" ry="{ry:.3f}" fill="#FFFFFF"/>'
        for cx, cy in (EYE_L, EYE_R))
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">'
            f'<path fill="#F8B334" fill-rule="evenodd" d="{FRAME}"/>'
            f'<path fill="{GROUND}" d="{FACE}"/>{eyes}</svg>')


def rsvg(svg, out, size):
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(out)],
                   input=svg.encode(), check=True)


def rrect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def rgb(c, a=1.0):
    return (c[0] / 255, c[1] / 255, c[2] / 255, a)


def entry_png(out, s, border, border_alpha):
    w, h = 320 * s, 40 * s
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    ctx = cairo.Context(surf)
    bw = (2 if border == AMBER else 1) * s
    rrect(ctx, 0, 0, w, h, 2 * s)
    ctx.set_source_rgba(*rgb(border, border_alpha))
    ctx.fill()
    rrect(ctx, bw, bw, w - 2 * bw, h - 2 * bw, max(0.5, 2 * s - bw))
    ctx.set_operator(cairo.OPERATOR_SOURCE)
    ctx.set_source_rgba(*rgb(WELL))
    ctx.fill()
    surf.write_to_png(str(out))


def lock_png(out, s, color):
    w, h = 16 * s, 20 * s
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    ctx = cairo.Context(surf)
    ctx.set_source_rgba(*rgb(color))
    ctx.set_line_width(2 * s)
    ctx.arc(w / 2, 8 * s, 5 * s, math.pi, 0)          # shackle
    ctx.move_to(w / 2 - 5 * s, 8 * s); ctx.line_to(w / 2 - 5 * s, 10 * s)
    ctx.move_to(w / 2 + 5 * s, 8 * s); ctx.line_to(w / 2 + 5 * s, 10 * s)
    ctx.stroke()
    rrect(ctx, 0, 9 * s, w, 11 * s, 2 * s)              # body
    ctx.fill()
    ctx.set_operator(cairo.OPERATOR_CLEAR)
    ctx.rectangle(w / 2 - 1 * s, 13 * s, 2 * s, 3 * s)  # keyhole
    ctx.fill()
    surf.write_to_png(str(out))


def solid_png(out, w, h, color, alpha=1.0):
    Image.new("RGBA", (w, h), color + (round(alpha * 255),)).save(out)


def text_png(out, text, s, px=15, tracking=0.18):
    """Agave caps, muted, letter-spaced. Pre-rendered: initramfs has no Agave."""
    font = ImageFont.truetype(str(BRAND / "fonts" / "agave-regular.ttf"), px * s)
    gap = tracking * px * s
    widths = [font.getlength(ch) for ch in text]
    w = math.ceil(sum(widths) + gap * (len(text) - 1)) + 2
    asc, desc = font.getmetrics()
    im = Image.new("RGBA", (w, asc + desc), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x = 1.0
    for ch, cw in zip(text, widths):
        d.text((x, 0), ch, font=font, fill=MUTED + (255,))
        x += cw + gap
    im.save(out)


def main():
    for old in PLY.glob("*.png"):
        old.unlink()
    frames = eye_timeline()
    for s, size in ((1, 160), (2, 320)):
        for i, (dx, dy, ry) in enumerate(frames):
            rsvg(mark_svg(dx, dy, ry), PLY / f"eyes{s}x-{i}.png", size)
        rsvg(mark_svg(ry=CLOSED_RY), PLY / f"eyes{s}x-closed.png", size)
        rsvg(mark_svg(dy=10), PLY / f"eyes{s}x-down.png", size)
        entry_png(PLY / f"entry{s}x.png", s, AMBER, 1.0)
        lock_png(PLY / f"lock{s}x.png", s, MUTED)
        solid_png(PLY / f"bullet{s}x.png", 6 * s, 6 * s, AMBER)
        solid_png(PLY / f"progress_box{s}x.png", 240 * s, 2 * s, FG, 0.12)
        solid_png(PLY / f"progress_bar{s}x.png", 240 * s, 2 * s, AMBER)
        text_png(PLY / f"text{s}x-reboot.png", "RESTARTING", s)
        text_png(PLY / f"text{s}x-shutdown.png", "SHUTTING DOWN", s)

    # SDDM: fonts, wordmark raster (canonical trimmed export, downscaled), hero.
    (SDDM / "fonts").mkdir(exist_ok=True)
    for f in ("agave-regular.ttf", "agave-bold.ttf", "LICENSE.txt"):
        shutil.copy2(BRAND / "fonts" / f, SDDM / "fonts" / f)
    wm = Image.open(BRAND / "logos" / "png" / "screenrig-wordmark.png")
    wm.resize((960, round(960 * wm.height / wm.width)), Image.LANCZOS).save(SDDM / "wordmark.png")
    shutil.copy2(THEME / "backgrounds" / "01-screenrig-hero-head.jpg", SDDM / "background.jpg")
    rsvg(mark_svg(), SDDM / "preview-mark.png", 256)


if __name__ == "__main__":
    main()
