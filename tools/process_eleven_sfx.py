"""tools/process_eleven_sfx.py
ElevenLabs Sound Effects v3 takes -> game replacement sounds (assets/sfx_custom) + --tune drafts (tools/sfx_drafts/c..f).

    python tools/process_eleven_sfx.py <manifest.tsv> [<manifest.tsv> ...] [--sheet <dir>] [--pick name=ID ...] [--only a,b] [--dry-run]

manifest.tsv : sound<TAB>generation_id<TAB>duration<TAB>mp3 path   (one line per downloaded take — the takes of
               2026-12-02 are in _raw_packs/sfx/elevenlabs/manifest.tsv, the monster kill / hit sounds of 2026-12-03 in
               manifest_kill.tsv / manifest_hit.tsv - all kept out of git and the build;
               current install = --pick seal_stamp=iSko0p; KEEP_BUILTIN sounds get drafts only)
--sheet      : also write review sheets (waveform + spectrogram per take, picked take marked) as PNG pages there
--pick       : override the automatic choice for a sound (ID = generation id or its first letters, as printed)

Per take: decode (ffmpeg, mono 44.1 kHz) -> trim leading silence (-40 dB) and the tail (-50 dB) -> cap at the sound's
max length with a fade-out -> loudness-match the sound it replaces (assets/sfx/<name>.wav, so the
volumes tuned in data/audio.lua keep their balance; loudness = RMS of the loudest 100 ms) with a -1 dBFS peak ceiling - a look-ahead limiter may shave up
to LIMIT_DB off sharp transients to get there (natural takes have far higher crest factors than the synthesized
originals). Loops keep their length and get a
50 ms seam crossfade. Takes are ranked by a heuristic (attack, number of separate hits, cut-off tail, clipping);
rank 1 becomes assets/sfx_custom/<name>.ogg (Vorbis q5) and ranks 1..4 become the [C] [D] [E] [F] drafts in the
--tune SFX tab so a human can audition and swap (C = the installed take). Needs numpy (+ Pillow for --sheet) and
ffmpeg on PATH. PROMPTS records what was generated (prompt, duration_seconds; prompt_influence 0.55, loop for loops).
"""
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 44100
CUSTOM = os.path.join(ROOT, "assets", "sfx_custom")
DRAFTS = os.path.join(ROOT, "tools", "sfx_drafts")
DRAFT_IDS = ("c", "d", "e", "f")
PEAK_CEILING = 10 ** (-1.0 / 20)
LIMIT_DB = 6.0
# 사람이 들어 보고 기본 합성음으로 되돌린 소리 (2026-12-03) — ogg 를 깔지 않고 [C]~[F] 시안만 남긴다
KEEP_BUILTIN = {"coin_tally", "shop_door_bell", "coin_buy", "uv_defect_reveal", "uv_hum", "scrub", "seal_stamp"}

