#!/usr/bin/env python3
"""Build the screenRIG freedesktop sound theme.

Rebuilds every file in sounds/screenrig/stereo/, plus README.md and preview.png.
Needs numpy and matplotlib, and ffmpeg (libvorbis) on PATH. Deterministic: fixed
seeds, bit-exact Ogg muxing.

    python3 sounds/generate.py

Pitch centre comes from the brand panel sounds: panel-back falls 1130 -> 760 Hz,
panel-pop blooms at 1470 Hz over a 130 Hz body, panel-tick sits at 1.9 kHz. The
family uses F# major pentatonic around F#5 (740 Hz) and F#6 (1480 Hz).
"""
import json
import os
import re
import subprocess
import sys

import numpy as np

SR = 48000
HERE = os.path.dirname(os.path.abspath(__file__))
THEME = os.path.join(HERE, "screenrig")
OUT = os.path.join(THEME, "stereo")
BRAND = os.path.normpath(os.path.join(HERE, "..", "..", "marketing", "brand", "motion", "startup"))

# F# major pentatonic
N = {
    "F#4": 369.99, "G#4": 415.30, "A#4": 466.16, "C#5": 554.37, "D#5": 622.25,
    "F#5": 739.99, "G#5": 830.61, "A#5": 932.33, "C#6": 1108.73, "D#6": 1244.51,
    "F#6": 1479.98, "C#4": 277.18, "F#3": 185.00, "C#3": 138.59, "F#2": 92.50,
}


# ---------------------------------------------------------------- primitives
def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def env(dur, attack=0.004, decay=0.12):
    """Soft exponential envelope: short raised-cosine attack, exponential tail."""
    t = t_axis(dur)
    a = np.clip(t / attack, 0, 1)
    a = 0.5 - 0.5 * np.cos(np.pi * a)
    return a * np.exp(-np.maximum(t - attack, 0) / decay)


def tone(freq, dur, attack=0.004, decay=0.12, partials=((1, 1.0), (2, 0.18), (3, 0.05)),
         fm_ratio=2.0, fm_index=0.6, fm_decay=0.03, glide=0.0, detune_cents=0.0):
    """Warm sine/partials voice with a decaying FM 'tap' for tactility.
    glide: relative pitch drop/rise over the note (e.g. -0.03 = 3% droop)."""
    t = t_axis(dur)
    f = freq * 2 ** (detune_cents / 1200) * (1 + glide * (1 - np.exp(-t / 0.06)))
    phase = 2 * np.pi * np.cumsum(f) / SR
    mod = fm_index * np.exp(-t / fm_decay) * np.sin(fm_ratio * phase)
    y = sum(amp * np.sin(k * phase + mod / k) for k, amp in partials)
    return y * env(dur, attack, decay)


def noise_click(dur, lo, hi, decay, seed):
    """Band-passed noise burst (FFT mask), for the 'touch' of a sound."""
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    x = rng.standard_normal(n)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    X *= np.exp(-0.5 * (np.log(np.maximum(f, 1) / np.sqrt(lo * hi)) / (0.5 * np.log(hi / lo))) ** 2)
    y = np.fft.irfft(X, n)
    y /= np.abs(y).max() + 1e-12
    return y * env(dur, 0.0008, decay)


def place(buf, sig, at):
    i = int(at * SR)
    end = min(len(buf), i + len(sig))
    buf[i:end] += sig[: end - i]


def room(x, seed=7, rt=0.28, mix=0.16, width=0.35):
    """Small-room reverb: convolution with a decaying, darkened stereo noise IR.
    Returns stereo (n, 2) with slight width (decorrelated IRs + 0.3 ms Haas)."""
    rng = np.random.default_rng(seed)
    n_ir = int(rt * SR)
    t = np.arange(n_ir) / SR
    out = []
    for ch in range(2):
        ir = rng.standard_normal(n_ir) * np.exp(-t * 6.9 / rt)
        # darken: one-pole lowpass ~3.5 kHz
        a = np.exp(-2 * np.pi * 3500 / SR)
        ir = _onepole(ir, a)
        ir[: int(0.004 * SR)] = 0  # pre-delay
        ir /= np.sqrt((ir ** 2).sum())
        n = len(x) + n_ir
        wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
        dry = np.concatenate([x, np.zeros(n_ir)])
        out.append(dry + mix * wet)
    L, R = out
    d = int(0.0003 * SR)
    R = np.concatenate([np.zeros(d), R[:-d]])
    mid, side = (L + R) / 2, (L - R) / 2
    st = np.stack([mid + side * (1 + width), mid - side * (1 + width)], 1)
    return trim(st)


