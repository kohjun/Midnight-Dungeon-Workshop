"""대기(Idle) 루프 시트 변환 CLI — 크로마키 격자 시트 PNG 또는 루프 영상(MP4)을 게임에 바로 꽂는 투명 PNG 격자 시트로.

    python tools/sprite_pipe.py in.png --preset hero
    python tools/sprite_pipe.py goblin.mp4 --preset monster --id goblin --frames 16
    python tools/sprite_pipe.py elina.png --preset elina --mood present --bg "#FF00FF" --outline 1
    python tools/sprite_pipe.py --self-test

입력: --grid CxR(기본 6x6) 격자 시트 PNG, 또는 영상(mp4 · webm · mov · gif — OpenCV 가 있으면 읽는다).
처리: ① 배경색 감지(테두리 픽셀 — 초록 #00FF00 · 마젠타 #FF00FF · 파랑 #0000FF, --bg 로 지정) → 색 거리 크로마키
        (전역 키라 팔 · 머리카락 사이에 갇힌 배경도 지운다, --tolerance)
     ② 디스필 — 경계 근처에 번진 배경색을 걷어 낸다  ③ --crop-edges N: 가장자리 N px 깎기(헤일로)
     ④ --outline N --outline-color #120E0B: 바깥에 먹선 N px
     ⑤ 프레임 고르기 --frames K --select even|motion (motion = 변화량이 고르게 나뉘도록)
     ⑥ 모든 프레임의 합집합 상자를 한 번에 맞춰 칸에 넣는다 (프레임마다 따로 맞추지 않아 떨림이 없다)
        hero · monster = 발바닥 가운데(칸 높이의 93.75%) / elina · guest = 칸 바닥 가운데
출력: 게임용 시트 PNG(--out, 기본 assets/anim/…) · data/idle_anim.lua 에 붙일 Lua 줄 · 어두운 배경(#121014) 검수용
     미리보기 WebP + GIF (_research/anim_previews/ — 빌드에서 빠진다).
필요: Pillow · NumPy (영상 입력은 OpenCV).
"""

import argparse
import math
import os
import sys
import tempfile

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEYS = {"green": (0, 255, 0), "magenta": (255, 0, 255), "blue": (0, 0, 255)}
PREVIEW_BG = (0x12, 0x10, 0x14)
PRESETS = {
    # cell = 칸 px · grid = 출력 격자 · foot = 발(바닥)선 몫 · fill = 칸 안에서 그림이 차지할 최대 몫 · fps
    "hero": {"cell": 256, "grid": (6, 6), "foot": 0.9375, "fill": 0.86, "fps": 12, "kind": "hero"},
    "monster": {"cell": 256, "grid": (6, 6), "foot": 0.9375, "fill": 0.86, "fps": 12, "kind": "monster"},
    "elina": {"cell": 320, "grid": (4, 4), "foot": 1.0, "fill": 0.96, "fps": 8, "kind": "elina"},
    "guest": {"cell": 320, "grid": (4, 4), "foot": 1.0, "fill": 0.96, "fps": 8, "kind": "guest"},
}


def parse_color(text):
    text = text.strip().lstrip("#")
    if text.lower() in KEYS:
        return KEYS[text.lower()]
    if len(text) != 6:
        raise SystemExit("color must be #RRGGBB or green|magenta|blue: %s" % text)
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def load_frames(path, grid):
    ext = os.path.splitext(path)[1].lower()
    if ext in (".mp4", ".webm", ".mov", ".avi", ".mkv"):
        try:
            import cv2
        except ImportError:
            raise SystemExit("video input needs OpenCV (pip install opencv-python), or export a grid PNG instead")
        capture, frames = cv2.VideoCapture(path), []
        while True:
            ok, frame = capture.read()
            if not ok:
                break
            frames.append(np.asarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB), dtype=np.float32))
        capture.release()
        if not frames:
            raise SystemExit("no frames read from %s" % path)
        return frames
    image = Image.open(path)
    if getattr(image, "n_frames", 1) > 1:
        frames = []
        for index in range(image.n_frames):
            image.seek(index)
            frames.append(np.asarray(image.convert("RGB"), dtype=np.float32))
        return frames
    sheet = np.asarray(image.convert("RGB"), dtype=np.float32)
    cols, rows = grid
    ch, cw = sheet.shape[0] // rows, sheet.shape[1] // cols
    return [sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] for r in range(rows) for c in range(cols)]


