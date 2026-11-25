# assets/ui — 9-slice UI skin

Drop PNGs with these exact names here. The game picks them up at start (or `[스킨 다시 읽기]` in `love . --tune`).
Missing files fall back to the built-in code drawing, so an empty folder looks exactly like the default game.

| File | Used by | Default insets L/R/T/B (source px) |
|---|---|---|
| `panel_frame.png` | panels, modals, result boxes (`Frame.panel`), portal HUD panels | 24 / 24 / 24 / 24 |
| `tooltip_frame.png` | tooltip boxes (dark plate, light text) | 16 / 16 / 16 / 16 |
| `parchment_card.png` | contract cards (light vellum, dark ink text) | 18 / 18 / 18 / 18 |
| `btn_normal.png` `btn_hover.png` `btn_pressed.png` `btn_disabled.png` | buttons (missing states use `btn_normal`) | 12 / 12 / 12 / 12 |
| `slot_frame.png` | showcase / gear / rack slots, inset wells, portal skill slots | 10 / 10 / 10 / 10 |
| `bar_frame.png` `bar_fill.png` | progress bars, dawn bar (horizontal 3-slice) | 8 / 8 / 0 / 0 · 6 / 6 / 0 / 0 |
| `divider.png` | tooltip section dividers (horizontal 3-slice) | 12 / 12 / 0 / 0 |

Corners keep their size, edges stretch along one axis, the centre stretches both ways.
Buttons, bar fill and divider are tinted by the game (button style color, bar color, divider color) - draw them light grey.
Skin art is hand-made (no generated drafts). In `love . --tune` the UI tab shows which slots were found, tunes the insets
and flips between the image skin and the code fallback.
Insets and scale live in `data/ui_skin.lua`; tune them live in the `--tune` UI tab and save to `data/tune_overrides.lua`.
This README is not shipped (the Windows build skips `*.md`).
