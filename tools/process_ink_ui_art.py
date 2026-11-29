"""tools/process_ink_ui_art.py — 패치 F 사람 원화 후처리: UV 돋보기 · 버프 아이콘 2x2 시트 (보라빛 먹색 단색 배경).

원본(assets/sheets/ — 배포에서 빠진다):
    uv_lens.png     정사각형 돋보기 한 장 (렌즈 유리 안쪽도 배경과 같은 단색)
    buff_icons.png  2x2 버프 아이콘 — 좌상 shield_1hit · 우상 atk_x2 · 좌하 def_x2 · 우하 self_fortify
결과:
    assets/ui/buffs/<id>.png   128x128 RGBA (콘텐츠 바운딩 박스 + 사방 PAD 여백 · 가운데)
    assets/ui/tools/uv_lens.png 512x512 RGBA (바운딩 박스 + LENS_PAD 여백 · 가운데)
    data/art.lua 의 uv_lens.glass_cx · glass_cy · glass_radius_ratio — 저장된 PNG 의 투명 유리 원에서 픽셀로 잰다

배경 지우기 (외곽 경계 기준 flood-fill — 안쪽 먹선 · 어두운 문양 바탕은 뚫리지 않는다):
  1. 배경색 = 테두리 띠의 중앙값 (원화의 배경은 노이즈 3 이하의 차가운 보라빛 먹색 — 그림의 먹선은 따뜻한 먹색이라 파랑이 떨어진다)
  2. 배경과의 거리 = 채널 차의 최댓값. HARD 이하로 이어진 곳을 테두리(유리는 가운데 씨앗)에서부터 4방향으로 채운다 → 투명
  3. 소프트 매트: 채운 영역에 맞닿은 SOFT 이하의 그림자 띠는 거리에 비례해 반투명 (HARD → 0 · SOFT → 1)
  4. 반투명 픽셀은 원화의 따뜻한 먹색으로 바꿔 보랏빛 배경색이 가장자리에 남지 않게 (프린지 제거)
  5. 줄일 때는 미리 곱한 알파(RGBa)로 리샘플 — 투명 쪽 색이 번져 들지 않는다

사용: python tools/process_ink_ui_art.py [--buffs 원본] [--lens 원본] [--no-art-sync]
"""

import argparse
import os
import re

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEETS = os.path.join(ROOT, "assets", "sheets")
BUFF_DIR = os.path.join(ROOT, "assets", "ui", "buffs")
LENS_OUT = os.path.join(ROOT, "assets", "ui", "tools", "uv_lens.png")
ART_LUA = os.path.join(ROOT, "data", "art.lua")

BUFF_IDS = ["shield_1hit", "atk_x2", "def_x2", "self_fortify"]     # 2x2: 좌상 · 우상 · 좌하 · 우하
HARD = 6            # 배경과의 거리가 이 이하면 배경 (원화 배경 노이즈 3 이하)
SOFT = 11           # 이 거리까지 채운 영역에 맞닿은 그림자 띠는 반투명 (원화 먹선은 11 이상 — 불투명으로 남는다)
SOFT_REACH = 6      # 소프트 매트를 미는 거리(px, 원화 기준)
WARM_INK = (20, 14, 11)
BUFF_SIZE, BUFF_PAD = 128, 0.07
LENS_SIZE, LENS_PAD = 512, 0.04
CONTENT_ALPHA = 0.1


def bg_color(rgb):
    band = np.concatenate([rgb[:32].reshape(-1, 3), rgb[-32:].reshape(-1, 3), rgb[:, :32].reshape(-1, 3), rgb[:, -32:].reshape(-1, 3)])
    return np.median(band, axis=0)


def flood(passable, seeds):
    """passable(bool) 안에서 seeds 와 4방향으로 이어진 곳."""
    h, w = passable.shape
    canvas = Image.fromarray(np.where(passable, 0, 255).astype(np.uint8), "L").copy()     # fromarray 는 읽기 전용 — 복사해야 채워진다
    for (x, y) in seeds:
        if passable[y, x]:
            ImageDraw.floodfill(canvas, (x, y), 128)
    return np.asarray(canvas) == 128


def border_seeds(w, h, step=16):
    seeds = []
    for x in range(0, w, step):
        seeds += [(x, 0), (x, h - 1)]
    for y in range(0, h, step):
        seeds += [(0, y), (w - 1, y)]
    return seeds


def grow(mask, radius):
    from PIL import ImageFilter
    image = Image.fromarray(np.where(mask, 255, 0).astype(np.uint8), "L")
    return np.asarray(image.filter(ImageFilter.MaxFilter(radius * 2 + 1))) > 0


def matte(rgb, seeds):
    """배경 단색(seeds 에서 이어진 곳)을 지운 RGBA float 배열 — 소프트 매트 · 프린지 제거."""
    bg = bg_color(rgb)
    dist = np.abs(rgb.astype(np.float64) - bg).max(axis=2)
    hard = flood(dist <= HARD, seeds)
    band = grow(hard, SOFT_REACH) & ~hard & (dist <= SOFT)
    alpha = np.ones(dist.shape)
    alpha[hard] = 0.0
    alpha[band] = np.clip((dist[band] - HARD) / (SOFT - HARD), 0, 1)
    out = np.zeros(rgb.shape[:2] + (4,), np.float64)
    out[..., :3] = rgb
    soft = (alpha < 1) & (alpha > 0)
    out[soft, :3] = WARM_INK                                   # 보랏빛 배경이 섞인 가장자리 → 원화의 따뜻한 먹색
    out[..., 3] = alpha * 255
    return out, hard


