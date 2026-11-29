-- data/quests.lua
-- 던전 관리 길드 의뢰 (systems/GuildQuests · 길드 창 [길드 의뢰] 탭 ui/GuildQuestTab). 1일차에는 의뢰가 없고, first_day(2일차) 아침
-- 첫 후보가 나온 뒤 cycle_start(4일차)부터 refresh_every 일마다(2 · 4 · 7 · 10 · 13 …일) 아침에 서로 다른 후보 offer_count 개가 갱신된다
-- (점진적 해금 런은 2일차 아침에 길드가 열리며 첫 의뢰를 고르고, 4일차부터 3일 주기에 합류한다 — systems/RunUnlock) — 그날 아침 길드 창이 스스로 열리고
-- 셋 중 하나를 반드시 골라야 닫힌다 (ui/MorningGuild · GuildModalView 의 must_pick). 나머지 둘은 그 주기 마감.
-- 맡은 의뢰(진행 중 + 보상 대기)는 max_active 개까지 — 한 주기에 하나씩이라 넉넉해서 지난 주기의 의뢰가 진행 중이어도 계속 받는다.
--   달성하면 [보상 수령]으로 보상을 받는다. 수락한 의뢰는 deadline(수락한 날 + days - 1, 보스 토벌은 그 보스 밤) 일차의 밤이
--   끝나는 새벽까지 달성해야 한다 — 못 하면 실패: 위약금 = max(실패하는 순간의 보유 골드 × penalty_share, 보상 골드 ×
--   penalty_reward_share)를 즉시 내고(곧 낼 결계
--   유지비 몫은 남기고, 그래서 모자란 몫은 다음 결계 유지비에 가산) 목록에서 사라진다.
-- 4분야 (category): forge = 단조 유물 납품 · appraisal = 감정 적발 · combat = 과부하 시험·보스 토벌 · purify = 정화 납품
--   kind  : "deliver_forged"(강화 levels · 등급 grades 이상 유물 [납품]) | "expose"(위조 인장·숨은 저주 적발 targets 번)
--           | "overclock"(하룻밤 과부하 targets 초 유지 + 생존) | "boss"(within 일 안의 월 중순·월말 보스 처치)
--           | "deliver_clean"(지정 속성 유물을 오염도 0% 로 [납품])
--   targets / levels / grades : 난이도 quest_tier(1 견습 · 2 브로커 · 3 베테랑 · 4 악몽) 번째 값 — 계약 기간에 비례
--   reward : gold = max(gold × (1 + reward_growth × (달-1)), 다음 결계 유지비(할인 전) × share) — 유지비가 오를수록 커진다 · stones · discount(다음 결계 유지비 할인 비율) · repair(방벽 긴급 수리) ·
--            catalyst(고위 의뢰 — 난이도 quest_tier 가 from_tier 이상이면 진화 촉매 kind 하나, data/weapon_evolution.lua)
-- 이름·배경·조건 문구는 data/locales/<언어>/guild.lua 의 quests.<id> · quest_ui.*. 로직 없음.

return {
    first_day = 2,
    cycle_start = 4,            -- 첫 주기(2 · 3일차) 다음 갱신일 — 여기서부터 refresh_every 일마다
    refresh_every = 3,          -- 후보 갱신 주기(일): 2 · 4 · 7 · 10 · 13 …일 아침 (1일차에는 의뢰가 없다)
    offer_count = 3,            -- 갱신 때 후보 수 (서로 다른 의뢰) — 그 주기에 하나만 수락
    max_active = 3,             -- 동시에 맡을 수 있는 의뢰 (진행 중 + 보상 대기)
    discount_cap = 0.12,        -- 의뢰 보상의 결계 유지비 할인은 한 번의 징수에 합쳐서 이 비율까지만
    reward_growth = 0.15,
    penalty_share = 0.2,        -- 기한 초과 위약금 = max(실패하는 순간의 보유 골드 × 이 비율, 보상 골드 × penalty_reward_share)
    penalty_reward_share = 0.5, -- 보상이 결계 유지비에 비례해 커지므로 위약금도 함께 커진다
    order = { "forge_delivery", "expose_fraud", "overclock_trial", "boss_hunt", "purify_delivery" },
    category_order = { "forge", "appraisal", "combat", "purify" },

    quests = {
        forge_delivery = { category = "forge", kind = "deliver_forged", weight = 3, days = 4,
            levels = { 3, 4, 5, 6 }, grades = { "common", "rare", "common", "rare" },
            reward = { gold = 105, share = 0.10, stones = 1, discount = 0.05, catalyst = { from_tier = 2, kind = "mid" } }, risk = "high" },
        expose_fraud = { category = "appraisal", kind = "expose", weight = 3, days = 5,     -- 위약금이 보유 골드 몫이라 (패치 G)
            targets = { 1, 2, 2, 2 }, reward = { gold = 49, share = 0.05, stones = 1 }, risk = "low" },   -- 예전 3일 · 2 / 3 / 3 / 4 번 = AI 60~74% 실패
        overclock_trial = { category = "combat", kind = "overclock", weight = 2, days = 2,
            targets = { 10, 14, 18, 22 }, reward = { gold = 42, share = 0.04, stones = 2 }, risk = "mid" },
        boss_hunt = { category = "combat", kind = "boss", weight = 2, within = 2,
            reward = { gold = 63, share = 0.07, stones = 1, repair = 25, catalyst = { from_tier = 2, kind = "mid" } }, risk = "high" },
        purify_delivery = { category = "purify", kind = "deliver_clean", weight = 3, days = 3,
            elements = { "fire", "lightning", "frost", "curse", "gold" }, element_weights = { 3, 3, 1, 3, 3 },
            reward = { gold = 77, share = 0.07, discount = 0.03 }, risk = "none" },
    },

    -- 정화 납품 속성 판정: archetype(아키타입) · damage_type(피해 속성) · ids(원형 id) 중 하나라도 맞으면 그 속성이다
    elements = {
        fire = { archetype = "fire", color = { 1.00, 0.50, 0.20 } },
        lightning = { archetype = "lightning", color = { 0.55, 0.70, 1.00 } },
        frost = { damage_type = "frost", ids = { "cooling_fins" }, color = { 0.62, 0.88, 1.00 } },
        curse = { archetype = "curse", color = { 0.80, 0.30, 0.90 } },
        gold = { archetype = "gold", color = { 1.00, 0.84, 0.30 } },
    },
    category_colors = {
        forge = { 1.00, 0.55, 0.20 }, appraisal = { 0.62, 0.38, 1.00 }, combat = { 0.95, 0.38, 0.38 }, purify = { 0.45, 0.80, 0.95 },
    },
    risk_order = { "none", "low", "mid", "high" },
}