def _onepole(x, a):
    from itertools import accumulate
    # y[n] = (1-a) x[n] + a y[n-1]; vectorised via scipy if present, else python
    try:
        from scipy.signal import lfilter
        return lfilter([1 - a], [1, -a], x)
    except ImportError:
        return np.array(list(accumulate(x * (1 - a), lambda p, v: a * p + v)))


def trim(st, floor_db=-60):
    lvl = np.abs(st).max(1)
    thr = lvl.max() * 10 ** (floor_db / 20)
    last = np.nonzero(lvl > thr)[0][-1] + 1
    return st[:last]


def fade(st, ms_in=2.0, ms_out=3.0):
    st = st.copy()
    ni, no = int(ms_in * SR / 1000), int(ms_out * SR / 1000)
    st[:ni] *= np.linspace(0, 1, ni)[:, None]
    st[-no:] *= np.linspace(1, 0, no)[:, None]
    return st


def mono_buf(dur):
    return np.zeros(int(dur * SR))


# ---------------------------------------------------------------- events
def blink_pair(f1, f2, gap=0.105, decay=0.045, seed=1):
    """Two eyes blinking: two soft round taps."""
    b = mono_buf(0.3)
    for i, f in enumerate((f1, f2)):
        place(b, tone(f, 0.16, attack=0.003, decay=decay, fm_ratio=1.0, fm_index=0.9, fm_decay=0.012), i * gap)
        place(b, 0.10 * noise_click(0.02, 1500, 5000, 0.004, seed + i), i * gap)
    return b


def two_note(f1, f2, gap, dur, decay, fm_index=0.5, seed=3, click=0.06):
    b = mono_buf(gap + dur)
    place(b, tone(f1, dur, decay=decay, fm_index=fm_index), 0)
    place(b, tone(f2, dur, decay=decay, fm_index=fm_index), gap)
    place(b, click * noise_click(0.02, 1200, 4500, 0.005, seed), 0)
    place(b, click * noise_click(0.02, 1200, 4500, 0.005, seed + 1), gap)
    return b


def wake(up=True):
    """Login: a bloom from the panel-pop's low body, then two rising notes
    with a soft pad under them. Logout mirrors it downward."""
    total = 1.5
    b = mono_buf(total)
    seq = [N["C#5"], N["F#5"]] if up else [N["F#5"], N["C#5"]]
    body = N["F#3"] if up else N["C#4"]
    # low warm body (like panel-pop's 130 Hz bloom)
    place(b, 0.55 * tone(body, 0.9, attack=0.03, decay=0.32, partials=((1, 1), (2, 0.25)),
                         fm_index=0.2, glide=0.04 if up else -0.04), 0.0)
    place(b, 0.9 * tone(seq[0], 0.9, attack=0.006, decay=0.22, fm_index=0.7), 0.05)
    place(b, 1.0 * tone(seq[1], 1.3, attack=0.006, decay=0.36, fm_index=0.7), 0.33)
    # an octave sparkle on the second note, quiet
    place(b, 0.18 * tone(seq[1] * 2, 0.8, attack=0.01, decay=0.2, fm_index=0.0), 0.34)
    # soft pad: fifth + root, slow swell, under the motif
    pad = mono_buf(total)
    t = t_axis(total)
    swell = np.sin(np.pi * np.clip(t / total, 0, 1)) ** 2
    for f, a, dc in ((seq[1] / 2, 0.22, 3), (seq[1] * 0.75, 0.12, -4)):
        pad += a * np.sin(2 * np.pi * f * 2 ** (dc / 1200) * t) * swell
    b += pad
    place(b, 0.05 * noise_click(0.04, 800, 3000, 0.012, 11), 0.05)
    return room(b, seed=21, rt=0.5, mix=0.22, width=0.45)


def thump_detuned():
    """dialog-error: soft low thump, two voices 14 cents apart, slight droop."""
    b = mono_buf(0.45)
    for dc in (-7, 7):
        place(b, 0.6 * tone(N["F#3"], 0.45, attack=0.003, decay=0.11, detune_cents=dc,
                            partials=((1, 1), (2, 0.35), (3, 0.08)), fm_index=0.8,
                            fm_decay=0.02, glide=-0.05), 0)
    place(b, 0.35 * tone(N["C#3"] / 1.0, 0.4, attack=0.002, decay=0.09, partials=((1, 1),), fm_index=0.0), 0)
    place(b, 0.09 * noise_click(0.03, 300, 1500, 0.008, 31), 0)
    return b


