# assets/sfx_custom — replacement sounds

Put `<sound name>.ogg` (or `.wav`) here to replace a built-in sound, e.g. `forge_strike.ogg`.
Names are the keys of `sfx` / `loops` in `data/audio.lua` (52 sounds). A replacement loads before the default
`assets/sfx/` / `assets/bgm/` file; if it fails to load, the default is used.
Some sounds exist only here (their `file` in `data/audio.lua` points into this folder — the weapon shot sounds
`shoot_blade` · `shoot_thrust` · `shoot_bow` · `shoot_gun` · `shoot_spell` · `shoot_blunt` and `blind_buy_multi_defect`).
Do not delete them: if one is missing the game falls back silently (`shoot_bullet` / `shoot_laser` · `uv_defect_reveal`).

Most one-shot sounds here are ElevenLabs Sound Effects v3 takes, processed by `tools/process_eleven_sfx.py` (prompts
are listed in that script). The other takes of each sound are the [C]~[F] drafts in the --tune SFX tab (C = the file
installed here); [기본으로] deletes the replacement and goes back to the built-in `assets/sfx/` sound. Seven sounds were
rolled back to the built-in ones on 2026-12-03 (`coin_tally`, `shop_door_bell`, `coin_buy`, `uv_defect_reveal`,
`uv_hum`, `scrub`, `seal_stamp` — the script's KEEP_BUILTIN, their ElevenLabs takes stay as drafts).
`kill_<monster id>.ogg` / `hit_<monster id>.ogg` (21 monster kill and 21 hit sounds) exist only here: without a kill
sound a kill makes no sound of its own, without a hit sound the old shared `monster_hit` plays.
`night_bgm.ogg` is an ElevenLabs Music loop made by `tools/process_eleven_music.py` (replaces `assets/bgm/night_bgm.wav`).

Reload without restarting: `love . --tune` → F9 → [효과음] → [오디오 파일 다시 읽기].
Per-sound volume and jitter can be tuned in the same tab; jitter ranges per category are in `data/audio.lua` (`categories`).
This README is not shipped (the Windows build skips `*.md`).
