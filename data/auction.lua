-- data/auction.lua
-- 길드 경매장 (systems/GuildAuction · 길드 창 [경매장] 탭 ui/GuildAuctionTab, 문구 data/locales/<언어>/market.lua). 로직 없음.
--   하루 per_day 번, 낮에 플레이어가 [경매 시작]을 누르면 duration 초(실제 시간) 세션이 열린다. 창을 닫고 감정 · 배치를 해도
--   타이머는 흐르고(상단 [길드] 버튼 배지), 0 이 되거나 밤이 시작되면 마감된다.
--   세션 동안 first_post 초 뒤부터 post_interval 초마다 매물이 하나씩 게시된다(동시에 max_listings 개, 각자 listing_life 초):
--     sell("팝니다") = 길드가 파는 희귀 매물 — 2 · 3성 무기(star_weights) · 고강화 유물/무기(level_range) · 진화 촉매(catalyst_chance)
--     buy ("삽니다") = 길드가 사는 품목 — own_chance 로 지금 가진 유물(작업대 · 임시 거치대 · 진열장)의 원형을, 나머지는 무작위 원형을
--                       원한다. 조건(원형 · 최소 성급 · 최소 강화)에 맞는 내 유물을 [판매]하면 그 유물의 기준 가치 × 시세 비율
--   시세 비율 = price_range 안 ("market" 난수). 사기는 기준 가치 × 비율 (촉매는 catalyst_price × 비율)
--   kind_weights : 게시 종류 가중치
--   ward_chance · ward_price : 팝니다 매물이 용광로 파괴 방지권일 확률 · 값 범위(G — 시세 비율 없이 이 안에서, systems/Forge 의 wards)

return {
    per_day = 1,
    duration = 40,
    first_post = 1.5,
    post_interval = { 3, 6 },
    listing_life = { 10, 16 },
    max_listings = 5,
    kind_weights = { sell = 0.55, buy = 0.45 },
    price_range = { 0.85, 1.15 },
    star_weights = { { star = 2, weight = 70 }, { star = 3, weight = 22 } },
    level_range = { 3, 6 },
    high_level_chance = 0.35,
    catalyst_chance = 0.15,
    catalyst_price = { mid = 420, high = 1200 },
    ward_chance = 0.14,
    ward_price = { 300, 500 },
    own_chance = 0.55,
    grade_weights = { { grade = "common", weight = 45 }, { grade = "rare", weight = 32 }, { grade = "unique", weight = 15 },
        { grade = "legendary", weight = 8 } },
}
