"""밤 숫자 피드백 효과음 합성 (tools/generate_audio.py 가 SOUNDS 맨 끝 — 용광로 타격 손맛 5종 뒤에 붙인다).

    chain_burst : 연쇄 처치 폭발(ui/ChainCounter 가 burst 마리에 처음 닿는 순간) — 짧게 튀어 오르는 금속 아르페지오 +
                  묵직한 바닥 충격 + 쏟아지는 동전 반짝임 (0.9초)

시드는 generate_audio.py 의 SOUNDS 순서(1000 + 순번)라 여기 소리는 반드시 맨 끝에 붙인다 — 기존 파일이 바이트 단위로 그대로다.
"""

from audio_dsp import SR, seconds, decay, highpass, sweep, bell, mix, shaped, white


def chain_burst(rng):
    """연쇄 폭발 (0.9초): 쿵 + 세 음 금속 아르페지오(위로) + 동전 반짝임."""
    boom = shaped(sweep(140, 55, 0.3, curve=0.6), lambda t: decay(t, 8))
    notes = [bell(f, 0.55, 6.0, partials=((1.0, 1.0), (2.0, 0.35), (3.01, 0.15))) for f in (659.25, 880.0, 1318.5)]
    glitter = [value if rng.random() < 0.06 else 0.0 for value in highpass(white(rng, seconds(0.6)), 5200)]
    layers = [(0.0, boom, 0.85), (0.04, glitter, 0.2)]
    layers += [(0.02 + i * 0.055, tone, 0.32) for i, tone in enumerate(notes)]
    return mix(0.9, *layers)


SOUNDS = {
    "chain_burst": (chain_burst, "sfx", SR, 0.88, False),
}
