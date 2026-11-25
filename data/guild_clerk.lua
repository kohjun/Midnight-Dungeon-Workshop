-- data/guild_clerk.lua
-- 그레이븐 던전 관리 길드 접수원 엘리나 (ui/GuildClerkView — 길드 창 왼쪽 카운터). 로직 없음, 대사 문구는 로케일 clerk.<상황>.<n>.
--   poses        : 포즈 → 원화 id (data/art.lua 의 clerk.order, 원화가 없으면 실루엣 프레임)
--   thanks_hold  : 감사 포즈(elina_thanks) 유지 초 → 대기(elina_idle)로 / present_hold: 안내 포즈(elina_present) 유지 초
--   엘리나는 클릭에만 반응한다 (탭 · 의뢰 카드 · 상점 품목 · 구매 · 수락 · 보상 수령 · 막힘) — 호버로는 포즈도 대사도 바뀌지 않는다
--   type_speed   : 말풍선 대사 타이핑(초당 글자) · fade: 말풍선 페이드 인(초)
--   breathe      : 대기 호흡 — 세로 스케일 amount · Y 출렁임 bob(px) · speed(rad/초)
--   sway         : 간헐적인 고개·몸 기울임 — every 초 범위마다(fx 난수) time 초 동안 angle 라디안까지 기울였다 돌아온다
--   pop          : 포즈가 바뀔 때 살짝 튀는 확대
--   lines        : 상황별 대사 수 (variants 중 하나를 fx 난수로 — 바로 전 대사와 겹치지 않게)
--   greet        : 인사 변주 조건 — low_gold 미만이면 걱정 · upkeep_days 안에 결계 유지비가 있으면 유지비 안내 · first_days 까지는 첫 인사

return {
    poses = { idle = "elina_idle", present = "elina_present", thanks = "elina_thanks" },
    thanks_hold = 2.0,
    present_hold = 2.6,
    type_speed = 42,
    fade = 0.18,
    breathe = { amount = 0.012, bob = 2.2, speed = 1.8 },
    sway = { every = { 4.0, 7.5 }, time = 1.6, angle = 0.035 },
    pop = { scale = 1.025, time = 0.25 },
    lines = {
        greet_first = 2, greet_morning = 4, greet_night = 2, greet_upkeep = 3, greet_low_gold = 3, greet_portal = 2, greet_pick = 3,
        pick_required = 3,
        tab_quests = 3, tab_shop = 3, tab_auction = 2,
        pick_quest = 3, pick_uv_pack = 2, pick_water_barrel = 2, pick_repair_kit = 2, pick_tempering_stone = 2,
        thanks_buy = 4, thanks_accept = 4, thanks_reward = 4, thanks_deliver = 3,
        sorry_gold = 3, sorry_closed = 3, sorry_full = 2, sorry_night = 2,
        unlock_guild = 1, unlock_workshop = 1,          -- 점진적 해금 안내 (ui/UnlockNotice — 2 · 3일차 아침)
    },
    greet = { low_gold = 80, upkeep_days = 2, first_days = 2 },
}
