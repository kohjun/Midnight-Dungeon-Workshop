"""tools/process_eleven_music.py
ElevenLabs Music takes -> a seamless game music loop (assets/sfx_custom/<name>.ogg, loaded before assets/bgm/<name>.wav).

    python tools/process_eleven_music.py <name> <take.mp3> [<take.mp3> ...] [--pick <id>] [--dry-run]
                                         [--ref <loudness.wav|ogg>] [--out <file.ogg>] [--whole] [--min-loop <s>] [--limit]

name      : the loop's key in data/audio.lua (e.g. night_bgm) - its built-in assets/bgm/<name>.wav sets the loudness
take.mp3  : downloaded takes (the 2026-12-03 night_bgm takes are in _raw_packs/music/elevenlabs/, out of git and the
            build); the take id = the part of the file name after the last "_" (night_bgm_8AdcmH.mp3 -> 8AdcmH)
--pick    : install this take instead of the best-scoring one (id or its first letters)
--ref     : match this file's loudness instead of assets/bgm/<name>.wav (new loops that have no built-in file)
--out     : write here instead of assets/sfx_custom/<name>.ogg (new loops are the only file: assets/bgm/<name>.ogg)
--min-loop: shortest loop considered (default MIN_LOOP) - a theme that keeps building rarely matches itself 48 s later
--limit  : pull rare loud peaks (wood pops) down with a look-ahead limiter instead of lowering the whole loop
--whole   : the take already loops (ElevenLabs Sound Effects "Loop: On" ambience) - keep it whole, only level it;
            the best take is the one whose end runs most smoothly into its start

Per take: decode (ffmpeg, stereo 44.1 kHz) -> cut a faded-out tail (1 s RMS 8 dB under the median) -> find the loop
(start a, end b): frames every 20 ms carry 48 log-spaced band energies (timbre and harmony) + spectral flux (rhythm);
the score of (a, b) is their cosine similarity over 1.5 s before and 3 s after the two points, so the music just after
b sounds like the music just after a -> refine b to the sample with a waveform correlation -> loop = x[a:b] whose last
CROSSFADE seconds blend x[b-cf:b] into x[a-cf:a] (that is what plays just before a, so the wrap is continuous) ->
match the long-term RMS of the built-in loop (the volumes tuned in data/audio.lua keep their balance) with a -1 dBFS
peak ceiling -> Vorbis q5. Loops shorter than MIN_LOOP seconds are not considered. Needs numpy and ffmpeg on PATH.

PROMPT records what was generated (eleven_music_v2_5, 75 s, instrumental).
"""
import os
import subprocess
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 44100
HOP = 882                      # 20 ms analysis frames
BEFORE, AFTER = 1.5, 3.0       # seconds compared before / after the loop points
CROSSFADE = 0.4
MIN_LOOP = 48.0
PEAK_CEILING = 10 ** (-1.0 / 20)

PROMPT = {
    "night_bgm": "Dark fantasy orchestral battle loop, instrumental, steady 120 BPM in D minor: driving low taiko and "
                 "frame drums, relentless staccato cello and double bass ostinato, ominous low brass swells, a faint "
                 "wordless choir pad and occasional metallic anvil hits. Constant high tension from the first second "
                 "to the last with no intro, no build-down and no ending, mixed dark and warm with uncluttered highs "
                 "so it can loop seamlessly under combat sound effects.",
}


def decode(path, channels=2):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(channels), "-ar", str(RATE),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(np.float64)


def rms(x):
    return float(np.sqrt(np.mean(x ** 2))) + 1e-12


