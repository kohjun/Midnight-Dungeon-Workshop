"""tools/eleven_sheet.py
Review sheets for tools/process_eleven_sfx.py: one row per sound, one cell per take (rank order, the installed take
first with a gold frame) - waveform on top, log spectrogram (0-11 kHz) below, same time scale across a row.
Pages of 10 rows: <dir>/eleven_sheet_<n>.png. Needs numpy + Pillow.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

CELL_W, WAVE_H, SPEC_H, LABEL_W, ROWS = 300, 34, 56, 170, 10
ROW_H = WAVE_H + SPEC_H + 18


def spectrogram(x, rate, width, height, seconds):
    n_fft, hop = 1024, 256
    if len(x) < n_fft:
        x = np.pad(x, (0, n_fft - len(x)))
    frames = 1 + (len(x) - n_fft) // hop
    window = np.hanning(n_fft)
    spec = np.abs(np.fft.rfft(np.stack([x[i * hop:i * hop + n_fft] * window for i in range(frames)]), axis=1))
    spec = spec[:, : int(n_fft / 2 * 11000 / (rate / 2))]
    db = 20 * np.log10(spec + 1e-9)
    db = np.clip((db - (db.max() - 70)) / 70, 0, 1)
    used = max(1, int(width * min(1.0, len(x) / rate / seconds)))
    img = Image.fromarray((db.T[::-1] * 255).astype(np.uint8)).resize((used, height))
    canvas = Image.new("L", (width, height), 0)
    canvas.paste(img, (0, 0))
    return colorize(canvas)


def colorize(gray):
    a = np.asarray(gray).astype(np.float64) / 255
    rgb = np.stack([np.clip(a * 1.6, 0, 1), np.clip(a * 1.2 - 0.25, 0, 1), np.clip(0.35 * a + (a > 0.85) * 0.6, 0, 1)], -1)
    return Image.fromarray((rgb * 255).astype(np.uint8))


def waveform(draw, x, x0, y0, width, height, rate, seconds):
    mid = y0 + height / 2
    span = max(1, len(x))
    used = max(1, int(width * min(1.0, len(x) / rate / seconds)))
    for px in range(used):
        a, b = px * span // used, max(px * span // used + 1, (px + 1) * span // used)
        chunk = x[a:b]
        lo, hi = float(chunk.min()), float(chunk.max())
        draw.line([(x0 + px, mid - hi * height / 2), (x0 + px, mid - lo * height / 2)], fill=(214, 196, 150))


def write_sheets(directory, rows, rate):
    os.makedirs(directory, exist_ok=True)
    font = ImageFont.load_default()
    for page in range(0, len(rows), ROWS):
        chunk = rows[page:page + ROWS]
        img = Image.new("RGB", (LABEL_W + CELL_W * 4 + 10, ROW_H * len(chunk) + 6), (18, 16, 20))
        draw = ImageDraw.Draw(img)
        for r, (name, ranked) in enumerate(chunk):
            y = 4 + r * ROW_H
            seconds = max(len(t[3]) for t in ranked) / rate
            draw.text((6, y + 4), name, fill=(233, 222, 201), font=font)
            draw.text((6, y + 20), "%.2fs" % seconds, fill=(157, 145, 126), font=font)
            for c, take in enumerate(ranked[:4]):
                x0 = LABEL_W + c * CELL_W
                if c == 0:
                    draw.rectangle([x0 - 2, y - 2, x0 + CELL_W - 6, y + ROW_H - 4], outline=(217, 164, 65), width=2)
                waveform(draw, take[3], x0, y, CELL_W - 10, WAVE_H, rate, seconds)
                img.paste(spectrogram(take[3], rate, CELL_W - 10, SPEC_H, seconds), (x0, y + WAVE_H))
                label = "%d %s p%.2f %s" % (c + 1, take[1][:6], take[0], ",".join(take[4]))
                draw.text((x0, y + WAVE_H + SPEC_H + 2), label, fill=(233, 222, 201), font=font)
        img.save(os.path.join(directory, "eleven_sheet_%d.png" % (page // ROWS + 1)))