def fit_square(rgba, side, pad):
    """콘텐츠 바운딩 박스로 자르고, 사방 pad(변 대비) 여백을 둔 정사각형 가운데에 놓고 side x side 로."""
    image = Image.fromarray(rgba.round().clip(0, 255).astype(np.uint8), "RGBA")
    box = Image.fromarray((rgba[..., 3] >= CONTENT_ALPHA * 255).astype(np.uint8) * 255, "L").getbbox()
    image = image.crop(box)
    span = max(image.size) / (1 - 2 * pad)
    canvas = Image.new("RGBA", (int(round(span)), int(round(span))), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((canvas.width - image.width) // 2, (canvas.height - image.height) // 2))
    return canvas.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA"), box


def split_2x2(rgb):
    """콘텐츠가 가장 적은 가로 · 세로 줄(가운데 ±10%)로 4칸."""
    bg = bg_color(rgb)
    content = np.abs(rgb.astype(np.float64) - bg).max(axis=2) > HARD
    h, w = content.shape
    def cut(profile, size):
        lo, hi = int(size * 0.4), int(size * 0.6)
        part = profile[lo:hi]
        best = np.flatnonzero(part == part.min())
        return lo + int(best[np.argmin(np.abs(best - (size // 2 - lo)))])
    cx, cy = cut(content.sum(axis=0), w), cut(content.sum(axis=1), h)
    return [(0, 0, cx, cy), (cx, 0, w, cy), (0, cy, cx, h), (cx, cy, w, h)]


def process_buffs(src):
    rgb = np.asarray(Image.open(src).convert("RGB"))
    os.makedirs(BUFF_DIR, exist_ok=True)
    report = []
    for buff_id, (x0, y0, x1, y1) in zip(BUFF_IDS, split_2x2(rgb)):
        cell = rgb[y0:y1, x0:x1]
        h, w = cell.shape[:2]
        rgba, _ = matte(cell, border_seeds(w, h))
        image, box = fit_square(rgba, BUFF_SIZE, BUFF_PAD)
        path = os.path.join(BUFF_DIR, buff_id + ".png")
        image.save(path, optimize=True)
        report.append((buff_id, (x0, y0, x1, y1), box, os.path.getsize(path)))
    return report


def glass_circle(image):
    """저장된 돋보기 PNG 의 투명 유리: 테두리와 이어지지 않은 반투명 미만(α < 128) 영역 → 중심 · 반지름(면적 기준)."""
    alpha = np.asarray(image.getchannel("A"))
    clear = alpha < 128
    h, w = clear.shape
    outside = flood(clear, border_seeds(w, h, 4))
    inner = clear & ~outside
    ys, xs = np.nonzero(inner)
    cx, cy = xs.mean() + 0.5, ys.mean() + 0.5
    radius = np.sqrt(inner.sum() / np.pi)
    return cx, cy, radius, inner.sum()


def process_lens(src):
    rgb = np.asarray(Image.open(src).convert("RGB"))
    h, w = rgb.shape[:2]
    bg = bg_color(rgb)
    dist = np.abs(rgb.astype(np.float64) - bg).max(axis=2)
    outer = flood(dist <= HARD, border_seeds(w, h))
    inside = (dist <= HARD) & ~outer                            # 렌즈 유리 = 테두리와 이어지지 않은 가장 큰 배경색 덩어리
    ys, xs = np.nonzero(inside)
    seed = (int(np.median(xs)), int(np.median(ys)))
    rgba, _ = matte(rgb, border_seeds(w, h) + [seed])
    image, box = fit_square(rgba, LENS_SIZE, LENS_PAD)
    os.makedirs(os.path.dirname(LENS_OUT), exist_ok=True)
    image.save(LENS_OUT, optimize=True)
    cx, cy, radius, area = glass_circle(Image.open(LENS_OUT))
    return {"cx": cx / LENS_SIZE, "cy": cy / LENS_SIZE, "ratio": radius / LENS_SIZE, "px": (cx, cy, radius), "area": area,
            "box": box, "bytes": os.path.getsize(LENS_OUT)}


def sync_art(lens):
    with open(ART_LUA, encoding="utf-8") as f:
        text = f.read()
    values = {"glass_cx": lens["cx"], "glass_cy": lens["cy"], "glass_radius_ratio": lens["ratio"]}
    for key, value in values.items():
        text, n = re.subn(r"(uv_lens = \{[^}]*?\b%s = )[0-9.]+" % key, r"\g<1>%.4f" % value, text, count=1, flags=re.S)
        if n != 1:
            raise SystemExit("data/art.lua: uv_lens.%s not found" % key)
    with open(ART_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--buffs", default=os.path.join(SHEETS, "buff_icons.png"))
    parser.add_argument("--lens", default=os.path.join(SHEETS, "uv_lens.png"))
    parser.add_argument("--no-art-sync", action="store_true")
    args = parser.parse_args()
    for buff_id, cell, box, size in process_buffs(args.buffs):
        print("buff %-13s cell %s content %s -> %dx%d (%d bytes)" % (buff_id, cell, box, BUFF_SIZE, BUFF_SIZE, size))
    lens = process_lens(args.lens)
    print("lens content %s -> %dx%d (%d bytes)" % (lens["box"], LENS_SIZE, LENS_SIZE, lens["bytes"]))
    print("lens glass centre (%.2f, %.2f) px radius %.2f px area %d -> glass_cx %.4f glass_cy %.4f glass_radius_ratio %.4f"
          % (lens["px"] + (lens["area"], lens["cx"], lens["cy"], lens["ratio"])))
    if not args.no_art_sync:
        sync_art(lens)
        print("data/art.lua uv_lens synced")


if __name__ == "__main__":
    main()