# name: (kind, max seconds, expected separate hits or None, prompt, requested duration)
#   kind: hit = should start on a transient · swell = may build up · any = no attack rule · loop = seamless loop
PROMPTS = {
    "ui_click": ("hit", 0.15, 1, "Single short crisp click of a small brass button on an iron panel, dry, close-mic", 0.5),
    "flaw_found": ("hit", 0.9, None, "Small brass click followed by a soft clear glass chime, short appraisal ping", 0.8),
    "coin_buy": ("hit", 0.8, None, "Small handful of gold coins dropped onto a wooden counter, short bright jingle", 0.7),
    "forge_charge": ("swell", 1.0, None, "Rising magical energy charge-up hum with crackling embers, building tension", 1.0),
    "forge_success": ("hit", 1.4, None, "Bright ringing anvil hit followed by a short triumphant magical chime, success sting", 1.2),
    "forge_fail": ("hit", 1.1, None, "Dull failed hammer strike on metal, low clank with a descending fizzle of dying sparks", 1.0),
    "forge_heat": ("any", 0.7, None, "Short whoosh of forge bellows flaring the fire, roaring flame burst", 0.6),
    "forge_overclock_ok": ("hit", 2.0, None, "Massive anvil strike with a long bright magical golden ringing shimmer", 1.8),
    "forge_shatter": ("hit", 1.5, None, "Metal blade shattering into pieces, harsh crack and scattering metal shards", 1.4),
    "forge_strike": ("hit", 0.8, 1, "Heavy blacksmith hammer striking a hot iron anvil, single sharp metallic clang with a short ring, close-mic", 0.8),
    "forge_breakthrough": ("hit", 2.2, None, "Powerful magical breakthrough, deep impact boom swelling into a bright ascending shimmer", 2.0),
    "forge_crack": ("hit", 0.7, 1, "Sharp crack of cooling iron splitting, brittle metallic snap", 0.6),
    "resonance_burst": ("hit", 2.0, None, "Huge arcane energy burst, deep whoomp with shimmering crystalline resonance swelling outward", 1.8),
    "uv_defect_reveal": ("hit", 0.8, None, "Ominous magical reveal sting, dissonant glassy zap with a low hiss", 0.7),
    "coin_tally": ("any", 1.1, None, "Quick series of small gold coins clinking as they are counted and stacked on wood", 1.0),
    "shop_door_bell": ("any", 1.5, None, "Small brass bell above a shop door jingling as the door opens", 1.4),
    "guest_footsteps_out": ("any", 1.7, 4, "Leather boots walking away on old wooden floorboards, four footsteps fading out", 1.6),
    # 첫 프롬프트("Two quick low warning chimes from a small iron bell")는 한 번 길게 울리는 종이라 다시 만들었다 (influence 0.6)
    "supply_low": ("hit", 0.9, 2, "Two short dull metallic warning beeps in quick succession, low pitch, muted alarm", 0.8),
    "forge_dud": ("hit", 0.6, 1, "Dull heavy thud of metal hitting metal, muted clunk with no ring", 0.5),
    "midboss_horn": ("swell", 2.2, None, "Deep ominous war horn blast echoing in the distance", 2.0),
    "overclock_on": ("hit", 1.1, None, "Heavy iron lever pulled down with a clunk, then a surging electric hum", 1.0),
    "intro_thunder": ("hit", 3.0, None, "Close thunder crack with a deep rolling rumble, violent magical storm", 3.0),
    "seal_stamp": ("hit", 0.6, 1, "Wax seal stamp pressed firmly onto thick parchment on a wooden desk, soft solid thump", 0.6),
    "iris_brass": ("any", 0.9, None, "Brass mechanical iris shutter closing, quick metallic ratcheting slide", 0.8),
    "shutter_slam": ("hit", 1.4, None, "Heavy wooden shop shutter with iron bands slamming down shut, loud bang with a short rattle", 1.3),
    "bolt_unlock": ("any", 1.0, None, "Heavy iron door bolt sliding open with a solid clunk", 0.9),
    "title_thunder": ("any", 3.6, None, "Distant thunder rumbling across the sky at night, long low roll", 3.5),
    "sign_creak": ("any", 0.7, None, "Old wooden hanging sign creaking once on rusty iron chains", 0.6),
    "seal_clue_found": ("hit", 1.4, None, "Delicate silver bell chime with a faint magical shimmer, discovery", 1.3),
    "master_toll": ("hit", 3.0, 1, "Single deep cathedral bell toll, ominous, long resonant decay", 3.0),
    "aegis_break": ("hit", 1.3, None, "Magical barrier shattering like a giant pane of glass, powerful crystalline explosion", 1.2),
    "chain_burst": ("hit", 1.1, None, "Punchy explosive burst of gold coins scattering with bright jingling sparkle", 1.0),
    "absorb_pull": ("swell", 0.9, None, "Magical suction whoosh, swirling energy being pulled inward, rising", 0.8),
    "absorb_land": ("hit", 0.6, 1, "Soft magical metallic thump as energy is absorbed into a blade, short shimmering ring", 0.5),
    "grade_reveal_rare": ("hit", 1.1, 2, "Bright magical two-note chime rising upward, clear and sparkly", 1.0),
    "grade_reveal_unique": ("any", 1.6, None, "Magical ascending harp arpeggio with sparkling chimes, treasure reveal", 1.5),
    "grade_reveal_legendary": ("hit", 2.6, None, "Legendary treasure reveal, deep low impact swelling into a golden shimmering choir chord", 2.5),
    "uv_hum": ("loop", 3.0, None, "Steady low magical electric hum of a glowing lens, continuous, smooth", 3.0),
    "scrub": ("loop", 3.0, None, "Stiff bristle brush scrubbing wet metal, continuous rhythmic back and forth scrubbing", 3.0),
    # 몬스터 처치음 (2026-12-03 — 몬스터 종류마다 하나, 많이 쓰러져도 겹치지 않게 짧게): 웨이브 9종 · 중간 보스 4 · 대보스 4 · 분기 군주 4
    "kill_slime": ("hit", 0.3, None, "Short wet gelatinous splat as a small slime bursts, quick gooey squelch, dry close-mic", 0.5),
    "kill_goblin": ("hit", 0.35, None, "Short high-pitched goblin death squeal cut off by a small body thud, quick and dry", 0.5),
    "kill_ogre": ("hit", 0.45, None, "Short deep ogre death grunt with a heavy body thud on stone, quick, dry", 0.6),
    "kill_shield_bearer": ("hit", 0.45, None, "Short clang of a heavy iron shield dropping onto stone with a brief armor rattle", 0.6),
    "kill_shadow_assassin": ("any", 0.35, None, "Short dark whispery hiss as a shadow creature dissolves into smoke, quick airy whoosh", 0.5),
    "kill_skeleton": ("hit", 0.4, None, "Short dry clatter of a skeleton's bones collapsing onto stone, quick", 0.5),
    "kill_mid_rusher": ("hit", 0.4, None, "Short demonic hound yelp ending in a crackling magical fizz, quick", 0.5),
    "kill_mid_tank": ("hit", 0.45, None, "Short heavy crack of obsidian rock armor shattering into chunks, deep and dry", 0.6),
    "kill_mid_artillery": ("hit", 0.4, None, "Short arcane energy implosion with a glassy crack and fizzle, quick magical pop", 0.5),
    "kill_mid_vanguard": ("any", 0.8, None, "Armored warrior collapsing, steel plates crashing onto stone with a final low groan", 1.0),
    "kill_mid_raider": ("any", 0.8, None, "Goblin chieftain death screech followed by a handful of coins spilling onto stone", 1.0),
    "kill_mid_hexer": ("any", 0.8, None, "Plague shaman death, a guttural wheeze with a bubbling toxic hiss and rattling bone charms", 1.0),
    "kill_mid_stalker": ("any", 0.8, None, "Shadow stalker vanishing, a sharp reversed whoosh and ghostly rasp sucked into a magical rift", 1.0),
    "kill_gatekeeper_golem": ("any", 1.3, None, "Stone golem crumbling apart, deep rock cracks and boulders collapsing with a low rumble", 1.5),
    "kill_greed_raider": ("any", 1.3, None, "Greedy goblin boss death cry followed by a burst of gold coins scattering across stone", 1.5),
    "kill_abyss_necromancer": ("any", 1.3, None, "Necromancer death, a ghostly wail swallowed by a dark magical implosion and clattering bones", 1.5),
    "kill_rift_lord": ("any", 1.3, None, "Dimensional rift lord defeated, a warping tear collapsing inward with a heavy sub-bass boom", 1.5),
    "kill_thorn_queen": ("any", 1.3, None, "Thorn queen death, thick vines snapping and dry wood splintering with a fading creature hiss", 1.5),
    "kill_forge_colossus": ("any", 1.3, None, "Molten forge giant collapsing, hissing steam, cracking hot metal and a heavy iron crash", 1.5),
    "kill_harvester": ("any", 1.3, None, "Soul harvester death, many ghostly whispers rushing away and a scythe clanging onto stone", 1.5),
    "kill_abyss_king": ("any", 1.3, None, "Abyss king defeated, a deep demonic roar cut short by a massive dark energy implosion and rumble", 1.5),
    # 몬스터 피격음 (2026-12-03 — 몬스터 종류마다 재질에 맞춰, 쉴 새 없이 울리니 처치음보다 더 짧게)
    "hit_slime": ("hit", 0.15, 1, "Single short wet squishy slap on a jelly blob, tiny gooey plop, dry close-mic", 0.5),
    "hit_goblin": ("hit", 0.18, 1, "Single short thwack on a small leathery creature with a tiny grunt, quick, dry close-mic", 0.5),
    "hit_ogre": ("hit", 0.2, 1, "Single short heavy meaty punch on a huge thick-skinned body, deep fleshy thud, dry close-mic", 0.5),
    "hit_shield_bearer": ("hit", 0.2, 1, "Single short sword strike on a heavy iron shield, sharp metallic clank, dry close-mic", 0.5),
    "hit_shadow_assassin": ("hit", 0.18, 1, "Single short muffled hit on dark cloth with a faint shadowy whoosh, quick, dry close-mic", 0.5),
    "hit_skeleton": ("hit", 0.15, 1, "Single short hollow bone clack, a strike on a dry skeleton, quick, dry close-mic", 0.5),
    "hit_mid_rusher": ("hit", 0.18, 1, "Single short hit on a demonic hound's hide with a tiny crackle of magic, quick, dry close-mic", 0.5),
    "hit_mid_tank": ("hit", 0.2, 1, "Single short strike chipping hard obsidian rock armor, glassy stone crack, dry close-mic", 0.5),
    "hit_mid_artillery": ("hit", 0.18, 1, "Single short hit on a crackling arcane ward, quick magical zap, dry close-mic", 0.5),
    "hit_mid_vanguard": ("hit", 0.22, 1, "Single short blow on thick steel plate armor, heavy dull clang, dry close-mic", 0.5),
    "hit_mid_raider": ("hit", 0.22, 1, "Single short punch on leather armor with a small jingle of coins, quick, dry close-mic", 0.5),
    "hit_mid_hexer": ("hit", 0.22, 1, "Single short hit on a robed shaman, rattling bone charms and a wet toxic hiss, quick, dry", 0.5),
    "hit_mid_stalker": ("hit", 0.22, 1, "Single short slash through a shadow creature, airy ghostly whoosh impact, quick, dry", 0.5),
    "hit_gatekeeper_golem": ("hit", 0.28, 1, "Single short heavy strike on a stone golem, solid rock knock with a few falling pebbles, dry", 0.5),
    "hit_greed_raider": ("hit", 0.28, 1, "Single short heavy thump on a fat creature carrying a sack of gold coins that rattle, dry", 0.5),
    "hit_abyss_necromancer": ("hit", 0.28, 1, "Single short hit on a dark magic barrier, hollow bone knock with a brief ghostly hum, dry", 0.5),
    "hit_rift_lord": ("hit", 0.28, 1, "Single short strike on a dimensional rift creature, warped distorted thump with a glassy shimmer", 0.5),
    "hit_thorn_queen": ("hit", 0.28, 1, "Single short strike on thick thorny vines and bark, woody crack, dry close-mic", 0.5),
    "hit_forge_colossus": ("hit", 0.28, 1, "Single short strike on hot molten iron armor, ringing clang with a quick steam hiss", 0.5),
    "hit_harvester": ("hit", 0.28, 1, "Single short hit on a ghostly reaper, hollow bone knock with a brief whispering echo", 0.5),
    "hit_abyss_king": ("hit", 0.28, 1, "Single short heavy blow on dark abyssal armor, deep metallic thud with a low demonic rumble", 0.5),
    # 인트로 시네마틱 (2026-12-04 — 영상은 소리가 없고 data/cinematics.lua 의 큐 시각에 재생한다)
    "portal_open": ("swell", 3.0, None, "A magical rift portal tearing open in a rock cliff during a storm: deep stone crack, a rising reversed whoosh that swells into a swirling low purple energy roar with crackling arcane sparks, dark fantasy, no music, no voices", 3.0),
    "barrier_rise": ("swell", 2.5, None, "A golden magical barrier dome rising from the ground: shimmering rising chime glissando, a warm resonant hum that locks into place with a soft crystalline ring, guild ward spell, dark fantasy, no music, no voices", 2.48),
    "parchment_unroll": ("any", 1.6, None, "An old thick parchment scroll being unrolled and laid flat on a wooden desk: dry paper rustle and crinkle, a soft wooden rod rolling, close and quiet, no music, no voices", 1.6),
    "quill_scratch": ("any", 3.5, None, "A feather quill pen writing quickly on rough parchment, scratchy ink strokes and a few short pauses, close and intimate, candlelit study, no music, no voices", 3.48),
}
# 기본 합성음이 없는 새 소리의 크기 기준 (짧은 처치음 = 피격음 · 우두머리 처치음 = 강화 파쇄음)
REFERENCE = {name: ("monster_hit" if spec[1] < 0.6 else "forge_shatter") for name, spec in PROMPTS.items()
             if name.startswith("kill_") or name.startswith("hit_")}