def detect_bg(frames):
    """테두리 픽셀의 중앙값에 가장 가까운 크로마 색."""
    first = frames[0]
    border = np.concatenate([first[0], first[-1], first[:, 0], first[:, -1]])
    median = np.median(border, axis=0)
    name = min(KEYS, key=lambda key: float(np.sum((median - np.array(KEYS[key])) ** 2)))
    return KEYS[name]


def chroma_key(rgb, bg, tolerance):
    """색 거리 → 알파 (tolerance 안 = 투명, 1.6배까지 부드럽게)."""
    distance = np.sqrt(np.sum((rgb - np.array(bg, dtype=np.float32)) ** 2, axis=2))
    return np.clip((distance - tolerance) / max(1.0, tolerance * 0.6), 0.0, 1.0)


def shift_max(alpha, radius, grow=True):
    """정사각 팽창(grow) · 침식."""
    if radius <= 0:
        return alpha
    image = Image.fromarray((alpha * 255).astype(np.uint8))
    size = radius * 2 + 1
    image = image.filter(ImageFilter.MaxFilter(size) if grow else ImageFilter.MinFilter(size))
    return np.asarray(image, dtype=np.float32) / 255.0


def despill(rgb, alpha, bg):
    """경계에서 3px 안의 픽셀만: 배경의 주된 채널이 나머지를 넘지 못하게."""
    near = shift_max(1.0 - alpha, 3) > 0.02
    out = rgb.copy()
    r, g, b = out[..., 0], out[..., 1], out[..., 2]
    strong = [channel for channel in range(3) if bg[channel] > 160]
    weak = [channel for channel in range(3) if bg[channel] <= 160]
    if not strong or not weak:
        return out
    limit = np.max(np.stack([out[..., channel] for channel in weak]), axis=0)
    for channel in strong:
        plane = (r, g, b)[channel]
        plane[near] = np.minimum(plane, limit)[near]
    return out


def add_outline(rgba, width, color):
    alpha = rgba[..., 3]
    ring = np.clip(shift_max(alpha, width) - alpha, 0.0, 1.0)
    out = rgba.copy()
    for channel in range(3):
        out[..., channel] = rgba[..., channel] * alpha + color[channel] * (1.0 - alpha)
    out[..., 3] = np.clip(alpha + ring, 0.0, 1.0)
    return out


def pick(frames, count, mode):
    if count >= len(frames):
        return list(range(len(frames)))
    if mode == "motion":                                   # 누적 변화량을 고르게 나눈다
        small = [np.asarray(Image.fromarray(f.astype(np.uint8)).resize((48, 48)), dtype=np.float32) for f in frames]
        steps = [float(np.mean(np.abs(small[i] - small[i - 1]))) + 1e-3 for i in range(1, len(small))]
        total, marks, indices, run, at = sum(steps), [], [0], 0.0, 1
        marks = [total * k / count for k in range(1, count)]
        for index, step in enumerate(steps, start=1):
            run += step
            while at <= len(marks) and run >= marks[at - 1] and len(indices) < count:
                if index not in indices:
                    indices.append(index)
                at += 1
        spare = [i for i in range(len(frames)) if i not in indices]
        while len(indices) < count:
            indices.append(spare.pop(0))
        return sorted(indices)
    return [int(round(k * len(frames) / count)) % len(frames) for k in range(count)]


def process(frames, bg, tolerance, crop_edges, outline, outline_color):
    out = []
    for rgb in frames:
        alpha = chroma_key(rgb, bg, tolerance)
        rgb = despill(rgb, alpha, bg)
        if crop_edges > 0:
            alpha = np.minimum(alpha, shift_max(alpha, crop_edges, grow=False))
        rgba = np.dstack([rgb, alpha * 255.0])
        rgba[..., 3] /= 255.0
        if outline > 0:
            rgba = add_outline(rgba, outline, outline_color)
        out.append(rgba)
    return out


