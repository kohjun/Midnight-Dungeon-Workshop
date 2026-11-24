# assets/sfx_custom — replacement sounds

Put `<sound name>.ogg` (or `.wav`) here to replace a built-in sound, e.g. `forge_strike.ogg`.
Names are the keys of `sfx` / `loops` in `data/audio.lua` (44 sounds). A replacement loads before the default
`assets/sfx/` / `assets/bgm/` file; if it fails to load, the default is used.

Reload without restarting: `love . --tune` → F9 → [효과음] → [오디오 파일 다시 읽기].
Per-sound volume and jitter can be tuned in the same tab; jitter ranges per category are in `data/audio.lua` (`categories`).
This README is not shipped (the Windows build skips `*.md`).
