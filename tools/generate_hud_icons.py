"""상단 HUD 칩 아이콘 생성기 — 원화 아이콘(ui_props.png 의 icon_guild · icon_quest …)과 같은 결의 칠한 아이콘 2장.

  icon_calendar.png : 붉은 가죽 머리띠 · 황동 고리 두 개 · 양피지 달력 장(지난 날은 X, 오늘은 붉은 잉크 동그라미) · 리본 책갈피
  icon_tribute.png  : 길드 결계 인장(붉은 밀랍 · 황동 방패 룬) + 리본 꼬리 + 금화 한 닢 — 결계 유지비

같은 그리기 규칙: 4배 슈퍼샘플링 · 부위마다 굵은 먹선(팽창 마스크) · 세로 그라데이션 · 좌상단 하이라이트 / 우하단 그림자 테두리 ·
미세한 종이 결 노이즈 → 176px 로 줄이고 그림 둘레만 남긴다. Pillow · numpy 필요, 매번 같은 결과(시드 고정)로 덮어쓴다.
게임은 파일이 없으면 코드 심볼(ui/HudSymbols)로 그린다 (ui/HudStatus).

    python tools/generate_hud_icons.py
"""

import math
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 176
SS = 4
INK = (22, 16, 12)
INK_W = 5                 # 먹선 두께 (176px 기준)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites")
RNG = np.random.default_rng(4242)


def s(v):
    return int(round(v * SS))


def blank_mask():
    return Image.new("L", (SIZE * SS, SIZE * SS), 0)


