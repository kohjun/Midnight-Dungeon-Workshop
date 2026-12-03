-- data/ui_art.lua
-- 사람이 그려 넣는 HUD · 도구 원화의 받을 자리 (ui/UiArt). 로직 없음.
-- 파일이 없으면(또는 --missing-assets) 부른 쪽이 지금의 코드 그림을 그대로 그린다. 규격 · 시트 배치는 _research/hud_tools_art_spec.md,
-- 시트 분리는 python tools/process_ink_ui_art.py --hud-icons <시트> --hud-frames <시트>.
--   file  : dir 안의 PNG
--   nine  : 9-슬라이스 여백(원본 픽셀) + scale — 없으면 한 장 그림(비율 유지)
--   fit   : 한 장 그림의 크기 = 기준 변 × fit (자물쇠 = 칸 변 · 도구 아이콘 = 타일 아이콘 칸)
-- 브러시 커서의 닿는 점(hot_x · hot_y)과 크기는 data/art.lua 의 brush_cursor.

return {
    dir = "assets/ui",
    order = { "hud_chip", "hud_clock", "grid_lock", "tool_uv", "tool_brush", "brush_cursor", "lever_off", "lever_on" },
    items = {
        -- 상단 HUD 상태 칩(방벽 · 결계 유지비 · 골드/연마석) 틀 — 어두운 판, 경고 테두리 색 선은 코드가 그 위에 긋는다
        hud_chip = { file = "hud/chip_frame.png", nine = { left = 44, right = 44, top = 38, bottom = 38, scale = 0.5 } },
        -- 정중앙 시계 판 — 판과 테두리만 (달력 · 일수 · 해/달 · 낮/밤 색 선은 코드)
        hud_clock = { file = "hud/clock_plate.png", nine = { left = 76, right = 76, top = 60, bottom = 56, scale = 0.5 } },
        grid_lock = { file = "tools/grid_lock.png", fit = 0.46 },           -- 진열장 봉인 칸 자물쇠
        tool_uv = { file = "tools/icon_uv.png", fit = 1.25 },               -- 도구 타일 아이콘 (버튼 틀 위)
        tool_brush = { file = "tools/icon_brush.png", fit = 1.25 },
        brush_cursor = { file = "tools/brush_cursor.png" },                 -- 세척 브러시 마우스 커서 (세로로 선 붓 — 털이 아래)
        lever_off = { file = "tools/ui_lever_off.png" },                    -- 과부하 레버 통짜 2장 (둘 다 있어야 쓴다)
        lever_on = { file = "tools/ui_lever_on.png" },
    },
}
