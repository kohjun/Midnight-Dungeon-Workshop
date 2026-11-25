-- data/ui_skin.lua
-- 공용 9-슬라이스 UI 스킨 슬롯 (ui/UiSkin · ui/NineSlice). 로직 없음.
-- assets/ui/ 에 아래 파일을 넣기만 하면 게임 전체의 코드 UI 가 그 이미지로 바뀐다 — 없으면(또는 --missing-assets) 지금 코드 그림 그대로.
--   file   : assets/ui/ 안의 PNG 이름
--   left · right · top · bottom : 9-슬라이스 여백(원본 이미지 픽셀) — 모서리는 그대로, 변은 늘리고, 가운데는 채운다.
--            top · bottom 이 0 이면 가로 3-슬라이스(바 · 구분선)
--   scale  : 화면에 그릴 때 모서리 크기 배율 (원본이 2배 해상도면 0.5)
--   쓰는 곳: panel_frame = ui/Frame.panel(모달 · 패널 · 결과 창 — 어두운 판, 밝은 글자) / tooltip_frame = 툴팁 상자(ui/TooltipBox —
--            어두운 판) / parchment_card = 계약서 카드(ui/ContractVellum — 밝은 벨럼, 먹 글자) /
--            btn_* = ui/Button 4상태 — 버튼 스타일 색(UI.color 의 button_*)을 곱하므로 밝은 무채색 금속으로 그린다 /
--            slot_frame = 진열장 · 장비창 · 거치대 칸 · 오목한 칸(ui/Frame.inset · ui/GridView) /
--            bar_frame · bar_fill = 진행 바(ui/Draw.bar — 보스 HP · 내구도 · 게이지) · 새벽 막대(ui/DawnBar) — bar_fill 과 divider 는
--            바 · 글자 색을 곱하므로 밝은 무채색 / divider = 툴팁 영역 구분선
-- 스킨 그림은 사람이 직접 그려 assets/ui/ 에 넣는다 (AI 가 그린 시안은 쓰지 않는다).
-- --tune 의 UI 탭이 여백을 실시간으로 바꾸고 data/tune_overrides.lua 에 저장한다 (경로 "ui_skin.slots.<슬롯>.<여백>").

return {
    dir = "assets/ui",
    order = {
        "panel_frame", "tooltip_frame", "parchment_card", "btn_normal", "btn_hover", "btn_pressed", "btn_disabled",
        "slot_frame", "bar_frame", "bar_fill", "divider",
    },
    slots = {
        panel_frame = { file = "panel_frame.png", left = 24, right = 24, top = 24, bottom = 24, scale = 1 },
        tooltip_frame = { file = "tooltip_frame.png", left = 16, right = 16, top = 16, bottom = 16, scale = 1 },
        parchment_card = { file = "parchment_card.png", left = 18, right = 18, top = 18, bottom = 18, scale = 1 },
        btn_normal = { file = "btn_normal.png", left = 12, right = 12, top = 12, bottom = 12, scale = 1 },
        btn_hover = { file = "btn_hover.png", left = 12, right = 12, top = 12, bottom = 12, scale = 1 },
        btn_pressed = { file = "btn_pressed.png", left = 12, right = 12, top = 12, bottom = 12, scale = 1 },
        btn_disabled = { file = "btn_disabled.png", left = 12, right = 12, top = 12, bottom = 12, scale = 1 },
        slot_frame = { file = "slot_frame.png", left = 10, right = 10, top = 10, bottom = 10, scale = 1 },
        bar_frame = { file = "bar_frame.png", left = 8, right = 8, top = 0, bottom = 0, scale = 1 },
        bar_fill = { file = "bar_fill.png", left = 6, right = 6, top = 0, bottom = 0, scale = 1 },
        divider = { file = "divider.png", left = 12, right = 12, top = 0, bottom = 0, scale = 1 },
    },
}