def usable_end(mono):
    seconds = [rms(mono[i * RATE:(i + 1) * RATE]) for i in range(len(mono) // RATE)]
    floor = np.median(seconds) * 10 ** (-8 / 20)
    end = len(seconds)
    while end > 0 and seconds[end - 1] < floor:
        end -= 1
    return end * RATE


def features(mono):
    win = np.hanning(2048)
    frames = (len(mono) - 2048) // HOP
    spec = np.abs(np.fft.rfft(np.stack([mono[i * HOP:i * HOP + 2048] * win for i in range(frames)]), axis=1))
    freqs = np.fft.rfftfreq(2048, 1 / RATE)
    edges = np.geomspace(40, 16000, 49)
    bands = np.stack([spec[:, (freqs >= lo) & (freqs < hi)].sum(axis=1) for lo, hi in zip(edges[:-1], edges[1:])], 1)
    pitched = (freqs >= 55) & (freqs < 4000)
    pitch_class = np.round(12 * np.log2(freqs[pitched] / 55.0)).astype(int) % 12
    chroma = np.stack([spec[:, pitched][:, pitch_class == k].sum(axis=1) for k in range(12)], 1)
    tone = np.concatenate([np.log(bands + 1e-6), np.log(chroma + 1e-6)], axis=1)
    tone = (tone - tone.mean(axis=0)) / (tone.std(axis=0) + 1e-9)     # 띠마다 곡 전체 평균과의 차이 — 기울기 대신 변화
    tone[:, 48:] *= 1.5                                                # 화성(크로마)을 조금 더 무겁게
    tone /= np.linalg.norm(tone, axis=1, keepdims=True) + 1e-9
    flux = np.maximum(0, np.diff(np.log(spec + 1e-6), axis=0)).sum(axis=1)
    flux = np.concatenate([[0], (flux - flux.mean()) / (flux.std() + 1e-9)])
    return tone, flux


def find_loop(mono, end, min_loop=MIN_LOOP):
    tone, flux = features(mono[:end])
    n = len(flux)
    before, after = int(BEFORE * RATE / HOP), int(AFTER * RATE / HOP)
    kernel = np.ones(before + after)
    best = (-9.0, 0, 0)
    first = max(before, int(CROSSFADE * RATE / HOP) + 1)
    for lag in range(int(min_loop * RATE / HOP), n - first - after):
        tone_sim = np.einsum("ij,ij->i", tone[:n - lag], tone[lag:])
        flux_sim = flux[:n - lag] * flux[lag:]
        score = (np.convolve(tone_sim, kernel, "valid") + 0.25 * np.convolve(flux_sim, kernel, "valid")) / len(kernel)
        starts = np.arange(len(score))                       # window [s, s + before + after) -> loop point a = s + before
        valid = (starts + before >= first) & (starts + before <= int(8 * RATE / HOP))
        if not valid.any():
            continue
        s = int(np.argmax(np.where(valid, score, -9)))
        value = score[s] + 0.002 * lag * HOP / RATE          # 비슷하면 더 긴 루프 (덜 반복된다)
        if value > best[0]:
            best = (value, (s + before) * HOP, (s + before + lag) * HOP)
    return best


def refine(mono, a, b):
    span, reach = int(0.08 * RATE), int(0.02 * RATE)
    ref = mono[a - span // 2:a + span // 2]
    best, shift = -2.0, 0
    for d in range(-reach, reach + 1, 4):
        seg = mono[b + d - span // 2:b + d + span // 2]
        c = float(np.dot(ref, seg) / (np.linalg.norm(ref) * np.linalg.norm(seg) + 1e-12))
        if c > best:
            best, shift = c, d
    return b + shift, best


def make_loop(x, a, b):
    cf = int(CROSSFADE * RATE)
    loop = x[a:b].copy()
    t = np.linspace(0, np.pi / 2, cf)[:, None]
    loop[-cf:] = x[b - cf:b] * np.cos(t) ** 2 + x[a - cf:a] * np.sin(t) ** 2
    return loop


def limit(y, attack=0.005, release=0.12):
    """Look-ahead peak limiter: each over-ceiling peak is pulled down to the ceiling, ramping in over `attack` and
    back out over `release` (for crackling ambience whose rare pops are 20 dB above the bed)."""
    peak = np.max(np.abs(y), axis=1)
    need = np.minimum(1.0, PEAK_CEILING / np.maximum(peak, 1e-12))
    ahead = int(attack * RATE)
    padded = np.concatenate([need, np.ones(ahead)])
    held = np.minimum.reduce([padded[i:i + len(need)] for i in range(ahead + 1)])   # 다가오는 피크를 미리 본다
    gain, g, k = np.empty_like(held), 1.0, 1.0 / (release * RATE)
    for i, h in enumerate(held):
        g = h if h < g else min(h, g + k)
        gain[i] = g
    return y * gain[:, None]


def level(loop, reference, limited=False):
    y = loop * (reference / rms(loop))
    if limited:
        y = limit(y)
    peak = float(np.max(np.abs(y)))
    return y * (PEAK_CEILING / peak) if peak > PEAK_CEILING else y


def write_ogg(path, stereo):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", path], input=stereo.astype(np.float32).tobytes(), check=True)


def seam(mono):
    """How smoothly a take that is meant to loop runs from its end into its start (1 = same waveform)."""
    span = int(0.05 * RATE)
    tail, head = mono[-span:], mono[:span]
    jump = abs(float(mono[-1] - mono[0])) / (rms(mono) * 4)
    level_match = min(rms(tail), rms(head)) / max(rms(tail), rms(head))
    return level_match - jump


def option(argv, name):
    return argv[argv.index(name) + 1] if name in argv else None


def main(argv):
    values = {option(argv, k) for k in ("--pick", "--ref", "--out", "--min-loop")} - {None}
    args = [a for a in argv if not a.startswith("--") and a not in values]
    if len(args) < 2:
        print(__doc__)
        return 1
    pick, whole = option(argv, "--pick"), "--whole" in argv
    name, takes = args[0], args[1:]
    ref = option(argv, "--ref") or os.path.join(ROOT, "assets", "bgm", name + ".wav")
    reference = rms(decode(ref, 1)[:, 0])
    results = []
    for path in takes:
        take = os.path.splitext(os.path.basename(path))[0].rsplit("_", 1)[-1]
        x = decode(path)
        mono = x.mean(axis=1)
        if whole:
            results.append((seam(mono), take, x, 0, len(x), 1.0, len(x)))
            print("%-8s whole %5.2fs  seam %.3f" % (take, len(x) / RATE, results[-1][0]))
            continue
        end = usable_end(mono)
        score, a, b = find_loop(mono, end, float(option(argv, "--min-loop") or MIN_LOOP))
        b, corr = refine(mono, a, b)
        results.append((score, take, x, a, b, corr, end))
        print("%-8s end %5.1fs  loop %5.2f..%5.2f = %5.2fs  score %.3f  seam corr %.2f"
              % (take, end / RATE, a / RATE, b / RATE, (b - a) / RATE, score, corr))
    results.sort(key=lambda r: -r[0])
    if pick is not None:
        chosen = [r for r in results if r[1].startswith(pick)]
        if len(chosen) != 1:
            raise SystemExit("--pick %s matches %d takes" % (pick, len(chosen)))
        results.remove(chosen[0])
        results.insert(0, chosen[0])
    score, take, x, a, b, corr, _ = results[0]
    loop = level(x if whole else make_loop(x, a, b), reference, "--limit" in argv)
    print("install %s: %.2fs, peak %.1f dBFS, rms %.1f dBFS (built-in %.1f)"
          % (take, len(loop) / RATE, 20 * np.log10(np.max(np.abs(loop))), 20 * np.log10(rms(loop)),
             20 * np.log10(reference)))
    if "--dry-run" not in argv:
        out = option(argv, "--out") or os.path.join(ROOT, "assets", "sfx_custom", name + ".ogg")
        write_ogg(out, loop)
        print("wrote", os.path.relpath(out, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
