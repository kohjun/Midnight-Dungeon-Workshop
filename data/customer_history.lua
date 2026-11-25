-- data/customer_history.lua
-- 손님(고유 모험가 6인)의 최근 거래 이력 · 전과 · 사기 확률 (systems/CustomerHistory · 손님 카운터 [이력] 창 ui/CustomerHistoryModal). 로직 없음.
--   size        : 모험가마다 남기는 최근 거래 수 (가장 오래된 것부터 밀려난다)
--   seed        : 런 시작 때 미리 채워 두는 이전 거래의 전과 수 범위 { min, max } (나머지는 정상 거래 — 날짜 "이전")
--   fraud_chance: 최근 이력의 전과 수 n(1 ~) → 이번 유물이 결함(균열 · 저주) 또는 위조일 확률. n 이 표보다 크면 마지막 값.
--                 전과 0 이면 언제나 정직한(결함 · 위조 없는) 유물. 난이도 · 계절의 정직도(customer.honest_chance)가 기준
--                 (data/balance.lua 의 customer.honest_chance)보다 낮으면 (1 − 정직도) / (1 − 기준) 배 (fraud_mult 범위 안, 상한 max_chance)
--   defects     : 사기일 때 결함 종류 가중치 — 모험가 성향 배율(flaw_mult = 균열 · curse_mult = 저주 · 1 / honest_mult = 위조)을 곱한다
--   uv_discount : UV 로 저주 · 균열을 확인하면 제시가 할인 (유물마다 min ~ max 사이 — "customers" 난수)
--   fraud_verdicts : 이력에서 전과로 세는 판정 (declared = 고유 저주 원형을 밝히고 판 것 · unknown = 감정 없이 돌려보냄 — 전과 아님)

return {
    size = 10,
    seed = {
        bern = { 0, 0 }, thorin = { 0, 1 }, ellen = { 0, 1 }, rina = { 1, 2 }, kain = { 2, 3 }, cedric = { 3, 4 },
    },
    fraud_chance = { 0.30, 0.50, 0.70, 0.85, 0.90, 0.93, 0.95 },
    fraud_mult = { min = 0.85, max = 1.2 },
    max_chance = 0.95,
    defects = { crack = 1, curse = 1, forged = 1 },
    uv_discount = { min = 0.10, max = 0.30 },
    fraud_verdicts = { crack = true, curse = true, forged = true },
    verdict_order = { "clean", "crack", "curse", "forged", "declared", "unknown" },
    verdict_colors = {
        clean = { 0.55, 0.85, 0.55 }, crack = { 0.95, 0.62, 0.30 }, curse = { 0.80, 0.35, 0.95 },
        forged = { 0.95, 0.35, 0.35 }, declared = { 0.70, 0.60, 0.80 }, unknown = { 0.60, 0.60, 0.62 },
    },
}
