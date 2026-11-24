"""용광로 타격 손맛 효과음 합성 (tools/generate_audio.py 가 SOUNDS 맨 끝 — '스승의 흔적' 3종 뒤에 붙인다).

    forge_strike       : 망치가 모루를 내려찍는 묵직한 금속 타격 — 짧은 쿵 + 쨍한 모루 배음 + 튀는 불티 (0.7초)
    forge_breakthrough : +5 · +8 · +10 돌파 — 두 번 겹친 묵직한 타격 위로 장엄하게 솟는 금관 화음 + 긴 금속 울림 (2.0초)
    forge_crack        : 강화 실패 — 둔탁하게 갈라지는 균열음 + 짧은 쇳가루 + 낮게 꺼지는 울림 (0.6초)

시드는 generate_audio.py 의 SOUNDS 순서(1000 + 순번)라 여기 소리는 반드시 맨 끝에 붙인다 — 기존 파일이 바이트 단위로 그대로다.
"""

import math

from audio_dsp import SR, TAU, seconds, decay, lowpass, highpass, sweep, bell, mix, shaped, white

ANVIL = ((1.0, 1.0), (2.76, 0.55), (5.4, 0.3), (8.93, 0.14))


def forge_strike(rng):
    """묵직한 모루 타격 (0.7초)."""
    thump = shaped(sweep(120, 48, 0.32, curve=0.6), lambda t: decay(t, 7))
    ring = bell(330.0, 0.7, 5.5, partials=ANVIL)
    knock = shaped(lowpass(white(rng, seconds(0.05)), 2200), lambda t: (1 - t) ** 3)
    sparks = [value if rng.random() < 0.08 else 0.0 for value in highpass(white(rng, seconds(0.3)), 4200)]
    return mix(0.7, (0.0, thump, 0.9), (0.0, knock, 0.5), (0.0, ring, 0.45), (0.01, sparks, 0.22))


def forge_breakthrough(rng):
    """구간 돌파 (2.0초): 쿵 · 쿵 두 번의 타격 + 금관 장조 화음 상승 + 긴 울림."""
    first = shaped(sweep(110, 42, 0.4, curve=0.6), lambda t: decay(t, 6))
    second = shaped(sweep(96, 38, 0.5, curve=0.6), lambda t: decay(t, 5))
    anvil = bell(262.0, 1.8, 2.0, partials=ANVIL)

    def brass(freq, dur):
        out = []
        for k in range(seconds(dur)):
            t = k / SR
            env = min(1.0, t * 6) * min(1.0, (dur - t) * 2.5)
            out.append(env * (math.sin(TAU * freq * t) + 0.5 * math.sin(TAU * 2 * freq * t) + 0.25 * math.sin(TAU * 3 * freq * t)))
        return lowpass(out, 2600)
    shimmer = shaped(highpass(white(rng, seconds(1.2)), 6000), lambda t: (1 - t) ** 2)
    layers = [(0.0, first, 0.8), (0.16, second, 0.9), (0.16, anvil, 0.55), (0.25, shimmer, 0.14)]
    layers += [(start, brass(freq, 1.3), 0.18) for start, freq in ((0.3, 261.63), (0.42, 329.63), (0.54, 392.0), (0.66, 523.25))]
    return mix(2.0, *layers)


def forge_crack(rng):
    """강화 실패 균열 (0.6초)."""
    crack = shaped(highpass(white(rng, seconds(0.08)), 1400), lambda t: (1 - t) ** 2.5)
    thud = shaped(sweep(140, 70, 0.3, curve=0.7), lambda t: decay(t, 8))
    grit = [value if rng.random() < 0.05 else 0.0 for value in lowpass(white(rng, seconds(0.35)), 3200)]
    sag = shaped(sweep(220, 110, 0.45, curve=1.2), lambda t: decay(t, 4) * 0.6)
    return mix(0.6, (0.0, crack, 0.55), (0.0, thud, 0.7), (0.02, grit, 0.3), (0.05, sag, 0.25))


def parry_clang(rng):
    """저스트 가드 패링 (0.9초): 맑게 울리는 금속 종 + 묵직한 충돌 + 반짝임."""
    hit = shaped(sweep(180, 90, 0.18, curve=0.6), lambda t: decay(t, 9))
    ring = bell(880.0, 0.9, 3.2, partials=((1.0, 1.0), (2.41, 0.5), (3.9, 0.25), (5.6, 0.12)))
    low = bell(330.0, 0.6, 4.0, partials=ANVIL)
    sparkle = shaped(highpass(white(rng, seconds(0.35)), 6500), lambda t: (1 - t) ** 3)
    return mix(0.9, (0.0, hit, 0.7), (0.0, ring, 0.42), (0.0, low, 0.4), (0.005, sparkle, 0.16))


def resonance_burst(rng):
    """진열장 공명 필살기 (1.6초): 낮게 모이는 울림 → 황금 화음 폭발 + 영체가 쏟아지는 반짝임."""
    swell = shaped(sweep(110, 220, 0.45, curve=1.4), lambda t: t ** 1.5)
    boom = shaped(sweep(90, 40, 0.5, curve=0.6), lambda t: decay(t, 4))
    chord = [bell(f, 1.1, 2.4, partials=((1.0, 1.0), (2.0, 0.4), (3.0, 0.2))) for f in (392.0, 493.88, 587.33, 783.99)]
    rain = [value if rng.random() < 0.04 else 0.0 for value in highpass(white(rng, seconds(1.0)), 5200)]
    layers = [(0.0, swell, 0.5), (0.42, boom, 0.9), (0.45, rain, 0.25)]
    layers += [(0.45 + i * 0.03, tone, 0.2) for i, tone in enumerate(chord)]
    return mix(1.6, *layers)


SOUNDS = {
    "forge_strike": (forge_strike, "sfx", SR, 0.9, False),
    "forge_breakthrough": (forge_breakthrough, "sfx", SR, 0.95, False),
    "forge_crack": (forge_crack, "sfx", SR, 0.85, False),
    "parry_clang": (parry_clang, "sfx", SR, 0.92, False),           # 포탈 저스트 가드 · 반사 (맨 끝에 붙여 앞 소리 시드 유지)
    "resonance_burst": (resonance_burst, "sfx", SR, 0.95, False),   # 포탈 공명 필살기
}
