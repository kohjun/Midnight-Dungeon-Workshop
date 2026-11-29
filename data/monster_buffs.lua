-- data/monster_buffs.lua
-- 몬스터 버프 · 스킬 (패치 E — 규칙 systems/MonsterBuffs · 밤 레인 systems/LaneBuffSkills · 포탈 보스 systems/PortalBoss,
-- 그림 ui/BuffIcons, 문구 data/locales/<언어>/combat.lua 의 buffs.*). 로직 없음.
--   buffs  : 몸에 걸리는 버프 5종. 같은 버프는 겹치지 않고 남은 시간만 새로 잰다.
--     duration = 지속(초) · taken = 받는 피해 배율(피해 감소) · defense = 방어력 +몫(받는 피해 x(1 - defense), 몬스터 툴팁 방어력 칩에 더해진다) ·
--     hp_mult = 최대 체력 배율(걸리는 순간 늘어난 만큼 체력도 채우고, 풀리면 최대 체력만 되돌린다 — 남은 체력은 새 최대 체력까지) ·
--     dealt = 주는 피해(방벽 · 균열탄 · 포탈 공격) 배율 · shield = 다음 피격 1회 흡수 · color = 아이콘 · 테두리 색
--   floor  : 버프로 줄어드는 받는 피해의 하한 (원래 피해의 몫 — 방어력 증가와 피해 감소가 겹쳐도 무적이 되지 않게)
--   skills : 몬스터 스킬 5종 — ready → telegraph(예고 초) → cast → cooldown. first = 처음 시전까지 (등장 뒤 초 범위),
--     target = "allies"(반경 radius 안의 다른 아군 중 무작위 count 마리 — 없으면 자신) | "self",
--     unlock = 이 일차부터 밤 레인에 나온다. 포탈에서 나오자마자(first) 한 번 쓰고, 그 뒤로는 쿨타임마다 다시 쓴다 (self 스킬도 교전과 무관)
--   lane   : 밤 레인 배정 — carriers = 종류마다 지닐 수 있는 스킬 목록 (등장할 때 share 확률로 지니고 나온다:
--     해금 일차에 from → full_day 에 to, 그날 해금된 스킬이 여럿이면 그중 하나를 고르게), headliners = 우두머리(중간 보스 ·
--     월말 대보스)는 해금 뒤 언제나 지닌다
--   portal : 포탈 결투 보스가 차례로 쓰는 스킬 (아군이 없으니 자신에게 — 저스트 가드에 성공하면 활성 버프 1개가 풀린다)
--   icon_dir : assets/ui/buffs/<id>.png 가 있으면 그 그림, 없으면 벡터 심볼 (ui/BuffIcons)
--   icons    : 체력 막대 위 아이콘 줄 — size = 한 칸(px) · gap = 칸 사이(px) · max = 한 줄 최대 수 (--tune [손맛] '몬스터 버프')

