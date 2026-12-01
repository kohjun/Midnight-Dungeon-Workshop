"""감정 등급 판명 효과음 합성 (tools/generate_audio.py 가 SOUNDS 맨 끝 — 무기 흡수 2종 뒤에 붙인다).

    grade_reveal_rare      : 희귀 — 맑게 올라가는 두 음 차임 + 옅은 반짝임 (0.8초)
    grade_reveal_unique    : 유니크 — 마력이 감기는 세 음 아르페지오 + 은은한 화음 + 흩어지는 반짝임 (1.2초)
    grade_reveal_legendary : 전설 — 낮은 충격 + 차오르는 바람 + 황금 팡파르 화음 + 길게 남는 반짝임 꼬리 (1.9초)
일반 등급은 예전 판명음(flaw_found) 그대로다 (data/audio.lua 의 grade_reveal).

시드는 generate_audio.py 의 SOUNDS 순서(1000 + 순번)라 여기 소리는 반드시 맨 끝에 붙인다 — 기존 파일이 바이트 단위로 그대로다.
"""

import math

from audio_dsp import SR, TAU, seconds, decay, lowpass, highpass, sweep, bell, mix, shaped, white

BRIGHT = ((1.0, 1.0), (2.0, 0.35), (3.01, 0.14), (4.2, 0.06))
GLASS = ((1.0, 1.0), (2.76, 0.32), (5.4, 0.1))


def echo(samples, delay_s, feedback, taps):
    """짧은 방 울림 — 늦게 더해지는 복사본 (끝은 그만큼 길어진다)."""
    step = seconds(delay_s)
    out = list(samples) + [0.0] * (step * taps)
    gain = 1.0
    for k in range(1, taps + 1):
        gain *= feedback
        offset = step * k
        for i, value in enumerate(samples):
            out[i + offset] += value * gain
    return out


def sparkles(rng, length, count, start, end, low, high, gain):
    """흩어지는 작은 유리 종소리 (rng 로 시각 · 높이를 고른다)."""
    layers = []
    for _ in range(count):
        at = rng.uniform(start, end)
        freq = rng.uniform(low, high)
        layers.append((at, bell(freq, 0.22, 18.0, partials=GLASS), gain * rng.uniform(0.5, 1.0)))
    return mix(length, *layers)


def pad(freqs, duration, attack, release_rate, vibrato=4.5):
    """천천히 차오르는 화음 (사인 합 + 약한 떨림)."""
    out = []
    for i in range(seconds(duration)):
        t = i / SR
        wobble = 1 + 0.004 * math.sin(TAU * vibrato * t)
        value = sum(math.sin(TAU * f * wobble * t) for f in freqs) / len(freqs)
        env = min(1.0, t / attack) * decay(max(0.0, t - attack), release_rate)
        out.append(value * env)
    return out


def grade_reveal_rare(rng):
    """희귀 (0.8초): C6 → G6 차임 + 높은 반짝임."""
    low = bell(1046.5, 0.6, 6.5, partials=BRIGHT)
    high = bell(1567.98, 0.62, 6.0, partials=BRIGHT)
    air = shaped(highpass(white(rng, seconds(0.3)), 4200), lambda t: decay(t, 9) * 0.5)
    glints = sparkles(rng, 0.8, 4, 0.1, 0.4, 2900, 4100, 0.22)
    dry = mix(0.8, (0.0, low, 0.5), (0.08, high, 0.55), (0.0, air, 0.25), (0.0, glints, 1.0))
    return echo(dry, 0.09, 0.32, 3)[:seconds(0.95)]


def grade_reveal_unique(rng):
    """유니크 (1.2초): A5 · C#6 · E6 아르페지오 + A4 · E5 화음 + 감기는 마력 + 반짝임."""
    notes = [(0.0, 880.0), (0.09, 1108.73), (0.18, 1318.51)]
    arp = [(at, bell(freq, 0.75, 5.0, partials=BRIGHT), 0.42) for at, freq in notes]
    chord = pad((440.0, 659.25, 880.0), 1.1, 0.12, 2.6)
    swirl = shaped(sweep(520, 1560, 0.5, curve=1.8), lambda t: math.sin(math.pi * t) * 0.6)
    swirl = [value * (0.6 + 0.4 * math.sin(TAU * 11 * i / SR)) for i, value in enumerate(swirl)]
    glints = sparkles(rng, 1.2, 8, 0.15, 0.85, 2600, 4600, 0.2)
    dry = mix(1.2, *arp, (0.0, chord, 0.32), (0.0, swirl, 0.14), (0.0, glints, 1.0))
    return echo(dry, 0.11, 0.35, 3)[:seconds(1.35)]


def grade_reveal_legendary(rng):
    """전설 (1.9초): 낮은 충격 · 차오르는 바람 → 황금 화음 팡파르(C 장조) · 높은 C 종 · 길게 남는 반짝임."""
    boom = shaped(sweep(130, 44, 0.55, curve=0.6), lambda t: decay(t, 5.5))
    rise = shaped(highpass(lowpass(white(rng, seconds(0.42)), 6000), 700), lambda t: t ** 2.2 * min(1.0, (1 - t) * 18))
    fanfare = [(0.32 + 0.05 * k, bell(freq, 1.3, 2.8, partials=BRIGHT), 0.3)
               for k, freq in enumerate((523.25, 659.25, 783.99, 1046.5))]
    crown = bell(2093.0, 1.1, 3.2, partials=GLASS)
    chord = pad((261.63, 392.0, 523.25, 659.25), 1.5, 0.18, 1.7, vibrato=5.0)
    glints = sparkles(rng, 1.9, 16, 0.38, 1.6, 2400, 5200, 0.18)
    dry = mix(1.9, (0.0, boom, 0.85), (0.0, rise, 0.45), *fanfare, (0.36, crown, 0.22), (0.3, chord, 0.34), (0.0, glints, 1.0))
    return echo(dry, 0.13, 0.38, 4)[:seconds(2.15)]


SOUNDS = {
    "grade_reveal_rare": (grade_reveal_rare, "sfx", SR, 0.8, False),
    "grade_reveal_unique": (grade_reveal_unique, "sfx", SR, 0.85, False),
    "grade_reveal_legendary": (grade_reveal_legendary, "sfx", SR, 0.92, False),
}
