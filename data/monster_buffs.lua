-- data/monster_buffs.lua
-- 몬스터 버프 · 스킬 (패치 E — 규칙 systems/MonsterBuffs · 밤 레인 systems/LaneBuffSkills · 포탈 보스 systems/PortalBoss,
-- 그림 ui/BuffIcons, 문구 data/locales/<언어>/combat.lua 의 buffs.*). 로직 없음.
--   buffs  : 몸에 걸리는 버프 4종. 같은 버프는 겹치지 않고 남은 시간만 새로 잰다.
--     duration = 지속(초) · taken = 받는 피해 배율 · dealt = 주는 피해(방벽 · 균열탄 · 포탈 공격) 배율 · shield = 다음 피격 1회 흡수
--     color = 아이콘 · 테두리 색
--   floor  : 버프로 줄어드는 받는 피해의 하한 (원래 피해의 몫 — def_x2 와 self_fortify 가 겹쳐도 무적이 되지 않게)
--   skills : 몬스터 스킬 4종 — ready → telegraph(예고 초) → cast → cooldown. first = 처음 시전까지 (등장 뒤 초 범위),
--     target = "allies"(반경 radius 안의 다른 아군 중 무작위 count 마리 — 없으면 자신) | "self",
--     hp_trigger = 자신 체력이 이 몫 이하면 바로 시전 (self 스킬), unlock = 이 일차부터 밤 레인에 나온다
--   lane   : 밤 레인 배정 — carriers = 종류마다 지닐 수 있는 스킬 (등장할 때 share 확률로 지니고 나온다:
--     해금 일차에 from → full_day 에 to), headliners = 우두머리(중간 보스 · 월말 대보스)는 해금 뒤 언제나 지닌다
--   portal : 포탈 결투 보스가 차례로 쓰는 스킬 (아군이 없으니 자신에게 — 저스트 가드에 성공하면 활성 버프 1개가 풀린다)
--   icon_dir : assets/ui/buffs/<id>.png 가 있으면 그 그림, 없으면 벡터 심볼 (ui/BuffIcons)

return {
    enabled = true,
    floor = 0.25,
    icon_dir = "assets/ui/buffs",
    order = { "shield_1hit", "atk_x2", "def_x2", "self_fortify" },
    buffs = {
        shield_1hit = { duration = 8, shield = true, color = { 0.36, 0.92, 0.86 } },
        atk_x2 = { duration = 5, dealt = 2, color = { 0.96, 0.32, 0.22 } },
        def_x2 = { duration = 5, taken = 0.5, color = { 0.62, 0.72, 0.92 } },
        self_fortify = { duration = 5, taken = 0.5, color = { 0.94, 0.74, 0.30 } },
    },
    skills = {
        ally_shield_3 = { buff = "shield_1hit", target = "allies", count = 3, radius = 170, cooldown = 9, first = { 0.8, 2.0 },
            telegraph = 0.6, unlock = 10 },
        ally_atk_3 = { buff = "atk_x2", target = "allies", count = 3, radius = 170, cooldown = 11, first = { 1.0, 2.4 },
            telegraph = 0.6, unlock = 14 },
        ally_def_3 = { buff = "def_x2", target = "allies", count = 3, radius = 170, cooldown = 11, first = { 1.0, 2.4 },
            telegraph = 0.6, unlock = 18 },
        self_fortify_5s = { buff = "self_fortify", target = "self", cooldown = 12, first = { 1.5, 3.0 }, hp_trigger = 0.65,
            telegraph = 0.6, unlock = 8 },
    },
    lane = {
        carriers = {
            slime = "ally_shield_3", goblin = "ally_atk_3", mid_artillery = "ally_def_3",
            ogre = "self_fortify_5s", shield_bearer = "self_fortify_5s", mid_tank = "self_fortify_5s",
        },
        share = { from = 0.08, to = 0.20, full_day = 30 },      -- 200회 시뮬: 0.10 → 0.30 은 브로커 · 스승의 흔적 3~5개월 차를 너무 깎았다
        headliners = {
            mid_vanguard = "ally_atk_3", mid_raider = "self_fortify_5s", mid_hexer = "ally_def_3", mid_stalker = "ally_shield_3",
            gatekeeper_golem = "self_fortify_5s", greed_raider = "self_fortify_5s", abyss_necromancer = "ally_shield_3",
            rift_lord = "self_fortify_5s",
        },
    },
    portal = {
        cooldown_mult = 2.0,        -- 1.4 면 스승의 공격 2배 · 방어 2배가 자주 돌아 최종 결전 격파율이 82 → 60% 대로 떨어졌다
        warden = { "self_fortify_5s", "ally_shield_3" },
        master = { "self_fortify_5s", "ally_shield_3", "ally_atk_3", "ally_def_3" },
    },
}
