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

HUD · 도구 원화 시트 (규격 _research/hud_tools_art_spec.md — 이 둘 중 하나라도 주면 버프 · 돋보기는 건너뛴다):
    --hud-icons 시트   4열 x 3행: 방벽 · 유지비 · 골드 · 연마석 / 달력 · 자물쇠 · UV 아이콘 · 브러시 아이콘 / 브러시 커서 · 모루 · (빈 칸 2)
                       -> assets/sprites/icon_*.png · ui_anvil.png, assets/ui/tools/*.png, data/art.lua 의 brush_cursor.hot_x · hot_y
    --hud-frames 시트  2열 x 2행: HUD 칩 틀 · 시계 판 / 레버 OFF · 레버 ON (안쪽 면은 남기고 바깥 배경만 지운다)
                       -> assets/ui/hud/*.png, assets/ui/tools/ui_lever_*.png
    빈 칸(콘텐츠 없음)은 건너뛴다 — 시트를 일부만 채워 넘겨도 된다.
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


def matte(rgb, seeds, holes=False):
    """배경 단색(seeds 에서 이어진 곳)을 지운 RGBA float 배열 — 소프트 매트 · 프린지 제거.
    holes: 그림에 갇힌 배경색 구멍(자물쇠 고리 안 · 붓 고리 안 — 사방 4px 넘게 배경색인 곳)도 뚫는다."""
    bg = bg_color(rgb)
    dist = np.abs(rgb.astype(np.float64) - bg).max(axis=2)
    hard = flood(dist <= HARD, seeds)
    if holes:
        core = ~grow(~((dist <= HARD) & ~hard), 4)             # 갇힌 배경색 덩어리의 안쪽 (잔 얼룩은 사라진다)
        ys, xs = np.nonzero(core)
        if len(ys) > 0:
            hard = hard | flood(dist <= HARD, list(zip(xs[::7].tolist(), ys[::7].tolist())))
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


SPRITES = os.path.join(ROOT, "assets", "sprites")
TOOLS = os.path.join(ROOT, "assets", "ui", "tools")
HUD = os.path.join(ROOT, "assets", "ui", "hud")
# (이름, 저장 경로, 방식, 크기): square = 여백 둔 정사각형 · long = 긴 변 · wide = 가로 폭 (비율 유지)
HUD_ICON_CELLS = [
    ("icon_ward", os.path.join(SPRITES, "icon_ward.png"), "long", 176), ("icon_tribute", os.path.join(SPRITES, "icon_tribute.png"), "long", 176),
    ("icon_gold", os.path.join(SPRITES, "icon_gold.png"), "long", 176), ("icon_stone", os.path.join(SPRITES, "icon_stone.png"), "long", 176),
    ("icon_calendar", os.path.join(SPRITES, "icon_calendar.png"), "long", 176), ("grid_lock", os.path.join(TOOLS, "grid_lock.png"), "square", 128),
    ("icon_uv", os.path.join(TOOLS, "icon_uv.png"), "square", 128), ("icon_brush", os.path.join(TOOLS, "icon_brush.png"), "square", 128),
    ("brush_cursor", os.path.join(TOOLS, "brush_cursor.png"), "long", 256), ("ui_anvil", os.path.join(SPRITES, "ui_anvil.png"), "wide", 272),
    None, None,
]
HUD_FRAME_CELLS = [
    ("chip_frame", os.path.join(HUD, "chip_frame.png"), "wide", 192), ("clock_plate", os.path.join(HUD, "clock_plate.png"), "wide", 536),
    ("ui_lever_off", os.path.join(TOOLS, "ui_lever_off.png"), "wide", 260), ("ui_lever_on", os.path.join(TOOLS, "ui_lever_on.png"), "wide", 260),
]


def split_grid(rgb, cols, rows):
    """빈 띠로 rows 줄 → 줄마다 따로 cols 칸 (줄마다 그림 폭이 달라도 된다) — 왼쪽 위부터 행 순서.
    경계 = 기대 위치(k/n)에 가장 가까운 빈 띠의 가운데, 빈 띠가 없으면 ±8% 안에서 콘텐츠가 가장 적은 줄."""
    content = np.abs(rgb.astype(np.float64) - bg_color(rgb)).max(axis=2) > HARD
    h, w = content.shape
    def cuts(profile, size, n):
        empty = np.concatenate(([False], profile <= 2, [False]))
        edges = np.flatnonzero(empty[1:] != empty[:-1])
        runs = [(a, b) for a, b in zip(edges[::2], edges[1::2]) if b - a >= 4]
        out = [0]
        for k in range(1, n):
            mid, reach = size * k // n, int(size * 0.08)
            inner = [r for r in runs if r[0] > 0 and r[1] < size and abs((r[0] + r[1]) / 2 - mid) <= size * 0.6 / n]
            if any(a <= mid < b and (a == 0 or b == size) for a, b in runs):
                out.append(mid)                                       # 가장자리까지 빈 띠 (빈 칸들) — 기대 위치 그대로
            elif inner:
                a, b = min(inner, key=lambda r: abs((r[0] + r[1]) / 2 - mid))
                out.append(int((a + b) // 2))
            else:
                part = profile[mid - reach:mid + reach]
                best = np.flatnonzero(part == part.min())
                out.append(mid - reach + int(best[np.argmin(np.abs(best - reach))]))
        return out + [size]
    ys = cuts(content.sum(axis=1), h, rows)
    boxes = []
    for r in range(rows):
        xs = cuts(content[ys[r]:ys[r + 1]].sum(axis=0), w, cols)
        boxes += [(xs[c], ys[r], xs[c + 1], ys[r + 1]) for c in range(cols)]
    return boxes


def fit_side(rgba, mode, size):
    image = Image.fromarray(rgba.round().clip(0, 255).astype(np.uint8), "RGBA")
    box = Image.fromarray((rgba[..., 3] >= CONTENT_ALPHA * 255).astype(np.uint8) * 255, "L").getbbox()
    image = image.crop(box)
    k = size / float(image.width if mode == "wide" else max(image.size))
    return image.convert("RGBa").resize((max(1, round(image.width * k)), max(1, round(image.height * k))), Image.LANCZOS).convert("RGBA"), box


def brush_tip(image):
    """세로로 선 붓의 털 끝: 맨 아래 불투명 줄들(높이의 4%)의 가로 중심 · 그 아래 끝."""
    alpha = np.asarray(image.getchannel("A")) > 128
    ys, xs = np.nonzero(alpha)
    low = ys >= ys.max() - max(2, int(image.height * 0.04))
    return (xs[low].mean() + 0.5) / image.width, (ys.max() + 0.5) / image.height


def sync_brush(hot):
    with open(ART_LUA, encoding="utf-8") as f:
        text = f.read()
    for key, value in (("hot_x", hot[0]), ("hot_y", hot[1])):
        text, n = re.subn(r"(brush_cursor = \{[^}]*?\b%s = )[0-9.]+" % key, r"\g<1>%.4f" % value, text, count=1, flags=re.S)
        if n != 1:
            raise SystemExit("data/art.lua: brush_cursor.%s not found" % key)
    with open(ART_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def process_cells(src, cols, rows, cells, art_sync, holes=False):
    rgb = np.asarray(Image.open(src).convert("RGB"))
    for spec, (x0, y0, x1, y1) in zip(cells, split_grid(rgb, cols, rows)):
        cell = rgb[y0:y1, x0:x1]
        h, w = cell.shape[:2]
        rgba, hard = matte(cell, border_seeds(w, h), holes)
        if spec is None or (~hard).sum() < 400:
            continue                                                  # 빈 칸
        name, path, mode, size = spec
        image, box = fit_square(rgba, size, BUFF_PAD) if mode == "square" else fit_side(rgba, mode, size)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        image.save(path, optimize=True)
        print("%-13s cell %s content %s -> %dx%d %s" % (name, (x0, y0, x1, y1), box, image.width, image.height, os.path.relpath(path, ROOT)))
        if name == "brush_cursor":
            hot = brush_tip(image)
            print("brush tip hot_x %.4f hot_y %.4f" % hot)
            if art_sync:
                sync_brush(hot)
                print("data/art.lua brush_cursor synced")
        elif name == "icon_uv":
            lens_from_cell(cell, art_sync)                            # 같은 돋보기 = UV 스캔 커서 (유리를 뚫는다)
        elif name == "ui_anvil":
            print("ui_anvil: re-measure data/art.lua anvil.face_top / face_cx / face_w by eye (work face of the new art)")


def lens_from_cell(cell, art_sync):
    """아이콘 시트의 돋보기 칸 → UV 돋보기 커서(LENS_OUT): 칠해진 유리(무채색 · 밝음)를 뚫고 유리 원을 재 data/art.lua 에."""
    from PIL import ImageFilter
    h, w = cell.shape[:2]
    rgba, _ = matte(cell, border_seeds(w, h), True)
    c = cell.astype(np.float64)
    glassy = (c.max(axis=2) - c.min(axis=2) < 30) & (c.mean(axis=2) > 95) & (rgba[..., 3] > 250)
    ys, xs = np.nonzero(glassy)
    glass = flood((c.max(axis=2) > 60) & (c.max(axis=2) - c.min(axis=2) < 45), [(int(np.median(xs)), int(np.median(ys)))])   # 먹선 테 안쪽의 무채색 면 전부
    glass = ~grow(~grow(glass, 5), 5)                           # 닫기: 유리 위 해칭 선을 삼킨다 (굵은 먹선 테는 남는다)
    soft = np.asarray(Image.fromarray(np.where(grow(glass, 1), 255, 0).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(1.2))) / 255.0
    rgba[..., 3] *= 1 - soft                                    # 유리 = 투명 (경계 부드럽게)
    image, box = fit_square(rgba, LENS_SIZE, LENS_PAD)
    image.save(LENS_OUT, optimize=True)
    gx, gy, gr, area = glass_circle(Image.open(LENS_OUT))
    lens = {"cx": gx / LENS_SIZE, "cy": gy / LENS_SIZE, "ratio": gr / LENS_SIZE}
    print("uv_lens       glass centre (%.1f, %.1f) radius %.1f -> glass_cx %.4f glass_cy %.4f glass_radius_ratio %.4f %s"
          % (gx, gy, gr, lens["cx"], lens["cy"], lens["ratio"], os.path.relpath(LENS_OUT, ROOT)))
    if art_sync:
        sync_art(lens)


def align_levers():
    """레버 OFF / ON 을 같은 캔버스로: 둘 다 받침 판 윗변 · 왼변에서 잘렸으므로 왼쪽 위에 붙이고 큰 쪽 크기로 투명 여백을 채운다."""
    paths = [os.path.join(TOOLS, "ui_lever_off.png"), os.path.join(TOOLS, "ui_lever_on.png")]
    if not all(os.path.exists(p) for p in paths):
        return
    images = [Image.open(p).convert("RGBA") for p in paths]
    w, h = max(i.width for i in images), max(i.height for i in images)
    for path, image in zip(paths, images):
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        canvas.paste(image, (0, 0))
        canvas.save(path, optimize=True)
    print("levers aligned to one %dx%d canvas (plate top-left anchored)" % (w, h))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--hud-icons")
    parser.add_argument("--hud-frames")
    parser.add_argument("--buffs", default=os.path.join(SHEETS, "buff_icons.png"))
    parser.add_argument("--lens", default=os.path.join(SHEETS, "uv_lens.png"))
    parser.add_argument("--no-art-sync", action="store_true")
    args = parser.parse_args()
    if args.hud_icons or args.hud_frames:
        if args.hud_icons:
            process_cells(args.hud_icons, 4, 3, HUD_ICON_CELLS, not args.no_art_sync, True)
        if args.hud_frames:
            process_cells(args.hud_frames, 2, 2, HUD_FRAME_CELLS, not args.no_art_sync)
            align_levers()
        return
    for buff_id, cell, box, size in process_buffs(args.buffs):
        print("buff %-13s cell %s content %s -> %dx%d (%d bytes)" % (buff_id, cell, box, BUFF_SIZE, BUFF_SIZE, size))
    if not os.path.exists(args.lens):
        print("lens sheet not found (%s) - skipped" % args.lens)
        return
    lens = process_lens(args.lens)
    print("lens content %s -> %dx%d (%d bytes)" % (lens["box"], LENS_SIZE, LENS_SIZE, lens["bytes"]))
    print("lens glass centre (%.2f, %.2f) px radius %.2f px area %d -> glass_cx %.4f glass_cy %.4f glass_radius_ratio %.4f"
          % (lens["px"] + (lens["area"], lens["cx"], lens["cy"], lens["ratio"])))
    if not args.no_art_sync:
        sync_art(lens)
        print("data/art.lua uv_lens synced")


if __name__ == "__main__":
    main()