def shutter():
    """Soft shutter: two filtered noise clicks (open/close) and a tiny tone."""
    b = mono_buf(0.32)
    place(b, 0.75 * noise_click(0.05, 1500, 7000, 0.010, 41), 0.0)
    place(b, 0.55 * noise_click(0.05, 900, 4500, 0.012, 42), 0.055)
    place(b, 0.35 * tone(N["A#5"], 0.2, attack=0.004, decay=0.05, fm_index=0.4), 0.06)
    return b


def whoosh():
    """trash-empty: band-passed noise sweeping down, soft swell, no hiss on top."""
    dur = 0.55
    rng = np.random.default_rng(51)
    n = int(dur * SR)
    x = rng.standard_normal(n)
    # time-varying lowpass by crossfading three static bands
    t = t_axis(dur)
    bands = [noise_band(x, lo, hi) for lo, hi in ((2000, 5000), (900, 2500), (300, 1100))]
    pos = t / dur * 2
    w0 = np.clip(1 - pos, 0, 1)
    w2 = np.clip(pos - 1, 0, 1)
    w1 = 1 - w0 - w2
    y = bands[0] * w0 + bands[1] * w1 + bands[2] * w2
    shape = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    y = y * shape
    y /= np.abs(y).max()
    b = mono_buf(dur + 0.1)
    place(b, y, 0)
    place(b, 0.25 * tone(N["C#5"], 0.2, attack=0.004, decay=0.05, fm_index=0.3), dur - 0.12)
    return b


def noise_band(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= ((f > lo) & (f < hi)).astype(float) * 1.0
    return np.fft.irfft(X, len(x))


def triad_up():
    b = mono_buf(0.62)
    for i, f in enumerate((N["F#5"], N["A#5"], N["C#6"])):
        place(b, (0.8 + 0.1 * i) * tone(f, 0.4 if i == 2 else 0.2, decay=0.16 if i == 2 else 0.07,
                                         fm_index=0.6), i * 0.085)
        place(b, 0.05 * noise_click(0.02, 1500, 5000, 0.004, 61 + i), i * 0.085)
    return b


def single_tick(freq, decay=0.05, seed=71, click=0.12):
    b = mono_buf(0.2)
    place(b, tone(freq, 0.2, attack=0.002, decay=decay, fm_ratio=1.0, fm_index=1.0, fm_decay=0.01), 0)
    place(b, click * noise_click(0.02, 1500, 5000, 0.003, seed), 0)
    return b


def volume_tick():
    """< 80 ms, built from panel-tick's character: 1.9 kHz, ~1 ms attack."""
    b = mono_buf(0.07)
    place(b, tone(1900, 0.07, attack=0.0015, decay=0.012, partials=((1, 1), (2, 0.1)),
                  fm_ratio=1.0, fm_index=0.5, fm_decay=0.006), 0)
    place(b, 0.15 * noise_click(0.015, 2000, 6000, 0.002, 81), 0)
    return b


def plug(up=True):
    """power-plug: a low 'seat' tap then a rising note; unplug mirrors."""
    b = mono_buf(0.5)
    lo, hi = N["F#4"], N["C#5"]
    a, c = (lo, hi) if up else (hi, lo)
    place(b, 0.7 * tone(N["F#3"], 0.18, attack=0.002, decay=0.04, fm_index=0.6), 0 if up else 0.13)
    place(b, 0.9 * tone(a, 0.25, decay=0.06, fm_index=0.5), 0.03 if up else 0.0)
    place(b, 1.0 * tone(c, 0.35, decay=0.11, fm_index=0.5), 0.15 if up else 0.12)
    return b


# Each event: (builder, room kwargs or None for already-stereo, target)
# target: ("peak", dBFS) or ("lufs", LUFS, peak_cap)
EVENTS = {
    "desktop-login": (lambda: wake(True), None, ("lufs", -26.0, -9.0)),
    "desktop-logout": (lambda: wake(False), None, ("lufs", -26.0, -9.0)),
    "screen-lock": (lambda: two_note(N["C#6"], N["F#5"], 0.11, 0.22, 0.055, seed=101), {"rt": 0.15}, ("peak", -10.0)),
    "screen-unlock": (lambda: two_note(N["F#5"], N["C#6"], 0.11, 0.22, 0.055, seed=103), {"rt": 0.15}, ("peak", -10.0)),
    "message-new-instant": (lambda: blink_pair(N["C#6"], N["F#6"]), {"rt": 0.12, "mix": 0.12}, ("peak", -10.0)),
    "bell": (lambda: single_tick(N["C#6"]), {"rt": 0.2}, ("peak", -11.0)),
    "window-attention": (lambda: single_tick(N["F#6"], decay=0.07, seed=73), {"rt": 0.2}, ("peak", -11.0)),
    "dialog-warning": (lambda: two_note(N["F#4"], N["F#4"], 0.13, 0.25, 0.07, fm_index=0.7, seed=111),
                       {}, ("peak", -10.0)),
    "dialog-error": (thump_detuned, {"rt": 0.3}, ("peak", -9.5)),
    "complete": (triad_up, {}, ("peak", -10.0)),
    "screen-capture": (shutter, {"rt": 0.18, "mix": 0.1}, ("peak", -10.0)),
    "audio-volume-change": (volume_tick, {"rt": 0.03, "mix": 0.05}, ("peak", -11.0)),
    "device-added": (lambda: two_note(N["A#5"], N["D#6"], 0.09, 0.22, 0.06, seed=121), {}, ("peak", -10.0)),
    "device-removed": (lambda: two_note(N["D#6"], N["A#5"], 0.09, 0.22, 0.06, seed=123), {}, ("peak", -10.0)),
    "power-plug": (lambda: plug(True), {}, ("peak", -10.0)),
    "power-unplug": (lambda: plug(False), {}, ("peak", -10.0)),
    "trash-empty": (whoosh, {"rt": 0.3}, ("peak", -11.0)),
}

LINKS = {
    "message": "message-new-instant",
    "dialog-information": "message-new-instant",
    "bell-window-system": "bell",
    "camera-shutter": "screen-capture",
    "service-login": "desktop-login",
    "service-logout": "desktop-logout",
}

PANEL = ["pop", "tick", "thump", "back"]


# ---------------------------------------------------------------- io / measure
def encode(st, path):
    raw = np.ascontiguousarray(st, dtype="<f4").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-map_metadata", "-1", path], input=raw, check=True)


def encode_file(src, path):
    # -1.5 dB keeps the brand's -9 dBFS peak after Vorbis overshoot
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-af", "volume=-1.5dB", "-ar", str(SR), "-ac", "2",
                    "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-map_metadata", "-1", path], check=True)


