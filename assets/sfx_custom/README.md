# assets/sfx_custom — replacement sounds

Put `<sound name>.ogg` (or `.wav`) here to replace a built-in sound, e.g. `forge_strike.ogg`.
Names are the keys of `sfx` / `loops` in `data/audio.lua` (52 sounds). A replacement loads before the default
`assets/sfx/` / `assets/bgm/` file; if it fails to load, the default is used.
Some sounds exist only here (their `file` in `data/audio.lua` points into this folder — the weapon shot sounds
`shoot_blade` · `shoot_thrust` · `shoot_bow` · `shoot_gun` · `shoot_spell` · `shoot_blunt` and `blind_buy_multi_defect`).
Do not delete them: if one is missing the game falls back silently (`shoot_bullet` / `shoot_laser` · `uv_defect_reveal`).

Reload without restarting: `love . --tune` → F9 → [효과음] → [오디오 파일 다시 읽기].
Per-sound volume and jitter can be tuned in the same tab; jitter ranges per category are in `data/audio.lua` (`categories`).
This README is not shipped (the Windows build skips `*.md`).
