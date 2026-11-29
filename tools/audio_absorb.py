"""무기 흡수 진화 효과음 합성 (tools/generate_audio.py 가 SOUNDS 맨 끝 — 연쇄 처치 폭발 뒤에 붙인다).

    absorb_pull : 재료가 기준 무기로 빨려 들기 시작 — 낮게 깔렸다 점점 조여 오르는 바람 + 안으로 감기는 금속 울림 (0.75초)
    absorb_land : 재료 하나가 닿아 스며듦 — 짧고 묵직한 '훅' + 맑게 차오르는 두 음 (0.5초)

시드는 generate_audio.py 의 SOUNDS 순서(1000 + 순번)라 여기 소리는 반드시 맨 끝에 붙인다 — 기존 파일이 바이트 단위로 그대로다.
"""

import math

from audio_dsp import SR, TAU, seconds, decay, lowpass, highpass, sweep, bell, mix, shaped, white


def absorb_pull(rng):
    """빨려 듦 (0.75초): 거꾸로 부푸는 바람(끝으로 갈수록 밝고 크게) + 올라가는 나선 울림, 끝에서 뚝 끊긴다."""
    count = seconds(0.75)
    noise = white(rng, count)
    dark, bright = lowpass(noise, 520), highpass(lowpass(noise, 5200), 900)
    wind = [d * (1 - i / count) * 1.6 + b * (i / count) ** 2 for i, (d, b) in enumerate(zip(dark, bright))]
    wind = shaped(wind, lambda t: (0.12 + 0.88 * t ** 2.2) * min(1.0, (1 - t) * 14))
    spiral = [value * (0.6 + 0.4 * math.sin(TAU * (5 + 16 * (i / count) ** 2) * i / SR))
              for i, value in enumerate(sweep(130, 620, 0.75, curve=2.2))]
    spiral = shaped(spiral, lambda t: t ** 1.6 * min(1.0, (1 - t) * 14))
    ring = shaped(sweep(392, 1176, 0.75, curve=2.6), lambda t: t ** 3 * min(1.0, (1 - t) * 14))
    return mix(0.75, (0.0, wind, 0.85), (0.0, spiral, 0.5), (0.0, ring, 0.16))


def absorb_land(rng):
    """스며듦 (0.5초): 낮게 떨어지는 '훅' + 짧은 숨소리 + 위로 차오르는 두 음."""
    thump = shaped(sweep(210, 62, 0.26, curve=0.5), lambda t: decay(t, 7))
    breath = shaped(lowpass(white(rng, seconds(0.16)), 2400), lambda t: decay(t, 6))
    low = bell(587.33, 0.45, 8.0, partials=((1.0, 1.0), (2.0, 0.3), (3.01, 0.12)))
    high = bell(880.0, 0.42, 7.0, partials=((1.0, 1.0), (2.0, 0.3), (3.01, 0.12)))
    return mix(0.5, (0.0, thump, 0.9), (0.0, breath, 0.3), (0.015, low, 0.26), (0.07, high, 0.3))


SOUNDS = {
    "absorb_pull": (absorb_pull, "sfx", SR, 0.82, False),
    "absorb_land": (absorb_land, "sfx", SR, 0.85, False),
}
