-- data/ui.lua
-- UI 테마: 글꼴 크기·글자 유형, 색상, 연출 수치. 로직 없음. color 의 핵심 색은 data/ui_theme.lua 토큰 값을 복사한다(표를 나눠 쓰지 않는다).

local THEME = require("data.ui_theme")     -- 디자인 토큰 (색은 거기서 고친다)

return {
    -- 글자 유형: Draw.text / Draw.font 에 이름으로 넘긴다. role 은 data/fonts.lua 의 역할
    type = {
        logo = { role = "display", size = 64 },
        headline = { role = "display", size = 40 },
        title = { role = "display", size = 28 },        -- 모달·화면 제목
        card_title = { role = "display", size = 24 },
        plate = { role = "display", size = 17 },        -- 패널 간판
        menu = { role = "display", size = 25 },         -- 타이틀 메뉴 항목
        item_name = { role = "display", size = 18 },    -- 작업대·모달 행의 유물 이름
        tooltip_name = { role = "ui", size = 17 },      -- 툴팁 유물 이름 (툴팁은 전부 ui/body 글꼴)
        button = { role = "ui", size = 14 },
        button_small = { role = "ui", size = 13 },     -- 한글 가독성 최소 13px
        label = { role = "ui", size = 13 },
        value = { role = "ui", size = 22 },
        value_small = { role = "ui", size = 16 },
        story = { role = "story", size = 18 },
        story_large = { role = "story", size = 22 },
    },

    font_size = {
        title = 60,
        heading = 34,
        large = 22,
        body = 17,
        small = 14,
        tiny = 13,
    },

    -- 글자 래스터 배율 (ui/FontCache): 물리 픽셀 배율(창 확대 × 운영체제 DPI)을 step 단위로 양자화해 이 범위로 제한
    text_raster = { min_scale = 1, max_scale = 3, step = 0.25 },
    -- 툴팁 공용 상자 (ui/TooltipBox): 영역 사이 얇은 가로 구분선 + 위아래 section_gap 여백, 줄바꿈된 한 행의 높이 = 글꼴 높이 × line_height,
    -- 같은 영역 안 줄 사이 line_gap, 구분선 알파 (테마별 색은 TooltipBox)
    tooltip_box = { line_height = 1.22, line_gap = 3, section_gap = 7, divider_alpha = 0.55 },
    -- 버튼·색 배경 위 라벨의 드롭 섀도우 (Draw.label_text)
    text_shadow = { offset = 1, alpha = 0.55 },

    color = {
        background = { THEME.bg_void[1], THEME.bg_void[2], THEME.bg_void[3] },
        panel = { THEME.surface_iron[1], THEME.surface_iron[2], THEME.surface_iron[3] },
        panel_border = { 0.29, 0.25, 0.20 },
        slot = { 0.11, 0.10, 0.12 },
        slot_border = { 0.27, 0.25, 0.28 },
        slot_hover = { THEME.border_brass_bright[1], THEME.border_brass_bright[2], THEME.border_brass_bright[3] },
        text = { THEME.text_primary[1], THEME.text_primary[2], THEME.text_primary[3] },
        text_dim = { THEME.text_muted[1], THEME.text_muted[2], THEME.text_muted[3] },           -- 어두운 패널 위 설명·보조 문구 (웜 라이트 그레이)
        text_disabled = { 0.52, 0.49, 0.42 },      -- 비활성 버튼·잠긴 메뉴 글자
        accent = { THEME.border_brass_bright[1], THEME.border_brass_bright[2], THEME.border_brass_bright[3] },
        good = { 0.50, 0.76, 0.48 },
        danger = { THEME.danger[1], THEME.danger[2], THEME.danger[3] },
        uv = { 0.60, 0.47, 0.88 },
        uv_tint = { 0.10, 0.03, 0.22 },
        grime = { 0.30, 0.22, 0.12 },
        link_boost = { THEME.holy_teal[1], THEME.holy_teal[2], THEME.holy_teal[3] },
        link_curse = { 0.66, 0.36, 0.75 },
        overclock = { THEME.ember_orange[1], THEME.ember_orange[2], THEME.ember_orange[3] },
        day_sky = { 0.14, 0.13, 0.17 },
        night_sky = { 0.04, 0.05, 0.12 },
        ground = { 0.09, 0.08, 0.10 },
        wall = { 0.58, 0.50, 0.42 },
        furnace = { THEME.ember_orange[1], THEME.ember_orange[2], THEME.ember_orange[3] },
        stone = { 0.96, 0.56, 0.20 },          -- 연마석 (HUD · 용광로 비용 · 드랍)
        gold = { 0.90, 0.71, 0.31 },
        hp = { 0.78, 0.26, 0.22 },
        button = { 0.22, 0.20, 0.23 },
        button_accent = { 0.48, 0.37, 0.16 },
        button_danger = { THEME.wax_crimson[1], THEME.wax_crimson[2], THEME.wax_crimson[3] },
        button_primary = { THEME.wax_crimson[1], THEME.wax_crimson[2], THEME.wax_crimson[3] },     -- 주 실행 버튼 (붉은 밀랍 — 스킨 btn_primary 가 없을 때의 색)
        button_tool = { 0.19, 0.18, 0.24 },
        button_active = { 0.36, 0.29, 0.55 },
        button_disabled = { 0.11, 0.10, 0.12 },
    },

    anim = {
        title_intro = 0.7,
        prompt_pulse = 0.9,
        gameover_fade = 0.4,
        button_press = 0.28,
        button_hover_speed = 14,
        gold_pulse = 0.35,
        toast_life = 2.6,             -- 가운데 알림 카드 (ui/ToastStack)
        toast_max = 3,
        lever_speed = 10,
        end_delay = 1.6,            -- 승패 결정 후 결과 화면까지(초)
        contract_dim = 0.4,         -- 난이도 계약서: 배경이 어두워지는 시간(초)
        contract_unroll = 0.75,     -- 양피지가 위에서 아래로 펼쳐지는 시간(초)
        contract_dark = 0.72,       -- 다 어두워졌을 때 배경 위 검은 막 알파
    },

    -- 강화 +min_level 이상 유물 아이콘의 포일 광택 (shaders/foil.glsl, ui/Foil — 색은 data/forge.lua 의 강화 등급)
    foil = { min_level = 5, strength = 0.5, per_level = 0.08, max_strength = 0.9, speed = 0.32 },

    -- 밤 레인 연쇄 처치 카운터 (ui/ChainCounter · 새벽 정산 연쇄 최고 · tools/BalanceSpike 의 폭발 판정 — --tune 손맛 탭):
    --   window 초 안의 처치를 센다 · show 마리부터 "연쇄 ×N" · burst 마리에 닿으면 폭발 고리 · 섬광 · 소리 ·
    --   life 초 동안 처치가 없으면 사라진다 · style 1 = 금박 숫자 / 2 = 붉은 잉크 도장 (시안)
    chain = { window = 1.5, show = 4, burst = 8, life = 1.2, style = 1 },

    fx = {
        max_particles = 1400,
        max_shake = 14,             -- px
        shake_decay = 1.7,          -- trauma/초
        float_life = 0.9,
        float_rise = 46,            -- px
        particle_density = 1.0,     -- 파티클 · 환경 이미터 밀도 배율 (--tune)
        shader_intensity = 1.0,     -- 충격파 · 용광로 셰이더 광도 배율 (--tune)
        ui_sheen = 1.0,             -- 버튼 · 카드 · 배너 금속 광택 세기 (--tune)
    },
}