def measure(path):
    p = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128=peak=sample,astats=metadata=0",
                        "-f", "null", "-"], capture_output=True, text=True)
    err = p.stderr
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of",
                                "csv=p=0", path], capture_output=True, text=True).stdout)
    summ = err[err.rfind("Summary:"):]
    m = re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", summ)
    lufs = float(m.group(1)) if m and m.group(1) != "-inf" else None
    if dur < 0.4 or (lufs is not None and lufs < -69):
        lufs = None  # ebur128 integrated needs one 400 ms gating block
    pk = re.search(r"Peak:\s+(-?[\d.]+) dBFS", summ)
    return dur, float(pk.group(1)), lufs


def lufs_of(st):
    tmp = os.path.join(OUT, ".tmp.wav")
    import wave
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(st, -1, 1) * 32767).astype("<i2").tobytes())
    _, _, l = measure(tmp)
    os.remove(tmp)
    return l


def normalise(st, target):
    pk = np.abs(st).max()
    if target[0] == "peak":
        st = st * 10 ** (target[1] / 20) / pk
        l = lufs_of(st)  # where measurable, keep UI sounds at or below -25 LUFS
        if l is not None and l > -25.0:
            st = st * 10 ** ((-25.0 - l) / 20)
        return st
    _, lufs, cap = target
    st = st * 10 ** (-12 / 20) / pk
    l = lufs_of(st)
    g = 10 ** ((lufs - l) / 20)
    g = min(g, 10 ** (cap / 20) / np.abs(st).max())
    return st * g