def union_box(frames):
    mask = np.zeros(frames[0].shape[:2], dtype=bool)
    for rgba in frames:
        mask |= rgba[..., 3] > 0.03
    ys, xs = np.where(mask)
    if len(xs) == 0:
        raise SystemExit("nothing left after keying - check --bg / --tolerance")
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def layout(frames, preset, cell):
    """합집합 상자를 칸에 맞춘다: 가로 가운데 · 아래 = 발선."""
    left, top, right, bottom = union_box(frames)
    bw, bh = right - left, bottom - top
    foot = int(round(cell * preset["foot"]))
    scale = min(cell * preset["fill"] / bw, (foot - cell * (1 - preset["fill"]) * 0.5) / bh)
    w, h = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
    cells = []
    for rgba in frames:
        crop = rgba[top:bottom, left:right].copy()
        crop[..., :3] *= crop[..., 3:4]                                         # 미리 곱해 줄여야 가장자리에 배경색이 안 번진다
        image = Image.fromarray(np.clip(np.dstack([crop[..., :3], crop[..., 3] * 255.0]), 0, 255).astype(np.uint8), "RGBa")
        image = image.resize((w, h), Image.LANCZOS).convert("RGBA")
        canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        canvas.paste(image, ((cell - w) // 2, foot - h))
        cells.append(canvas)
    return cells


def default_out(preset, ident, mood):
    if preset == "hero":
        return "assets/anim/hero/idle.png", "hero_stand"
    if preset == "monster":
        return "assets/anim/monsters/%s_idle.png" % ident, "%s_idle" % ident
    if preset == "elina":
        name = "elina_%s_idle" % mood if mood else "elina_idle"
        return "assets/anim/npcs/%s.png" % name, name
    return "assets/anim/guests/%s_idle.png" % ident, "guest_%s_idle" % ident


def lua_snippet(clip, preset, rel, cols, rows, count, fps):
    file = rel.replace("\\", "/").split("assets/anim/", 1)[-1]
    return ('        %s = { kind = "%s", file = "%s", cols = %d, rows = %d, frame_count = %d, fps = %d },'
            % (clip, preset["kind"], file, cols, rows, count, fps))


def save_previews(cells, fps, folder, name):
    os.makedirs(folder, exist_ok=True)
    shots = []
    for cell in cells:
        base = Image.new("RGBA", cell.size, PREVIEW_BG + (255,))
        base.alpha_composite(cell)
        shots.append(base.convert("RGB"))
    paths, duration = [], int(round(1000 / fps))
    for ext in ("webp", "gif"):
        path = os.path.join(folder, "%s.%s" % (name, ext))
        try:
            shots[0].save(path, save_all=True, append_images=shots[1:], duration=duration, loop=0)
            paths.append(path)
        except (OSError, ValueError, KeyError) as error:
            print("preview %s skipped: %s" % (ext, error))
    return paths


def convert(args):
    preset = PRESETS[args.preset]
    cell = args.cell or preset["cell"]
    cols_in, rows_in = (int(n) for n in args.grid.lower().split("x"))
    frames = load_frames(args.input, (cols_in, rows_in))
    bg = parse_color(args.bg) if args.bg else detect_bg(frames)
    cols, rows = preset["grid"]
    count = args.frames or cols * rows
    side = int(math.ceil(math.sqrt(count)))
    cols, rows = side, int(math.ceil(count / side))
    chosen = [frames[i] for i in pick(frames, count, args.select)]
    keyed = process(chosen, bg, args.tolerance, args.crop_edges, args.outline, parse_color(args.outline_color))
    cells = layout(keyed, preset, cell)
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    for index, image in enumerate(cells):
        sheet.paste(image, ((index % cols) * cell, (index // cols) * cell))
    rel, clip = default_out(args.preset, args.id, args.mood)
    out = args.out or os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    sheet.save(out)
    fps = args.fps or preset["fps"]
    snippet = lua_snippet(clip, preset, args.out and os.path.basename(out) or rel, cols, rows, len(cells), fps)
    previews = save_previews(cells, fps, args.preview_dir or os.path.join(ROOT, "_research", "anim_previews"), clip)
    with open(os.path.join(os.path.dirname(previews[0]) if previews else os.path.dirname(out), clip + ".lua.txt"), "w",
              encoding="utf-8") as handle:
        handle.write("-- data/idle_anim.lua sheets\n" + snippet + "\n")
    print("bg #%02X%02X%02X | %d frames in -> %d out | %dx%d cells of %d px" % (bg + (len(frames), len(cells), cols, rows, cell)))
    print("sheet   %s (%dx%d)" % (out, sheet.width, sheet.height))
    for path in previews:
        print("preview %s" % path)
    print("lua     " + snippet.strip())
    return out, sheet, cells


def self_test():
    """합성 6x6 초록 시트(가운데 구멍 뚫린 몸 + 좌우로 흔들리는 머리카락) → guest 4x4 16프레임."""
    cell, frames = 96, []
    for index in range(36):
        tile = np.zeros((cell, cell, 3), dtype=np.float32)
        tile[...] = KEYS["green"]
        sway = int(round(4 * math.sin(index / 36 * math.tau)))
        tile[30:86, 28:68] = (150, 90, 60)                  # 몸
        tile[50:62, 42:54] = KEYS["green"]                  # 팔 사이에 갇힌 배경
        tile[14:30, 34 + sway:62 + sway] = (60, 40, 110)    # 머리카락 (프레임마다 흔들림)
        frames.append(tile)
    sheet = np.concatenate([np.concatenate(frames[r * 6:(r + 1) * 6], axis=1) for r in range(6)], axis=0)
    folder = tempfile.mkdtemp(prefix="sprite_pipe_")
    source = os.path.join(folder, "in.png")
    Image.fromarray(sheet.astype(np.uint8)).save(source)
    args = build_parser().parse_args([source, "--preset", "guest", "--id", "selftest", "--out", os.path.join(folder, "out.png"),
                                      "--preview-dir", folder, "--outline", "1"])
    out, result, cells = convert(args)
    pixels = np.asarray(result, dtype=np.float32)
    assert result.size == (1280, 1280), "4x4 sheet of 320 px cells, got %s" % (result.size,)
    assert len(cells) == 16, "16 frames"
    first = np.asarray(cells[0], dtype=np.float32)
    assert first[2, 2, 3] == 0 and first[2, -3, 3] == 0, "background corners are transparent"
    opaque = first[..., 3] > 200
    ys, xs = np.where(opaque)
    assert ys.max() >= 317, "portrait sits on the bottom edge (max y %d)" % ys.max()
    assert abs((xs.min() + xs.max()) / 2 - 160) <= 14, "horizontally centred"
    hole_y, hole_x = (ys.min() + ys.max()) // 2 + 20, 160
    assert first[hole_y, hole_x, 3] < 40, "enclosed background inside the figure is removed (alpha %d)" % first[hole_y, hole_x, 3]
    greenish = opaque & (first[..., 1] > first[..., 0] + 60) & (first[..., 1] > first[..., 2] + 60)
    assert not greenish.any(), "no green spill left on opaque pixels"
    lefts = [int(np.where(np.asarray(c)[40:60, :, 3].max(axis=0) > 200)[0].min()) for c in cells]
    assert max(lefts) - min(lefts) >= 4, "hair still moves between frames (cells are not re-centred one by one)"
    assert pixels[..., 3].max() == 255 and os.path.exists(os.path.join(folder, "guest_selftest_idle.gif")), "preview written"
    print("SELF-TEST OK")


def build_parser():
    parser = argparse.ArgumentParser(description="Chroma-key loop sheet/video -> transparent idle sheet for the game")
    parser.add_argument("input", nargs="?")
    parser.add_argument("--preset", choices=sorted(PRESETS), default="hero")
    parser.add_argument("--id", default="goblin", help="monster art id / guest id (monster · guest presets)")
    parser.add_argument("--mood", default="", help="elina mood variant (present · thanks)")
    parser.add_argument("--grid", default="6x6", help="input sheet grid COLSxROWS")
    parser.add_argument("--frames", type=int, default=0, help="output frame count (36 = 6x6, 16 = 4x4)")
    parser.add_argument("--select", choices=("even", "motion"), default="even")
    parser.add_argument("--cell", type=int, default=0, help="output cell px (hero/monster 256|192, elina/guest 320|256)")
    parser.add_argument("--fps", type=int, default=0)
    parser.add_argument("--bg", default="", help="#RRGGBB or green|magenta|blue (default: detect from the border)")
    parser.add_argument("--tolerance", type=float, default=110.0, help="RGB distance treated as background")
    parser.add_argument("--crop-edges", type=int, default=1, dest="crop_edges")
    parser.add_argument("--outline", type=int, default=0)
    parser.add_argument("--outline-color", default="#120E0B", dest="outline_color")
    parser.add_argument("--out", default="")
    parser.add_argument("--preview-dir", default="", dest="preview_dir")
    parser.add_argument("--self-test", action="store_true", dest="self_test")
    return parser


def main():
    args = build_parser().parse_args()
    if args.self_test:
        self_test()
        return
    if not args.input:
        raise SystemExit("input sheet or video is required (or --self-test)")
    convert(args)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    main()
