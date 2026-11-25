"""tools/generate_sfx_drafts.py
Sound-effect drafts for human picking (finishing rule 4): two processed variants of every one-shot sound in assets/sfx/.

    python tools/generate_sfx_drafts.py        # writes tools/sfx_drafts/<a|b>/<name>.wav (overwrites)

    a  heavier  : low-end weight (+ low shelf), soft saturation, short wooden-room tail (+0.25 s)
    b  crisper  : attack emphasis (transient shaper), bright top (+ high shelf), tighter tail

Pick per sound in `love . --tune` -> SFX tab: select a sound, audition [Current] [A] [B], then [Apply to this sound]
copies the draft to assets/sfx_custom/<name>.wav (systems/AudioBank loads it before the default file). Loops and
music (uv_hum, scrub, assets/bgm) are left alone. Deterministic: rerunning gives identical files. Needs numpy.
"""
import os
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "assets", "sfx")
OUT = os.path.join(ROOT, "tools", "sfx_drafts")
LOOPS = {"uv_hum", "scrub"}


def read(path):
    with wave.open(path, "rb") as w:
        rate, frames = w.getframerate(), w.readframes(w.getnframes())
    return rate, np.frombuffer(frames, dtype="<i2").astype(np.float64) / 32767.0


def write(path, rate, samples, peak):
    loudest = max(1e-9, float(np.max(np.abs(samples))))
    samples = samples * (peak / loudest)
    fade = min(len(samples) // 4, int(rate * 0.004))
    if fade > 0:                                   # click guard at both ends
        ramp = np.linspace(0.0, 1.0, fade)
        samples[:fade] *= ramp
        samples[-fade:] *= ramp[::-1]
    data = np.clip(samples * 32767.0, -32767, 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(data)


def onepole_lowpass(x, cutoff, rate):
    a = 1.0 - np.exp(-2.0 * np.pi * cutoff / rate)
    y, acc = np.empty_like(x), 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def envelope(x, attack, release, rate):
    """peak follower (seconds)"""
    a, r = np.exp(-1.0 / (attack * rate)), np.exp(-1.0 / (release * rate))
    y, acc = np.empty_like(x), 0.0
    for i, v in enumerate(np.abs(x)):
        coef = a if v > acc else r
        acc = coef * acc + (1.0 - coef) * v
        y[i] = acc
    return y


def room(x, rate, tail):
    """short early-reflection room: a few decaying delays"""
    out = np.concatenate([x, np.zeros(int(tail * rate))])
    for delay, gain in ((0.019, 0.32), (0.031, 0.24), (0.047, 0.17), (0.071, 0.11), (0.103, 0.07)):
        d = int(delay * rate)
        out[d:d + len(x)] += x * gain
    return onepole_lowpass(out, 3800, rate)


def heavier(x, rate):
    low = onepole_lowpass(x, 180, rate)
    y = x + low * 0.7
    y = np.tanh(y * 1.6) / np.tanh(1.6)
    return room(y, rate, 0.25)


def crisper(x, rate):
    high = x - onepole_lowpass(x, 2500, rate)
    y = x + high * 0.55
    fast, slow = envelope(y, 0.001, 0.03, rate), envelope(y, 0.02, 0.12, rate)
    gain = np.clip(1.0 + 1.4 * (fast - slow) / np.maximum(slow, 1e-4), 0.7, 2.2)
    y = y * gain
    n = len(y)
    tail = np.ones(n)
    start = int(n * 0.55)
    tail[start:] = np.linspace(1.0, 0.0, n - start) ** 1.6       # tighter ending
    return y * tail


DRAFTS = {"a": heavier, "b": crisper}


def main():
    names = sorted(f[:-4] for f in os.listdir(SOURCE) if f.endswith(".wav") and f[:-4] not in LOOPS)
    for draft, process in DRAFTS.items():
        folder = os.path.join(OUT, draft)
        os.makedirs(folder, exist_ok=True)
        for name in names:
            rate, samples = read(os.path.join(SOURCE, name + ".wav"))
            peak = min(0.95, float(np.max(np.abs(samples))) or 0.8)
            write(os.path.join(folder, name + ".wav"), rate, process(samples, rate), peak)
        print("[SFX DRAFTS] %s: %d sounds -> %s" % (draft, len(names), folder))
    return 0


if __name__ == "__main__":
    sys.exit(main())
