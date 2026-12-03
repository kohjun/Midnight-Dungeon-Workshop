"""먹선 9-슬라이스 UI 스킨 생성 (assets/ui/ — 슬롯 규격 data/ui_skin.lua).

    python tools/generate_ui_skin.py [--out assets/ui] [--preview <png>]

낡은 철제 · 어두운 양피지 장부 · 붉은 밀랍 · 황동 톤, 굵은 먹선(#120E0B) 외곽. 크기와 9-슬라이스 여백은 예전 스킨과 같아
data/ui_skin.lua 의 여백을 그대로 쓴다. 늘어나는 변과 가운데는 평평하게 두고(늘려도 줄무늬가 생기지 않게) 장식 — 리벳 ·
흠집 · 해칭 · 밀랍 덩어리 — 은 네 모서리(여백 안)에만 둔다. 시드 고정이라 매번 같은 파일을 덮어쓴다 (Pillow).
btn_* · bar_fill · divider 는 게임이 색을 곱하므로 밝은 무채색, btn_primary 는 곱하지 않는 붉은 밀랍 주 실행 버튼.
"""

import argparse
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 4                                   # 슈퍼샘플 배율
INK = (0x12, 0x0E, 0x0B)
IRON = (0x3A, 0x35, 0x3B)
IRON_DARK = (0x24, 0x21, 0x26)
IRON_DEEP = (0x19, 0x17, 0x1B)
LEDGER = (0x23, 0x1C, 0x16)
BRASS = (0x9C, 0x7A, 0x3C)
BRASS_BRIGHT = (0xD9, 0xA4, 0x41)
WAX = (0x8E, 0x24, 0x1E)
WAX_DARK = (0x5A, 0x15, 0x12)
WAX_LIGHT = (0xB8, 0x3A, 0x30)
VOID = (0x12, 0x10, 0x14)


def canvas(w, h):
    image = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    return image, ImageDraw.Draw(image)


def finish(image, w, h):
    return image.resize((w, h), Image.LANCZOS)


def rr(draw, box, radius, fill=None, outline=None, width=1):
    x0, y0, x1, y1 = [v * S for v in box]
    draw.rounded_rectangle((x0, y0, x1 - 1, y1 - 1), radius * S, fill=fill, outline=outline, width=max(1, int(width * S)))


def shade(color, k):
    return tuple(max(0, min(255, int(c * k))) for c in color)


def hatch(draw, rng, cx, cy, reach, count, color, width=0.7):
    """모서리 근처의 짧은 먹선 해칭 (cx, cy 에서 reach 안)."""
    for _ in range(count):
        x, y = cx + rng.uniform(-reach, reach), cy + rng.uniform(-reach, reach)
        length, lean = rng.uniform(2.5, 6.0), rng.uniform(0.6, 1.0)
        draw.line((x * S, y * S, (x + length * lean) * S, (y - length) * S), fill=color, width=max(1, int(width * S)))


def rivet(draw, x, y, r, body=BRASS, light=BRASS_BRIGHT):
    draw.ellipse(((x - r - 1.2) * S, (y - r - 1.2) * S, (x + r + 1.2) * S, (y + r + 1.2) * S), fill=INK)
    draw.ellipse(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), fill=body)
    draw.ellipse(((x - r * 0.55) * S, (y - r * 0.65) * S, (x + r * 0.1) * S, (y - r * 0.05) * S), fill=light)
    draw.arc(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), 20, 150, fill=shade(body, 0.55), width=max(1, int(0.8 * S)))


def corners(w, h, inset):
    return [(inset, inset), (w - inset, inset), (inset, h - inset), (w - inset, h - inset)]


def panel_frame(rng):
    """철제 패널 160: 먹선 외곽 → 철제 띠 → 먹선 → 황동 가는 선 → 어두운 철 바탕, 모서리 황동 리벳."""
    w = h = 160
    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 10, fill=INK)
    rr(d, (5, 5, w - 5, h - 5), 7, fill=IRON)
    rr(d, (5, 5, w - 5, 12), 6, fill=shade(IRON, 1.22))                  # 위쪽 밝은 모서리
    rr(d, (5, h - 13, w - 5, h - 5), 6, fill=shade(IRON, 0.72))          # 아래 그늘
    rr(d, (19, 19, w - 19, h - 19), 5, fill=INK)
    rr(d, (23, 23, w - 23, h - 23), 3, fill=shade(BRASS, 0.75))
    rr(d, (25, 25, w - 25, h - 25), 2, fill=IRON_DEEP)
    for cx, cy in corners(w, h, 12):
        hatch(d, rng, cx, cy, 9, 7, shade(IRON, 0.5))
        rivet(d, cx, cy, 4.2)
    for cx, cy in corners(w, h, 32):                                      # 안쪽 모서리의 그늘 해칭 (여백 45 안)
        hatch(d, rng, cx, cy, 6, 5, shade(IRON_DEEP, 1.5), 0.6)
    return finish(image, w, h)


