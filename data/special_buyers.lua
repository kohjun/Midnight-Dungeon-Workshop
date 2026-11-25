-- data/special_buyers.lua
-- 돌발 용사 — 진열장 유물 고가 매입 제안 (systems/SpecialBuyer · 창 ui/SpecialBuyerModal, 문구 data/locales/<언어>/intel.lua 의
-- buyer.*). 로직 없음.
--   chance      : min_day 이후 낮마다 돌발 용사가 오기로 정해질 확률 ("buyers" 난수 — 아침에 한 번)
--   after_deals : 그날 정규 손님 거래(매입 · 돌려보냄)가 이만큼 끝난 뒤, 작업대가 비고 진열장에 유물이 있는 첫 순간에 온다
--                 ({ min, max } — 진열장이 비어 있으면 유물이 놓일 때까지 기다린다, 밤이 되면 그날은 끝)
--   ratio       : 제안가 = 지목한 유물의 기준 가치(systems/ItemValuation) × 비율 (일반 처분가 sale_ratio 50% 보다 훨씬 높다)
--   min_value   : 기준 가치가 이보다 낮은 유물은 지목하지 않는다 (지목 가중치 = 기준 가치)
--   정규 손님 상한(balance.workshop.summon.daily_cap) · 호출 비용 · 손님 이력과 무관한 특별 방문 (special_visit)
--   heroes      : 찾아오는 용사 (id · 이름표 색 — 이름은 buyer.heroes.<id>)

return {
    chance = 0.08,
    min_day = 2,
    after_deals = { 1, 3 },
    ratio = { 1.2, 1.6 },
    min_value = 30,
    heroes = {
        { id = "aldric", color = { 0.78, 0.82, 0.90 } },
        { id = "seline", color = { 0.52, 0.80, 0.58 } },
        { id = "brenna", color = { 0.92, 0.58, 0.34 } },
        { id = "maren", color = { 0.88, 0.76, 0.42 } },
    },
}
