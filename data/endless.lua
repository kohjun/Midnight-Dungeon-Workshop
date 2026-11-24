-- data/endless.lua
-- 심연 무한 모드 (systems/EndlessMode — 어떤 계약이든 승리한 결과 화면의 [심연 무한 모드 이어하기]로 들어간다).
-- 승리 순간의 공방(진열장 · 장비 · 각성 · 개조 · 골드 · 보급 · 의뢰)을 그대로 이어 계약 마지막 날 다음 날 아침부터 끝없이 버틴다.
-- n = 무한 모드에 들어와 지난 일수 (계약 마지막 날 다음 날 = 1). 계약 기간 안의 규칙 · 수치는 하나도 바뀌지 않는다.
--   day_cap   : 안전 상한 일차 — 여기 닿으면 그 자리에서 정산 (숫자 · 반복 폭주 방지, 실제로는 마물이 먼저 끝낸다)
--   threat    : 밤마다 그 밤의 위협(waves.threat · late)과 계절 · 간섭 배율 위에 곱하는 무한 강화
--               hp = (1 + hp_growth)^n (복리 — 가파르게), 상한 hp_cap / damage = 1 + damage_growth × n, 상한 damage_cap /
--               mid_mix = 1 + mid_growth × n(중간급 3역할 가중치), 상한 mid_cap — 화면 "위협도 N%" 에도 체력 배율이 그대로 실린다
--   tribute   : 결계 유지비 — 계약 뒤에도 기존 곡선(balance.tribute — 달마다 after_step 씩)을 따르고, 난이도 배율 전 기본액은
--               cap 에서 멈춘다 (숫자 폭주 · 갚을 수 없는 유지비로 인한 소프트락 방지 — 모자라면 평소처럼 퇴거 → 정산)
--   portal    : every 의 배수 일차 밤 = 포탈 정예 결전 — 그날 낮에 상단 보라 띠를 눌러 도전 여부를 고른다(기본은 건너뜀 = 레인 밤).
--               bosses 를 차례로(수문장 → 스승 → …) · k번째 정예 결전의 보스 체력 x(hp_base + hp_per × (k - 1), 상한 hp_cap) ·
--               보스 피해 x(damage_base + damage_per × (k - 1), 상한 damage_cap) · 승리 보상(스타일 등급 배율 곱함) =
--               연마석 stones + 골드 gold + gold_per × (k - 1) · 패배 = 무한 모드 종료(정산)
--   rp        : 무한 모드가 끝나면 무한 모드 동안의 생존 일수 · 결계 유지비 · 처치만으로 장인 명성을 더 준다(계약 승리 몫은 이미 받았다)
-- 로직 없음.

return {
    day_cap = 9999,
    threat = {
        hp_growth = 0.035, hp_cap = 40,
        damage_growth = 0.02, damage_cap = 5,
        mid_growth = 0.03, mid_cap = 3,
    },
    tribute = { cap = 60000 },
    portal = {
        every = 20,
        bosses = { "warden", "master" },
        hp_base = 1.4, hp_per = 0.15, hp_cap = 6,
        damage_base = 1.2, damage_per = 0.08, damage_cap = 3,
        stones = 4, gold = 600, gold_per = 150,
    },
}
