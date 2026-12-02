#!/usr/bin/env python3
"""Composite Plymouth previews from the real theme assets.

Mirrors layout() in plymouth/screenrig.script: same density pick, same px()
rounding, same positions. Plymouth itself is not run (it needs root and a DRM
device), so these are faithful mockups, not captures.
"""
from pathlib import Path

from PIL import Image

THEME = Path(__file__).resolve().parent.parent
PLY = THEME / "plymouth"
OUT = THEME / "previews"
GROUND = (0x2A, 0x35, 0x47, 255)


def img(name, d):
    return Image.open(PLY / name.replace("{d}", str(d))).convert("RGBA")


def scaled(im, w, h):
    return im if im.size == (w, h) else im.resize((w, h), Image.BILINEAR)


def render(W, H, state, progress=0.0, bullets=0, eye=0):
    scale = H / 1080
    d = 2 if H > 1080 else 1
    px = lambda v: int(v * scale + 0.5)
    canvas = Image.new("RGBA", (W, H), GROUND)

    size = px(160)
    entry_w, entry_h = px(320), px(40)
    lock_w, lock_h = px(16), px(20)
    b_size, b_inset, b_pitch = max(3, px(6)), px(16), px(12)
    bar_w, bar_h = px(240), max(2, px(2))

    frame = {"closed": "eyes{d}x-closed.png", "down": "eyes{d}x-down.png"}.get(
        state if state in ("closed", "down") else "", f"eyes{{d}}x-{eye}.png")
    lx, ly = int(W / 2 - size / 2), int(H / 2 - size / 2)
    canvas.alpha_composite(scaled(img(frame, d), size, size), (lx, ly))
    below = ly + size + px(40)

    group = lock_w + px(12) + entry_w
    ex = int(W / 2 - group / 2 + lock_w + px(12))
    ey = below
    if state == "down":
        canvas.alpha_composite(scaled(img("entry{d}x.png", d), entry_w, entry_h), (ex, ey))
        canvas.alpha_composite(scaled(img("lock{d}x.png", d), lock_w, lock_h),
                               (ex - px(12) - lock_w, int(ey + entry_h / 2 - lock_h / 2)))
        b = scaled(img("bullet{d}x.png", d), b_size, b_size)
        for i in range(min(bullets, 21)):
            canvas.alpha_composite(b, (int(ex + b_inset + i * b_pitch), int(ey + entry_h / 2 - b_size / 2)))

    if state == "boot":
        bx, by = int(W / 2 - bar_w / 2), int(ey + entry_h / 2 - bar_h / 2)
        canvas.alpha_composite(scaled(img("progress_box{d}x.png", d), bar_w, bar_h), (bx, by))
        fill = max(1, int(bar_w * progress))
        canvas.alpha_composite(scaled(img("progress_bar{d}x.png", d), fill, bar_h), (bx, by))

    if state == "closed":
        raw = img(f"text{{d}}x-{progress}.png", d)
        t = scaled(raw, int(raw.width * scale / d + 0.5), int(raw.height * scale / d + 0.5))
        canvas.alpha_composite(t, (int(W / 2 - t.width / 2), int(ey + entry_h / 2 - t.height / 2)))
    return canvas.convert("RGB")


def main():
    OUT.mkdir(exist_ok=True)
    render(1920, 1080, "boot", progress=0.46).save(OUT / "boot.png")
    render(1920, 1080, "down", bullets=9).save(OUT / "boot-password.png")
    render(1920, 1080, "closed", progress="reboot").save(OUT / "reboot.png")
    render(1920, 1080, "closed", progress="shutdown").save(OUT / "shutdown.png")
    if "--qhd" in __import__("sys").argv:
        render(2560, 1440, "down", bullets=5).save("/srv/build/tmp/screenrig-boot/qhd-password.png")

    # The eye loop at the script's pace (4 refreshes at 50 fps = 80 ms a frame),
    # cropped around the 2x mark.
    frames = []
    for i in range(64):
        f = Image.new("RGBA", (480, 360), GROUND)
        f.alpha_composite(img(f"eyes2x-{i}.png", 2), (80, 20))
        frames.append(f.convert("RGB"))
    frames[0].save(OUT / "boot-eyes.gif", save_all=True, append_images=frames[1:],
                   duration=80, loop=0, optimize=True)


if __name__ == "__main__":
    main()