def tooltip_frame(rng):
    """어두운 양피지 장부 96: 먹선 외곽 → 황동 가는 테 → 짙은 갈색 바탕, 모서리에 닳은 자국."""
    w = h = 96
    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 7, fill=INK)
    rr(d, (5, 5, w - 5, h - 5), 4, fill=shade(BRASS, 0.82))
    rr(d, (7, 7, w - 7, h - 7), 3, fill=LEDGER)
    for cx, cy in corners(w, h, 14):
        hatch(d, rng, cx, cy, 6, 6, shade(LEDGER, 1.55), 0.6)
        hatch(d, rng, cx, cy, 5, 3, shade(LEDGER, 0.6), 0.6)
    for cx, cy in corners(w, h, 6):                                       # 모서리 황동 꺾쇠 점
        d.rectangle(((cx - 2.2) * S, (cy - 2.2) * S, (cx + 2.2) * S, (cy + 2.2) * S), fill=INK)
        d.rectangle(((cx - 1.2) * S, (cy - 1.2) * S, (cx + 1.2) * S, (cy + 1.2) * S), fill=BRASS_BRIGHT)
    return finish(image, w, h)


def slot_frame(rng):
    """오목한 철제 칸 96: 먹선 외곽 → 철 테 → 먹선 → 깊은 바닥(위 · 왼쪽 그늘), 모서리 황동 못."""
    w = h = 96
    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 8, fill=INK)
    rr(d, (4, 4, w - 4, h - 4), 6, fill=shade(IRON, 1.05))
    rr(d, (4, h - 10, w - 4, h - 4), 5, fill=shade(IRON, 1.3))            # 오목: 아래 테가 빛을 받는다
    rr(d, (10, 10, w - 10, h - 10), 4, fill=INK)
    rr(d, (13, 13, w - 13, h - 13), 3, fill=IRON_DEEP)
    rr(d, (13, 13, w - 13, 17), 2, fill=shade(IRON_DEEP, 0.6))            # 안쪽 위 그늘
    for cx, cy in corners(w, h, 7):
        rivet(d, cx, cy, 1.9, shade(BRASS, 0.9), BRASS_BRIGHT)
    for cx, cy in corners(w, h, 17):
        hatch(d, rng, cx, cy, 3.5, 4, shade(IRON_DEEP, 1.7), 0.5)
    return finish(image, w, h)


def button(rng, state):
    """밝은 무채색 금속 버튼 192x56 (게임이 스타일 색을 곱한다): 먹선 외곽 → 테 → 몸체, 양 끝 못."""
    w, h = 192, 56
    body = {"normal": 0.80, "hover": 0.93, "pressed": 0.66, "disabled": 0.56}[state]
    rim = {"normal": 0.62, "hover": 0.74, "pressed": 0.50, "disabled": 0.47}[state]

    def grey(k):
        return (int(255 * k), int(250 * k), int(240 * k))

    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 9, fill=INK)
    rr(d, (4, 4, w - 4, h - 4), 6, fill=grey(rim))
    rr(d, (8, 8, w - 8, h - 8), 4, fill=INK)
    rr(d, (10, 10, w - 10, h - 10), 3, fill=grey(body))
    if state == "pressed":
        rr(d, (10, 10, w - 10, 16), 3, fill=grey(body * 0.72))            # 눌림: 위쪽 그늘
    elif state != "disabled":
        rr(d, (10, 10, w - 10, 15), 3, fill=grey(min(1.0, body * 1.16)))  # 위 하이라이트
        rr(d, (10, h - 15, w - 10, h - 10), 3, fill=grey(body * 0.82))
    for x in (20, w - 20):
        if state == "disabled":
            d.ellipse(((x - 3) * S, (h / 2 - 3) * S, (x + 3) * S, (h / 2 + 3) * S), fill=grey(rim * 0.8))
        else:
            rivet(d, x, h / 2, 3.2, grey(rim * 0.95), grey(min(1.0, body * 1.2)))
        hatch(d, rng, x, h / 2, 7, 4, grey(body * 0.7), 0.6)
    return finish(image, w, h)


def blob(draw, rng, cx, cy, radius, fill):
    """밀랍 덩어리: 가장자리가 울퉁불퉁한 원 (여러 작은 원의 합)."""
    for k in range(14):
        angle = k / 14 * 6.2832
        r = radius * rng.uniform(0.34, 0.5)
        x, y = cx + radius * 0.62 * __import__("math").cos(angle), cy + radius * 0.62 * __import__("math").sin(angle)
        draw.ellipse(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), fill=fill)
    draw.ellipse(((cx - radius * 0.8) * S, (cy - radius * 0.8) * S, (cx + radius * 0.8) * S, (cy + radius * 0.8) * S), fill=fill)