REFERENCE.update(portal_open="aegis_break", barrier_rise="forge_charge", parchment_unroll="iris_brass", quill_scratch="sign_creak")


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def envelope_db(x, hop=441):
    n = max(1, len(x) // hop)
    frames = x[: n * hop].reshape(n, hop) if len(x) >= hop else x.reshape(1, -1)
    rms = np.sqrt(np.mean(frames ** 2, axis=1)) + 1e-12
    return 20 * np.log10(rms / max(1e-12, float(np.max(rms))))


def loudness(x, window=0.1):
    # 가장 큰 100 ms 구간의 RMS (순간 라우드니스) — 타격음 · 지속음 모두 "얼마나 크게 들리나"에 가깝다
    w = int(RATE * window)
    if len(x) <= w:
        return float(np.sqrt(np.mean(x ** 2))) + 1e-12
    power = np.convolve(x ** 2, np.ones(w) / w, mode="valid")
    return float(np.sqrt(np.max(power))) + 1e-12


def reference_rms(name):
    for folder, ext in (("sfx", "wav"), ("bgm", "wav")):
        path = os.path.join(ROOT, "assets", folder, name + "." + ext)
        if os.path.exists(path):
            return loudness(decode(path))
    return None


def trim(x, max_len, loop):
    if loop:
        n = int(RATE * 0.05)
        out = x[:-n].copy()
        ramp = np.linspace(0.0, 1.0, n)
        out[:n] = x[:n] * ramp + x[-n:] * (1.0 - ramp)
        return out, False
    peak = max(1e-9, float(np.max(np.abs(x))))
    loud = np.nonzero(np.abs(x) > peak * 10 ** (-40 / 20))[0]
    start = max(0, int(loud[0]) - int(RATE * 0.002)) if len(loud) else 0
    env = envelope_db(x[start:])
    alive = np.nonzero(env > -50)[0]
    end = start + (int(alive[-1]) + 1) * 441 if len(alive) else len(x)
    capped = end - start > int(max_len * RATE)
    end = min(end, start + int(max_len * RATE), len(x))
    out = x[start:end].copy()
    fade_in = min(len(out) // 8, int(RATE * 0.002))
    if fade_in > 0:
        out[:fade_in] *= np.linspace(0.0, 1.0, fade_in)
    fade_out = min(len(out) // 3, int(RATE * (0.12 if capped else 0.04)))
    if fade_out > 0:
        out[-fade_out:] *= np.linspace(1.0, 0.0, fade_out) ** 1.5
    return out, capped


def from_main_hit(x):
    # 피격음(hit_*): 가장 큰 타격의 시작(10 ms 창 에너지가 최대의 −6 dB 를 처음 넘는 곳) 20 ms 앞에서 자른다 — 0.2초 남짓으로
    # 자르는데 타격이 소리 가운데에 있으면 앞의 잡음만 남기 때문이다
    env = envelope_db(x)
    first = int(np.argmax(env > -6))
    return x[max(0, first * 441 - int(RATE * 0.02)):]


def onsets(env):
    count, low = 0, True
    for value in env:
        if low and value > -10:
            count, low = count + 1, False
        elif value < -24:
            low = True
    return count


def score(raw, out, kind, events):
    penalty, notes = 0.0, []
    if float(np.max(np.abs(raw))) < 0.03:
        return 99.0, ["silent"]
    clip = float(np.mean(np.abs(raw) > 0.985))
    if clip > 0.0005:
        penalty += min(2.0, clip * 400)
        notes.append("clip")
    env = envelope_db(out)
    if kind == "loop":
        penalty += float(np.std(env)) / 6.0
        return penalty, notes
    attack = int(np.argmax(env > -6)) * 0.01
    if kind == "hit" and attack > 0.03:
        penalty += min(2.0, (attack - 0.03) * 8)
        notes.append("slow %.2fs" % attack)
    hits = onsets(env)
    if events is not None and hits != events:
        penalty += 0.4 * abs(hits - events)
        notes.append("%d hits" % hits)
    tail = envelope_db(raw)[-3:]
    if len(tail) and float(np.max(tail)) > -15:
        penalty += 0.6
        notes.append("cut tail")
    return penalty, notes


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = np.clip(x * 32767.0, -32767, 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


def write_ogg(path, x):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", path], input=x.astype("<f4").tobytes(), check=True)


def limit(y):
    # look-ahead peak limiter: gain reduction reaches the peak 1.5 ms early, recovers over ~60 ms
    need = np.minimum(1.0, PEAK_CEILING / np.maximum(np.abs(y), 1e-9))
    ahead = int(RATE * 0.0015)
    padded = np.concatenate([need, np.ones(ahead)])
    need = np.lib.stride_tricks.sliding_window_view(padded, ahead + 1).min(axis=1)
    alpha, env, out = 1.0 / (RATE * 0.06), 1.0, np.empty_like(need)
    for i, target in enumerate(need):
        env = target if target < env else env + (1.0 - env) * alpha
        out[i] = min(env, 1.0)
    return np.clip(y * out, -PEAK_CEILING, PEAK_CEILING)


def level(x, reference):
    # 대체할 기본 소리와 같은 크기(가장 큰 100 ms 의 RMS) — 피크가 -1 dBFS 를 넘으면 리미터로 최대 LIMIT_DB 까지만 눌러 맞춘다
    peak = max(1e-9, float(np.max(np.abs(x))))
    want = (reference / loudness(x)) if reference else (10 ** (-3 / 20)) / peak
    y = x * min(want, PEAK_CEILING / peak * 10 ** (LIMIT_DB / 20))
    return limit(y) if float(np.max(np.abs(y))) > PEAK_CEILING else y


def main(argv):
    if not argv or argv[0].startswith("--"):
        print(__doc__)
        return 1
    manifests, sheet_dir, picks, only, dry = [], None, {}, None, False
    i = 0
    while i < len(argv):
        if not argv[i].startswith("--"):
            manifests, i = manifests + [argv[i]], i + 1
        elif argv[i] == "--sheet":
            sheet_dir, i = argv[i + 1], i + 2
        elif argv[i] == "--pick":
            name, rank = argv[i + 1].split("=")
            picks[name], i = rank, i + 2
        elif argv[i] == "--only":
            only, i = set(argv[i + 1].split(",")), i + 2
        elif argv[i] == "--dry-run":
            dry, i = True, i + 1
        else:
            raise SystemExit("unknown argument " + argv[i])
    takes = {}
    for manifest in manifests:
        with open(manifest, encoding="utf-8") as f:
            for line in f:
                parts = line.rstrip("\n").split("\t")
                if len(parts) >= 4 and parts[0] in PROMPTS:
                    takes.setdefault(parts[0], []).append((parts[1], parts[3]))
    rows, report = [], []
    for name in PROMPTS:
        if name not in takes or (only and name not in only):
            continue
        kind, max_len, events = PROMPTS[name][0], PROMPTS[name][1], PROMPTS[name][2]
        reference = reference_rms(REFERENCE.get(name, name))
        ranked = []
        for gen_id, path in sorted(takes[name]):
            raw = decode(path)
            if name.startswith("hit_"):
                raw = from_main_hit(raw)
            out, _ = trim(raw, max_len, kind == "loop")
            penalty, notes = score(raw, out, kind, events)
            leveled = level(out, reference)
            short = 20 * np.log10(reference / loudness(leveled)) if reference else 0.0
            if short > 2.0 and penalty < 99:          # 리미터로도 원래 크기에 못 미치는 뾰족한 테이크
                penalty += (short - 2.0) * 0.15
                notes.append("quiet -%.0fdB" % short)
            ranked.append((penalty, gen_id, raw, leveled, notes))
        ranked.sort(key=lambda t: t[0])
        if name in picks:
            pick = [k for k, t in enumerate(ranked) if t[1].startswith(picks[name])]
            if len(pick) != 1:
                raise SystemExit("--pick %s=%s matches %d takes" % (name, picks[name], len(pick)))
            ranked.insert(0, ranked.pop(pick[0]))
        best = ranked[0][3]
        peak_db = 20 * np.log10(max(1e-9, float(np.max(np.abs(best)))))
        report.append((name, len(best) / RATE, peak_db, ranked))
        rows.append((name, ranked))
        if dry:
            continue
        if name not in KEEP_BUILTIN:
            write_ogg(os.path.join(CUSTOM, name + ".ogg"), best)
        if kind != "loop":
            for draft, take in zip(DRAFT_IDS, [t for t in ranked if t[0] < 99]):   # 무음 테이크는 시안에서 뺀다
                write_wav(os.path.join(DRAFTS, draft, name + ".wav"), take[3])
    for name, seconds, peak_db, ranked in report:
        cells = " | ".join("%s %.2f %s" % (t[1][:6], t[0], ",".join(t[4])) for t in ranked)
        print("%-24s %5.2fs %6.1f dB  %s" % (name, seconds, peak_db, cells))
    if sheet_dir:
        from eleven_sheet import write_sheets
        write_sheets(sheet_dir, rows, RATE)
    return 0


if __name__ == "__main__":
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    sys.exit(main(sys.argv[1:]))