return {
    enabled = true,
    floor = 0.25,
    icon_dir = "assets/ui/buffs",
    icons = { size = 17, gap = 4, max = 5 },
    order = { "shield_1hit", "atk_x2", "hp_up", "def_x2", "self_fortify" },
    buffs = {
        shield_1hit = { duration = 8, shield = true, color = { 0.36, 0.92, 0.86 } },
        atk_x2 = { duration = 4, dealt = 2, color = { 0.96, 0.32, 0.22 } },
        hp_up = { duration = 4, hp_mult = 1.3, color = { 0.50, 0.86, 0.40 } },          -- 체력 증가
        def_x2 = { duration = 4, defense = 0.4, color = { 0.62, 0.72, 0.92 } },         -- 방어력 증가
        self_fortify = { duration = 3.5, taken = 0.5, color = { 0.94, 0.74, 0.30 } },     -- 피해 감소
    },
    -- 더 자주: 쿨타임 x0.65 · 포탈에서 나오자마자 첫 시전 · 해금 일차 앞당김 (1~7일 잡몹은 그대로 스킬 없음) — 대신 버프 지속시간을
    -- 짧게(공격 · 체력 · 방어력 4초 · 피해 감소 3.5초) 둬 같은 마물에 걸린 시간은 절반 남짓 (200회 시뮬: 지속이 쿨타임보다 길면 사실상 상시)
    skills = {
        ally_shield_3 = { buff = "shield_1hit", target = "allies", count = 3, radius = 170, cooldown = 6, first = { 0, 0.15 },
            telegraph = 0.6, unlock = 8 },
        ally_hp_3 = { buff = "hp_up", target = "allies", count = 3, radius = 170, cooldown = 7, first = { 0, 0.15 },
            telegraph = 0.6, unlock = 9 },
        ally_atk_3 = { buff = "atk_x2", target = "allies", count = 3, radius = 170, cooldown = 7, first = { 0, 0.15 },
            telegraph = 0.6, unlock = 10 },
        ally_def_3 = { buff = "def_x2", target = "allies", count = 3, radius = 170, cooldown = 7, first = { 0, 0.15 },
            telegraph = 0.6, unlock = 12 },
        self_fortify_5s = { buff = "self_fortify", target = "self", cooldown = 8, first = { 0, 0.15 },
            telegraph = 0.6, unlock = 8 },
    },
    lane = {
        carriers = {
            slime = { "ally_shield_3", "ally_hp_3" }, goblin = { "ally_atk_3" }, skeleton = { "ally_hp_3" },
            mid_artillery = { "ally_def_3" }, ogre = { "self_fortify_5s", "ally_hp_3" },
            shield_bearer = { "self_fortify_5s", "ally_def_3" }, mid_tank = { "self_fortify_5s" },
        },
        share = { from = 0.12, to = 0.28, full_day = 30 },      -- 예전 0.08 → 0.20 (더 자주 — 지속시간을 줄여 유지율은 절반 남짓)
        headliners = {
            mid_vanguard = "ally_atk_3", mid_raider = "self_fortify_5s", mid_hexer = "ally_hp_3", mid_stalker = "ally_shield_3",
            gatekeeper_golem = "self_fortify_5s", greed_raider = "self_fortify_5s", abyss_necromancer = "ally_shield_3",
            rift_lord = "ally_def_3",
        },
    },
    -- 진열장 저주 투척 (systems/GridHexes — 등급 있는 마물: 중간급 · 중간 보스 · 월말 대보스 · 분기 군주, 정예는 던지지 않는다): 등장 뒤 first 초, 그 뒤 cooldown
    -- (우두머리 boss_cooldown)마다 진열장의 작동 중인 무기 칸 하나에 던진다 — flight 초 날아간 뒤 duration 초 동안 그 칸 무기의
    -- 연사 x rate(끈끈이) · 공격 x attack(저주 낙인). 같은 칸에 다시 맞으면 새 종류 · 시간만 새로. unlock = 이 일차부터
    hexes = {
        unlock = 8, cooldown = 11, boss_cooldown = 8, first = { 1.5, 3.0 }, flight = 0.45,
        kinds = {
            goo = { rate = 0.5, duration = 4, color = { 0.56, 0.68, 0.24 } },
            curse = { attack = 0.6, duration = 4, color = { 0.62, 0.30, 0.82 } },
        },
        casters = {
            mid_rusher = "goo", mid_tank = "goo", mid_artillery = "curse",
            mid_vanguard = "goo", mid_raider = "curse", mid_hexer = "curse", mid_stalker = "goo",
            gatekeeper_golem = "goo", greed_raider = "curse", abyss_necromancer = "curse", rift_lord = "curse",
        },
    },
    portal = {
        cooldown_mult = 3.0,        -- 레인 쿨타임을 x0.65 로 줄인 만큼 올려 포탈 결투의 버프 주기는 예전(x2.0)과 같다 (최종 결전 격파율 보호)
        warden = { "self_fortify_5s", "ally_shield_3" },
        master = { "self_fortify_5s", "ally_shield_3", "ally_atk_3", "ally_def_3" },
    },
}