def render_preview(rows, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    bg, fg, lab = "#2A3547", "#F8B334", "#D3D8E0"
    h = 0.42 * len(rows) + 0.4
    fig = plt.figure(figsize=(9, h), facecolor=bg, dpi=150)
    maxdur = 1.8
    for i, (name, st) in enumerate(rows):
        ax = fig.add_axes([0.27, 1 - (i + 1) * (0.42 / h) - 0.1 / h, 0.7, 0.36 / h], facecolor=bg)
        m = st.mean(1)
        t = np.arange(len(m)) / SR
        ax.fill_between(t, -np.abs(m), np.abs(m), color=fg, linewidth=0)
        ax.set_xlim(0, maxdur); ax.set_ylim(-0.4, 0.4)
        ax.axis("off")
        fig.text(0.02, 1 - (i + 0.5) * (0.42 / h) - 0.1 / h, name, color=lab, family="monospace",
                 fontsize=8.5, va="center")
    fig.savefig(path, facecolor=bg)
    plt.close(fig)


def read_ogg(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 2)


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith(".oga") or f.startswith(".tmp"):
            os.remove(os.path.join(OUT, f))
    with open(os.path.join(THEME, "index.theme"), "w") as fh:
        fh.write("[Sound Theme]\nName=screenRIG\n"
                 "Comment=Soft, warm, tactile sounds from the screenRIG screen-robot\n"
                 "Directories=stereo\nInherits=freedesktop\n\n[stereo]\nOutputProfile=stereo\n")

    for name, (build, rk, target) in EVENTS.items():
        sig = build()
        st = sig if sig.ndim == 2 else room(sig, seed=5, **(rk or {}))
        st = fade(normalise(st, target))
        encode(st, os.path.join(OUT, name + ".oga"))
    for p in PANEL:
        encode_file(os.path.join(BRAND, "panel", f"panel-{p}.wav"), os.path.join(OUT, f"screenrig-panel-{p}.oga"))
    for link, target in LINKS.items():
        os.symlink(target + ".oga", os.path.join(OUT, link + ".oga"))

    order = list(EVENTS) + list(LINKS) + [f"screenrig-panel-{p}" for p in PANEL]
    table, rows = [], []
    for name in order:
        path = os.path.join(OUT, name + ".oga")
        dur, pk, lufs = measure(path)
        tgt = LINKS.get(name)
        table.append((name + ".oga", f"→ {tgt}.oga" if tgt else "", dur, pk, lufs))
        if not tgt:
            rows.append((name, read_ogg(path)))
    render_preview(rows, os.path.join(HERE, "preview.png"))
    write_readme(table)
    json.dump([dict(file=a, link=b, duration=c, peak=d, lufs=e) for a, b, c, d, e in table],
              sys.stdout, indent=1)
    print()


README_HEAD = """# screenRIG sound theme

A freedesktop sound theme for the screenRIG Omarchy theme. `screenrig/` is the theme
directory (`index.theme` plus `stereo/*.oga`, Ogg Vorbis q5, 48 kHz stereo).
`python3 generate.py` rebuilds every sound, this table and `preview.png`; it needs
numpy, matplotlib and ffmpeg with libvorbis, and its output is deterministic.

The sounds are one family with the operator panel and the Player startup film. The
panel sounds set the palette: a 1.9 kHz tick, a 130 Hz bloom under a 1.47 kHz note,
a 60–100 Hz thump and a soft fall from 1.1 kHz to 760 Hz, all with millisecond attacks
and short tails. Every event here is built from the same parts: rounded sine voices in
F# major pentatonic around 740 and 1480 Hz, a decaying FM touch that gives each note a
felt tap instead of a beep, a breath of band-passed noise at the onset, and a small
dark room with slight stereo width. Two-note motifs read as the robot's two eyes:
notifications blink twice, unlock and login look up, lock and logout look down, errors
land as a low detuned thump instead of an alarm. The four panel sounds are included as
`screenrig-panel-*.oga` for panel open, focus, select and close.

Notification and UI sounds peak at −9 to −11 dBFS and, where long enough to measure, sit at or below −25 LUFS. Login and logout are normalised to
−26 LUFS integrated. LUFS is listed only where a sound lasts long enough for an
EBU R128 gating block (400 ms).

| event | file | duration (s) | peak (dBFS) | integrated (LUFS) |
|---|---|---:|---:|---:|
"""


def write_readme(table):
    lines = [README_HEAD]
    for f, link, dur, pk, lufs in table:
        ev = f[:-4]
        lines.append(f"| {ev} | `{f}` {link} | {dur:.2f} | {pk:.1f} | {'' if lufs is None else f'{lufs:.1f}'} |\n")
    with open(os.path.join(HERE, "README.md"), "w") as fh:
        fh.write("".join(lines))


if __name__ == "__main__":
    main()