def button_primary(rng):
    """붉은 밀랍 주 실행 버튼 192x56 (색을 곱하지 않는다): 먹선 → 황동 띠 → 밀랍 몸체, 양 끝에 눌린 인장."""
    w, h = 192, 56
    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 9, fill=INK)
    rr(d, (4, 4, w - 4, h - 4), 6, fill=BRASS)
    rr(d, (4, 4, w - 4, 8), 4, fill=BRASS_BRIGHT)
    rr(d, (7, 7, w - 7, h - 7), 5, fill=INK)
    rr(d, (9, 9, w - 9, h - 9), 4, fill=WAX)
    rr(d, (9, 9, w - 9, 14), 4, fill=WAX_LIGHT)
    rr(d, (9, h - 15, w - 9, h - 9), 4, fill=WAX_DARK)
    for x in (21, w - 21):
        blob(d, rng, x, h / 2, 10.5, INK)
        blob(d, rng, x, h / 2, 9.0, WAX_DARK)
        d.ellipse(((x - 5.5) * S, (h / 2 - 5.5) * S, (x + 5.5) * S, (h / 2 + 5.5) * S), fill=WAX)
        d.ellipse(((x - 5.5) * S, (h / 2 - 5.5) * S, (x + 5.5) * S, (h / 2 + 5.5) * S), outline=WAX_LIGHT, width=max(1, int(0.8 * S)))
        d.line(((x - 2.6) * S, (h / 2) * S, (x + 2.6) * S, (h / 2) * S), fill=WAX_DARK, width=max(1, int(1.1 * S)))
        d.line((x * S, (h / 2 - 2.6) * S, x * S, (h / 2 + 2.6) * S), fill=WAX_DARK, width=max(1, int(1.1 * S)))
    return finish(image, w, h)


def bar_frame(rng):
    """게이지 틀 192x24: 먹선 외곽 → 황동 가는 베젤 → 어두운 홈."""
    w, h = 192, 24
    image, d = canvas(w, h)
    rr(d, (0, 0, w, h), 7, fill=INK)
    rr(d, (2.5, 2.5, w - 2.5, h - 2.5), 5, fill=shade(BRASS, 0.9))
    rr(d, (2.5, 2.5, w - 2.5, 5), 4, fill=BRASS_BRIGHT)
    rr(d, (5, 5, w - 5, h - 5), 3.5, fill=INK)
    rr(d, (6.5, 6.5, w - 6.5, h - 6.5), 2.5, fill=VOID)
    return finish(image, w, h)


def bar_fill(rng):
    """게이지 채움 192x24 (색을 곱한다): 틀의 홈에 맞는 밝은 막대, 위쪽 하이라이트."""
    w, h = 192, 24
    image, d = canvas(w, h)
    rr(d, (6.5, 6.5, w - 6.5, h - 6.5), 2.5, fill=(214, 210, 200))
    rr(d, (6.5, 6.5, w - 6.5, 10.5), 2.5, fill=(255, 252, 244))
    rr(d, (6.5, h - 9.5, w - 6.5, h - 6.5), 2, fill=(168, 164, 156))
    return finish(image, w, h)


def divider(rng):
    """구분선 128x14 (색을 곱한다): 가는 선 + 양 끝 마름모, 끝으로 갈수록 가늘다."""
    w, h = 128, 14
    image, d = canvas(w, h)
    mid = h / 2
    d.polygon([(4 * S, mid * S), (40 * S, (mid - 1.1) * S), ((w - 40) * S, (mid - 1.1) * S), ((w - 4) * S, mid * S),
               ((w - 40) * S, (mid + 1.1) * S), (40 * S, (mid + 1.1) * S)], fill=(236, 230, 214))
    for x in (22, w - 22):
        d.polygon([((x - 5.5) * S, mid * S), (x * S, (mid - 4.5) * S), ((x + 5.5) * S, mid * S), (x * S, (mid + 4.5) * S)], fill=INK)
        d.polygon([((x - 3.6) * S, mid * S), (x * S, (mid - 2.9) * S), ((x + 3.6) * S, mid * S), (x * S, (mid + 2.9) * S)],
                  fill=(250, 244, 228))
    return finish(image, w, h)


PARTS = [
    ("panel_frame", panel_frame), ("tooltip_frame", tooltip_frame), ("slot_frame", slot_frame),
    ("btn_normal", lambda rng: button(rng, "normal")), ("btn_hover", lambda rng: button(rng, "hover")),
    ("btn_pressed", lambda rng: button(rng, "pressed")), ("btn_disabled", lambda rng: button(rng, "disabled")),
    ("btn_primary", button_primary), ("bar_frame", bar_frame), ("bar_fill", bar_fill), ("divider", divider),
]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=os.path.join(ROOT, "assets", "ui"))
    parser.add_argument("--preview", default="")
    args = parser.parse_args()
    os.makedirs(args.out, exist_ok=True)
    made = []
    for index, (name, draw) in enumerate(PARTS):
        image = draw(random.Random(7300 + index))
        image.save(os.path.join(args.out, name + ".png"))
        made.append((name, image))
        print("wrote %s.png %dx%d" % (name, image.width, image.height))
    if args.preview:
        sheet = Image.new("RGBA", (1000, 640), VOID + (255,))
        x = y = 12
        row = 0
        for name, image in made:
            big = image.resize((image.width * 2, image.height * 2), Image.LANCZOS)
            if x + big.width > 988:
                x, y, row = 12, y + row + 12, 0
            sheet.alpha_composite(big, (x, y))
            x, row = x + big.width + 12, max(row, big.height)
        sheet.save(args.preview)


if __name__ == "__main__":
    main()
