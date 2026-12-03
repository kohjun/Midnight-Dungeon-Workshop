"""사람이 그린 UI 9-슬라이스 4종 시트 -> assets/ui/skin/*.png (Pillow + numpy).

    python tools/process_ui_skin_sheet.py [시트] [--set 1|2] [--out assets/ui/skin] [--preview 미리보기.png]

--set 2 = 둘째 시트(assets/sheets/ui_skin_sheet_2.png): 위 왼쪽 보조 철제 버튼 · 위 오른쪽 무기 칸 틀 · 활성 탭 · 비활성 탭.

시트(기본 assets/sheets/ui_skin_sheet.png): 단색 어두운 배경 위에 위 왼쪽 철제 패널 · 위 오른쪽 양피지 장부 패널 ·
가운데 붉은 밀랍 버튼 · 아래 철제 황동 게이지 틀. 부품마다
  1. 배경과 다른 픽셀의 행 · 열 투영으로 상자를 찾는다 (위 띠는 좌우 둘로)
  2. 바깥 경계에서만 배경색을 flood-fill 로 지운다 (안쪽의 어두운 면 · 먹선은 그대로) — 게이지는 가운데 구멍도 한 번 더
  3. 지운 영역에 닿은 1px 띠는 배경과의 거리로 소프트 매트, 색은 먹색으로 (프린지 제거)
  4. 패널은 정사각형 캔버스 256x256, 가로형은 가로 256px (종횡비 유지) 로 줄여 저장 (알파를 곱한 채 LANCZOS)
끝나면 부품 크기와, 9-슬라이스 여백을 재는 데 쓰는 구멍 · 불투명 상자를 찍는다.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

INK = (18, 14, 11)          # #120E0B
BG_TOL = 6                  # 배경으로 보는 채널 최대 차이
MATTE_FULL = 14             # 이 거리부터 완전 불투명
WIDTH = 256
SETS = {     # 시트 종류 -> (기본 시트, 부품 이름 — 위 띠 왼쪽 · 오른쪽 · 가운데 띠 · 아래 띠)
    "1": ("assets/sheets/ui_skin_sheet.png", ("panel_iron", "panel_ledger", "btn_wax_primary", "gauge_frame")),
    "2": ("assets/sheets/ui_skin_sheet_2.png", ("btn_iron_secondary", "slot_weapon", "tab_active", "tab_inactive")),
}
SQUARE = {"panel_iron": True, "panel_ledger": True, "slot_weapon": True}
HOLE = {"gauge_frame": True}


def runs(flags, gap=12):
    out, start, last = [], None, None
    for i in np.where(flags)[0]:
        if start is None:
            start = i
        elif i - last > gap:
            out.append((start, last))
            start = i
        last = i
    if start is not None:
        out.append((start, last))
    return out


def boxes(dist):
    mask = dist > BG_TOL + 4
    rows = [r for r in runs(mask.sum(1) > 3) if r[1] - r[0] > 40]
    assert len(rows) == 3, "expected 3 bands, found %d" % len(rows)
    found = []
    for n, (y0, y1) in enumerate(rows):
        cols = [c for c in runs(mask[y0:y1 + 1].sum(0) > 3, gap=30) if c[1] - c[0] > 40]
        assert len(cols) == (2 if n == 0 else 1), "band %d: %d parts" % (n, len(cols))
        for x0, x1 in cols:
            sub = mask[y0:y1 + 1, x0:x1 + 1]
            ys = np.where(sub.sum(1) > 0)[0]
            found.append((x0, y0 + ys[0], x1, y0 + ys[-1]))
    return found


def flood(bg_like, seeds):
    """bg_like(bool) 안에서 seeds 와 이어진 영역 (PIL floodfill)."""
    img = Image.fromarray(np.where(bg_like, 0, 255).astype(np.uint8), "L").copy()     # fromarray 는 읽기 전용 버퍼라 복사해야 칠해진다
    for seed in seeds:
        if img.getpixel(seed) == 0:
            ImageDraw.floodfill(img, seed, 128)
    return np.asarray(img) == 128


def grow(mask):
    out = mask.copy()
    out[1:] |= mask[:-1]
    out[:-1] |= mask[1:]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def cut(rgb, bg, box, hole):
    pad = 6
    x0, y0, x1, y1 = box
    crop = rgb[y0 - pad:y1 + 1 + pad, x0 - pad:x1 + 1 + pad].astype(int)
    dist = np.abs(crop - bg).max(axis=2)
    bg_like = dist <= BG_TOL
    h, w = dist.shape
    gone = flood(bg_like, [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)])
    if hole:
        gone |= flood(bg_like, [(w // 2, h // 2)])
    alpha = np.where(gone, 0.0, 1.0)
    rim = grow(gone) & ~gone                      # 지운 영역에 닿은 1px 띠
    soft = np.clip((dist - BG_TOL / 2.0) / (MATTE_FULL - BG_TOL / 2.0), 0.0, 1.0)
    alpha[rim] = soft[rim]
    out = crop.copy()
    rim2 = (grow(grow(gone)) & ~gone) & (dist < MATTE_FULL + 6)   # 배경이 섞인 어두운 띠는 먹색으로
    out[rim2] = INK
    rgba = np.dstack([out, alpha * 255]).astype(np.uint8)
    ys, xs = np.where(alpha > 0)
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def shrink(rgba, square):
    img = Image.fromarray(rgba, "RGBA")
    w, h = img.size
    if square:
        side = max(w, h)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.paste(img, ((side - w) // 2, (side - h) // 2))
        img, size = canvas, (WIDTH, WIDTH)
    else:
        size = (WIDTH, int(round(h * WIDTH / float(w))))
    return img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def report(name, img):
    a = np.asarray(img)[:, :, 3]
    ys, xs = np.where(a > 128)
    line = "%-16s %dx%d opaque x %d..%d y %d..%d" % (name, img.size[0], img.size[1], xs.min(), xs.max(), ys.min(), ys.max())
    if name in HOLE:
        cy, cx = a.shape[0] // 2, a.shape[1] // 2
        row, col = np.where(a[cy] < 128)[0], np.where(a[:, cx] < 128)[0]
        line += " | hole x %d..%d y %d..%d" % (row.min(), row.max(), col.min(), col.max())
    print(line)


def preview(images, path):
    gap, zoom = 16, 2
    w = sum(i.size[0] for i in images) * zoom + gap * (len(images) + 1)
    row_h = max(i.size[1] for i in images) * zoom + gap * 2
    sheet = Image.new("RGB", (w, row_h * 2), (18, 16, 20))
    ImageDraw.Draw(sheet).rectangle([0, row_h, w, row_h * 2], fill=(232, 226, 210))
    for band in range(2):
        x = gap
        for img in images:
            big = img.resize((img.size[0] * zoom, img.size[1] * zoom), Image.NEAREST)
            sheet.paste(big, (x, band * row_h + gap), big)
            x += big.size[0] + gap
    sheet.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet", nargs="?")
    ap.add_argument("--set", default="1", choices=sorted(SETS))
    ap.add_argument("--out", default="assets/ui/skin")
    ap.add_argument("--preview")
    args = ap.parse_args()
    default_sheet, parts = SETS[args.set]
    rgb = np.asarray(Image.open(args.sheet or default_sheet).convert("RGB"))
    bg = np.median(rgb[::7, ::7].reshape(-1, 3), axis=0)
    found = boxes(np.abs(rgb.astype(int) - bg).max(axis=2))
    os.makedirs(args.out, exist_ok=True)
    images = []
    for name, box in zip(parts, found):
        img = shrink(cut(rgb, bg, box, name in HOLE), name in SQUARE)
        img.save(os.path.join(args.out, name + ".png"))
        report(name, img)
        images.append(img)
    if args.preview:
        preview(images, args.preview)
    return 0


if __name__ == "__main__":
    sys.exit(main())
