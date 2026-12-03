-- data/ui_skin.lua
-- 공용 9-슬라이스 UI 스킨 슬롯 (ui/UiSkin · ui/NineSlice). 로직 없음.
-- assets/ui/ 에 아래 파일을 넣기만 하면 게임 전체의 코드 UI 가 그 이미지로 바뀐다 — 없으면(또는 --missing-assets) 지금 코드 그림 그대로.
--   file   : assets/ui/ 안의 PNG 이름
--   left · right · top · bottom : 9-슬라이스 여백(원본 이미지 픽셀 실측값) — 모서리는 그대로, 변은 늘리고, 가운데는 채운다.
--            top · bottom 이 0 이면 가로 3-슬라이스(바 · 구분선)
--   scale  : 화면에 그릴 때 모서리 크기 배율 (원본이 고해상도면 0.45~0.55 로 선명하게 축소)
--   쓰는 곳: panel_frame = ui/Frame.panel(모달 · 패널 · 결과 창 — 어두운 판, 밝은 글자) / tooltip_frame = 툴팁 상자(ui/TooltipBox —
--            어두운 판) / parchment_card = 계약서 카드(ui/ContractVellum — 밝은 벨럼, 먹 글자) /
--            btn_* = ui/Button 4상태 — 버튼 스타일 색(UI.color 의 button_*)을 곱하므로 밝은 무채색 금속으로 그린다 /
--            slot_frame = 진열장 · 장비창 · 거치대 칸 · 오목한 칸(ui/Frame.inset · ui/GridView) /
--            bar_frame · bar_fill = 진행 바(ui/Draw.bar — 보스 HP · 내구도 · 게이지) · 새벽 막대(ui/DawnBar) — bar_fill 과 divider 는
--            바 · 글자 색을 곱하므로 밝은 무채색 / divider = 툴팁 영역 구분선
--   btn_primary = 주 실행 버튼(ui/Button 의 style = "primary" — 붉은 밀랍, 색을 곱하지 않는다. 비활성은 btn_disabled)
--   alt    : file 이 없을 때 대신 찾는 이름 (스모크의 임시 스킨 폴더 — 예전 슬롯 이름)
--   fit = "height" : 가로 3-슬라이스의 배율을 칸 높이 / 원본 높이로 (양 끝 캡 · 리벳이 찌그러지지 않는다 — scale 무시)
--   fit = "contain" : 9-슬라이스 배율을 scale 과 (칸 높이 / 원본 높이) · (칸 폭 / 원본 폭) 중 작은 값으로 (작은 칸에서도 모서리 · 리벳이
--            한쪽으로만 눌리지 않는다)
--   btn_secondary = 보조 버튼(ui/Button 의 기본 스타일 — 철제 틀 · 황동 끝판, 색을 곱하지 않는다. 비활성 · 켜진 토글은 btn_* 4상태) /
--   tab_active · tab_inactive = 탭 리본(ui/UiSkin.tab — 길드 창 · 도감 탭)
--   gauge_frame = 높이 min_height 이상인 진행 바의 틀(ui/UiSkin.bar): 원본의 구멍(hole — 원본 픽셀)이 바 자리에 오게 틀을 바깥으로
--            두르고, 구멍 안에 바닥색 + bar_fill 을 그린 뒤 틀을 덮는다. 더 얇은 바는 bar_frame.
-- 원화(사람): assets/ui/skin/ 의 panel_iron(조작부 패널) · panel_ledger(정보 · 툴팁 장부) · btn_wax_primary(주 실행 버튼) ·
--   gauge_frame — python tools/process_ui_skin_sheet.py (원본 assets/sheets/ui_skin_sheet.png).
--   둘째 시트(--set 2 · ui_skin_sheet_2.png): btn_iron_secondary(보조 버튼) · slot_weapon(진열 · 장비 칸 · 오목한 칸) · tab_active · tab_inactive. 여백은 쇠장식 · 가죽 스트랩 · 캡 실측.
-- 나머지(btn_* 4상태 · bar_* · divider)는 tools/generate_ui_skin.py, parchment_card 는 CC0 팩.
-- --tune 의 UI 탭이 여백을 실시간으로 바꾸고 data/tune_overrides.lua 에 저장한다 (경로 "ui_skin.slots.<슬롯>.<여백>").

return {
    dir = "assets/ui",
    order = {
        "panel_frame", "tooltip_frame", "parchment_card", "btn_normal", "btn_hover", "btn_pressed", "btn_disabled", "btn_primary",
        "slot_frame", "bar_frame", "bar_fill", "divider", "gauge_frame",
        "btn_secondary", "tab_active", "tab_inactive",
    },
    slots = {
        panel_frame = { file = "skin/panel_iron.png", alt = "panel_frame.png", left = 62, right = 60, top = 58, bottom = 56, scale = 0.40 },
        tooltip_frame = { file = "skin/panel_ledger.png", alt = "tooltip_frame.png", left = 62, right = 58, top = 54, bottom = 56, scale = 0.36 },
        parchment_card = { file = "parchment_card.png", left = 28, right = 28, top = 28, bottom = 28, scale = 0.55 },
        btn_normal = { file = "btn_normal.png", left = 34, right = 34, top = 14, bottom = 14, scale = 0.55 },
        btn_hover = { file = "btn_hover.png", left = 34, right = 34, top = 14, bottom = 14, scale = 0.55 },
        btn_pressed = { file = "btn_pressed.png", left = 34, right = 34, top = 14, bottom = 14, scale = 0.55 },
        btn_disabled = { file = "btn_disabled.png", left = 34, right = 34, top = 14, bottom = 14, scale = 0.55 },
        btn_primary = { file = "skin/btn_wax_primary.png", left = 24, right = 24, top = 0, bottom = 0, fit = "height" },
        slot_frame = { file = "skin/slot_weapon.png", alt = "slot_frame.png", left = 54, right = 54, top = 58, bottom = 58, scale = 0.24, fit = "contain" },
        btn_secondary = { file = "skin/btn_iron_secondary.png", left = 42, right = 42, top = 34, bottom = 34, scale = 0.45, fit = "contain" },
        tab_active = { file = "skin/tab_active.png", left = 24, right = 24, top = 0, bottom = 0, fit = "height" },
        tab_inactive = { file = "skin/tab_inactive.png", left = 24, right = 24, top = 0, bottom = 0, fit = "height" },
        bar_frame = { file = "bar_frame.png", left = 10, right = 10, top = 0, bottom = 0, scale = 0.50 },
        bar_fill = { file = "bar_fill.png", left = 10, right = 10, top = 0, bottom = 0, scale = 0.50 },
        gauge_frame = { file = "skin/gauge_frame.png", left = 44, right = 42, top = 0, bottom = 0, fit = "height",
            hole = { left = 26, top = 11, right = 231, bottom = 43 }, min_height = 8 },
        divider = { file = "divider.png", left = 42, right = 42, top = 0, bottom = 0, scale = 0.55 },
    },
}
