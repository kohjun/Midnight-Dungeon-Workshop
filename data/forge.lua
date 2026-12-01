-- data/forge.lua
-- 연금술 용광로 +1 ~ +10 강화 (systems/Forge · entities/Item · ui/FurnaceView · ui/ForgeDrama · ui/ForgeTier). 로직 없음.
--   levels[N] = +N 으로 올리는 시도: gold · stones(연마석) 비용(시작할 때 낸다, 실패해도 돌려주지 않음), chance(기본 성공률),
--               fail = 실패 시 결과 — "keep"(단계 유지) | "down"(-1 하락) | "risk"(destroy 확률로 파괴, 나머지는 -1 하락).
--               성공률에는 난이도·영구 스탯·공방 개조 보정을 더한다 (max_chance 상한 — +1 도 95% 를 넘지 않는다).
--               골드 비용은 예전 표(40 · 60 · 90 · 135 · 195 · 270 · 375 · 510 · 675 · 900) × (1.1 + 0.07 × (N − 1)), 5 G 단위 —
--               높은 단계일수록 더 가파르게 오른다 (+1 x1.1 → +10 x1.73)
--   power[N]  = +N 의 화력 배율 — 지수 곡선 4.8^(N/10) (+10 = x4.8). 증폭기·유물의 시너지 배율도 같은 배율로 커진다
--   판매가는 기준 가치(성급 기본가 + 기대 강화 비용, systems/ItemValuation)의 50% — 되팔려고 강화하면 언제나 손해
--   restore = +N 에 성공하면 내구도가 이만큼(%p) 오른다 — 높은 단계일수록 많이 (+1 20 · +5 40 · +6 60 · +9 90, 100% 상한,
--               실패는 그대로), +10 은 '불멸 각인' — 100% 고정 · 마모 면역 (data/durability.lua)
--   tiers: 시각 등급 — 진열장 칸 테두리·강화 뱃지·포일 색 (+5 황금 · +7 자홍 룬 · +9 심연 신화)
-- 이름·문구는 data/locales/<언어>/ui.lua 의 bench.* · forge_fx.*.

return {
    max_level = 10,
    max_chance = 0.95,
    levels = {
        { gold = 45, stones = 0, chance = 0.95, fail = "keep", restore = 20 },
        { gold = 70, stones = 1, chance = 0.88, fail = "keep", restore = 25 },
        { gold = 110, stones = 1, chance = 0.76, fail = "keep", restore = 30 },
        { gold = 175, stones = 2, chance = 0.64, fail = "down", restore = 35 },
        { gold = 270, stones = 2, chance = 0.52, fail = "down", restore = 40 },
        { gold = 390, stones = 3, chance = 0.40, fail = "risk", destroy = 0.15, restore = 60 },
        { gold = 570, stones = 3, chance = 0.30, fail = "risk", destroy = 0.20, restore = 70 },
        { gold = 810, stones = 4, chance = 0.22, fail = "risk", destroy = 0.25, restore = 80 },
        { gold = 1120, stones = 5, chance = 0.14, fail = "risk", destroy = 0.30, restore = 90 },
        { gold = 1560, stones = 6, chance = 0.08, fail = "risk", destroy = 0.35, restore = 100 },
    },
    -- 유물 등급별 골드 비용 배율 (연마석은 그대로) — 좋은 등급일수록 강화가 비싸다 (systems/Forge:cost · ItemValuation 의 기대 강화 비용)
    grade_cost = { common = 1.0, rare = 1.2, unique = 1.35, legendary = 1.5 },
    power = { 1.17, 1.37, 1.60, 1.87, 2.19, 2.56, 3.00, 3.51, 4.10, 4.80 },

    anticipation = 0.22,        -- +1 기본 제련: 망치를 들어 올린 짧은 정적 뒤 내려찍는다 (ui/ForgeStrike)
    risky_anticipation = 0.42,  -- 연마석을 쓰는 +2 이상: 짧고 날카로운 가열 맥동 뒤 결과 (ui/ForgeDrama)
    -- 내려찍는 순간의 손맛 (ui/ForgeStrike — 그리기 전용, 규칙과 무관 · --tune 의 손맛 탭): 화면 흔들림 세기 · 금빛 스파크 수
    --   shake = +1 성공 · shake_big = 연마석 대성공 · shake_break = 구간 돌파(+5 · +8 · +10) · shake_fail = 유지 · 하락
    strike = { shake = 0.28, shake_big = 0.45, shake_break = 0.75, shake_fail = 0.3, sparks = 36, sparks_big = 70 },
    scrap_ratio = 0.15,         -- 파괴 시 고철 회수 = 판매가 × 비율 (공방 개조 용광로 안정화로 증가)
    scrap_min = 5,

    tiers = {
        { from = 5, id = "gold", color = { 1.00, 0.80, 0.30 }, glow = { 1.00, 0.68, 0.18 } },
        { from = 7, id = "rune", color = { 1.00, 0.32, 0.78 }, glow = { 0.86, 0.18, 1.00 } },
        { from = 9, id = "mythic", color = { 0.62, 0.92, 1.00 }, glow = { 0.42, 0.16, 0.86 } },
    },
}