def dilate(mask, px):
    out = mask
    steps = max(1, s(px) // 2)
    for _ in range(steps):
        out = out.filter(ImageFilter.MaxFilter(5))
    return out


def gradient(top, bottom, box):
    """box(y0, y1) 안에서 위 → 아래 그라데이션 RGB 배열 + 종이 결 노이즈"""
    h = SIZE * SS
    y = np.arange(h, dtype=np.float32)[:, None]
    y0, y1 = box
    t = np.clip((y - y0) / max(1.0, (y1 - y0)), 0, 1)
    top, bottom = np.array(top, np.float32), np.array(bottom, np.float32)
    rgb = top[None, None, :] * (1 - t[..., None]) + bottom[None, None, :] * t[..., None]
    rgb = np.repeat(rgb, h, axis=1)
    noise = RNG.normal(0, 1, (h // 2, h // 2)).astype(np.float32)
    noise = np.kron(noise, np.ones((2, 2), np.float32))[:h, :h]
    rgb = rgb * (1 + noise[..., None] * 0.035)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def shift(mask, dx, dy):
    return ImageChops.offset(mask, s(dx), s(dy))


def paint(canvas, mask, top, bottom, box=None, ink=True, rim=True, ink_w=INK_W):
    """한 부위: 먹선(팽창) → 그라데이션 채움 → 하이라이트 · 그림자 테두리"""
    bbox = mask.getbbox()
    if bbox is None:
        return
    if ink:
        canvas.paste(INK + (255,), (0, 0), dilate(mask, ink_w))
    box = box or (bbox[1], bbox[3])
    canvas.paste(gradient(top, bottom, box), (0, 0), mask)
    if rim:
        light = ImageChops.subtract(mask, shift(mask, 2.4, 2.4))
        dark = ImageChops.subtract(mask, shift(mask, -2.6, -2.6))
        canvas.paste((255, 246, 214, 255), (0, 0), light.point(lambda v: v * 0.34))
        canvas.paste((10, 6, 4, 255), (0, 0), dark.point(lambda v: v * 0.42))


def stroke(canvas, points, color, width, closed=False):
    layer = blank_mask()
    d = ImageDraw.Draw(layer)
    pts = [(s(x), s(y)) for x, y in points]
    if closed:
        pts = pts + [pts[0]]
    d.line(pts, fill=255, width=s(width), joint="curve")
    for x, y in (pts[0], pts[-1]):
        r = s(width) / 2
        d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    canvas.paste(color + (255,), (0, 0), layer)


def rounded(box, radius):
    m = blank_mask()
    ImageDraw.Draw(m).rounded_rectangle([s(v) for v in box], radius=s(radius), fill=255)
    return m


def ellipse(box):
    m = blank_mask()
    ImageDraw.Draw(m).ellipse([s(v) for v in box], fill=255)
    return m


def polygon(points):
    m = blank_mask()
    ImageDraw.Draw(m).polygon([(s(x), s(y)) for x, y in points], fill=255)
    return m


def finish(canvas, name):
    small = canvas.resize((SIZE, SIZE), Image.LANCZOS)
    bbox = small.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    pad = 3
    small = small.crop((max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(SIZE, bbox[2] + pad), min(SIZE, bbox[3] + pad)))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".png")
    small.save(path)
    print("wrote", path, small.size)


def ribbon(canvas, x0, y0, x1, y1, width, top, bottom):
    """리본 꼬리: 시작점에서 끝점까지 띠 + 끝의 V 홈"""
    ang = math.atan2(y1 - y0, x1 - x0)
    nx, ny = -math.sin(ang) * width / 2, math.cos(ang) * width / 2
    tx, ty = math.cos(ang) * width * 0.55, math.sin(ang) * width * 0.55
    pts = [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - tx, y1 - ty), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]
    paint(canvas, polygon(pts), top, bottom)


def calendar():
    c = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    # 뒤에 겹친 장 (두께감)
    paint(c, rounded((36, 46, 154, 160), 12), (168, 132, 88), (118, 86, 54))
    # 양피지 장
    page = rounded((24, 38, 144, 152), 12)
    paint(c, page, (240, 220, 176), (196, 160, 108))
    # 붉은 가죽 머리띠 (장의 윗부분)
    band = ImageChops.multiply(page, rounded((24, 38, 144, 74), 0).point(lambda v: v))
    paint(c, band, (168, 48, 38), (104, 26, 22), ink=False)
    stroke(c, [(26, 74), (142, 74)], INK, 3.2)
    stroke(c, [(30, 46), (138, 46)], (226, 120, 96), 1.4)          # 가죽 윗면 반사
    # 황동 고리 두 개
    for x in (56, 112):
        paint(c, rounded((x - 6, 22, x + 6, 56), 6), (246, 214, 128), (150, 104, 42), ink_w=4)
        stroke(c, [(x - 2, 27), (x - 2, 48)], (255, 244, 200), 1.6)
    # 달력 칸 (4열 x 3행) — 먹선, 지난 날은 X, 오늘은 붉은 동그라미
    gx0, gy0, cw, ch = 36, 86, 24, 19
    ink = (88, 58, 36)
    for col in range(5):
        stroke(c, [(gx0 + col * cw, gy0), (gx0 + col * cw, gy0 + ch * 3)], ink, 1.6)
    for row in range(4):
        stroke(c, [(gx0, gy0 + row * ch), (gx0 + cw * 4, gy0 + row * ch)], ink, 1.6)
    for i in range(6):
        col, row = i % 4, i // 4
        cx, cy = gx0 + col * cw + cw / 2, gy0 + row * ch + ch / 2
        stroke(c, [(cx - 6, cy - 5), (cx + 6, cy + 5)], (70, 44, 28), 2.2)
        stroke(c, [(cx + 6, cy - 5), (cx - 6, cy + 5)], (70, 44, 28), 2.2)
    cx, cy = gx0 + 2 * cw + cw / 2, gy0 + 1 * ch + ch / 2
    ring = [(cx + math.cos(a) * 12.5, cy + math.sin(a) * 9.5) for a in np.linspace(-2.6, 3.9, 28)]
    stroke(c, ring, (176, 30, 26), 3.0)
    # 리본 책갈피
    ribbon(c, 120, 140, 126, 170, 13, (186, 44, 36), (118, 22, 20))
    finish(c, "icon_calendar")


def wax_edge(cx, cy, radius, bumps, depth):
    pts = []
    for i in range(bumps * 6):
        a = i / (bumps * 6) * math.tau
        r = radius + depth * math.sin(a * bumps) + depth * 0.35 * math.sin(a * bumps * 2.7 + 1.3)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def tribute():
    c = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    cx, cy = 82, 78
    # 리본 꼬리 두 갈래 (인장 뒤)
    ribbon(c, cx - 10, cy + 20, cx - 34, cy + 86, 22, (176, 40, 32), (110, 22, 18))
    ribbon(c, cx + 12, cy + 20, cx + 30, cy + 88, 22, (166, 36, 30), (100, 20, 16))
    # 금화 한 닢 (오른쪽 아래, 두께 + 윗면)
    paint(c, ellipse((106, 110, 160, 156)), (170, 116, 34), (110, 70, 20))
    coin = ellipse((106, 102, 160, 148))
    paint(c, coin, (255, 222, 120), (196, 142, 44))
    stroke(c, [(133 + math.cos(a) * 18, 125 + math.sin(a) * 15) for a in np.linspace(0, math.tau, 36)], (150, 98, 28), 2.0)
    star = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 10 if i % 2 == 0 else 4.2
        star.append((133 + math.cos(a) * r, 125 + math.sin(a) * r * 0.85))
    paint(c, polygon(star), (176, 118, 30), (132, 84, 22), ink=False, rim=False)
    # 붉은 밀랍 인장
    paint(c, polygon(wax_edge(cx, cy, 52, 9, 3.2)), (214, 62, 46), (122, 24, 20))
    inner = ellipse((cx - 37, cy - 37, cx + 37, cy + 37))
    paint(c, inner, (150, 34, 28), (196, 60, 44), ink=False)          # 눌린 안쪽: 그라데이션 반대로
    stroke(c, [(cx + math.cos(a) * 37, cy + math.sin(a) * 37) for a in np.linspace(0, math.tau, 48)], (92, 16, 14), 2.6)
    stroke(c, [(cx + math.cos(a) * 41, cy + math.sin(a) * 41) for a in np.linspace(3.5, 5.4, 16)], (246, 150, 120), 2.0)
    # 황동 방패 + 결계 룬
    shield = [(cx - 22, cy - 26), (cx + 22, cy - 26), (cx + 22, cy - 2), (cx + 14, cy + 16), (cx, cy + 27), (cx - 14, cy + 16),
              (cx - 22, cy - 2)]
    paint(c, polygon(shield), (250, 216, 132), (164, 112, 40), ink_w=4)
    rune = (120, 216, 236)
    stroke(c, [(cx, cy - 18), (cx, cy + 16)], (24, 40, 52), 6.0)
    stroke(c, [(cx - 11, cy - 14), (cx, cy - 2), (cx + 11, cy - 14)], (24, 40, 52), 6.0)
    stroke(c, [(cx - 10, cy + 12), (cx, cy + 4), (cx + 10, cy + 12)], (24, 40, 52), 5.0)
    stroke(c, [(cx, cy - 18), (cx, cy + 16)], rune, 3.0)
    stroke(c, [(cx - 11, cy - 14), (cx, cy - 2), (cx + 11, cy - 14)], rune, 3.0)
    stroke(c, [(cx - 10, cy + 12), (cx, cy + 4), (cx + 10, cy + 12)], rune, 2.4)
    finish(c, "icon_tribute")


def main():
    calendar()
    tribute()
    return 0


if __name__ == "__main__":
    sys.exit(main())
