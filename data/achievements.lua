-- data/achievements.lua
-- 도전과제 24종 (스팀 도전과제와 1:1 — steam = Steamworks 에 등록할 영문 대문자 API 이름, 바꾸지 않는다).
-- relic 이 있는 8종은 달성하면 특수 유물(data/items.lua 의 special 원형)이 영구 해금되어 이후 손님 · 상점에 나온다.
-- 달성 기록은 save_meta.lua (systems/MetaProgression — 기록 id 는 아래 키 그대로라 예전 저장과 호환). 판정은 systems/Achievements,
-- 스팀 전달은 systems/SteamBridge. 이름 · 조건 문구는 로케일 achievements.<id>.
-- 조건 문구의 자리표시자는 이 표의 값으로 채운다 (Achievements.condition_vars: {level} · {cursed} · {gold} · {day} · {percent}).
-- trigger:
--   forge_level         : 용광로 강화 성공으로 level 단계 이상 도달
--   boss_untouched      : 월말 대보스를 그 밤 방벽 피해 없이(저주 대가 제외) 처치 (저장 호환을 위해 id 는 blood_moon 그대로)
--   boss_killed         : boss(월말 대보스 몬스터 id) 처치 — 중간 보스는 세지 않는다
--   boss_killed_cursed  : 진열장에 저주 유물 cursed 개 이상을 둔 채 아무 월말 대보스나 처치
--   gold_held           : 보유 골드 gold 이상 (한 런 안에서)
--   gold_ratio          : 보유 골드가 이번 계약의 상권 독점 기준 × ratio 이상 (지금은 쓰지 않는다 — 판정 코드만 남아 있다)
--   contract_clear      : 계약 승리 (difficulty 가 있으면 그 계약만, 없으면 아무 계약) — 심연 무한 모드의 끝은 세지 않는다
--   ending              : ending(data/endings.lua 의 엔딩 id)을 본다
--   awakened            : 돌파 각성을 +level 이상에서 고른다 (+5 · +8 · +10 돌파)
--   upgrades_maxed      : 공방 개조 트리의 모든 노드를 마지막 단계까지
--   portal_style        : 포탈 결투(boss)를 스타일 등급 rank 로 이긴다 (정예 결전 포함)
--   portal_parry        : 포탈 결투에서 저스트 가드로 되받아친 탄을 보스에게 맞힌다
--   portal_resonance    : 포탈 결투의 보스를 공명 필살기의 영체로 마무리한다
--   endless_day         : 심연 무한 모드에서 day 일차 아침에 닿는다
-- 로직 없음.

return {
    order = {
        "first_clear", "broker_clear", "veteran_clear", "abyss_clear", "monopoly_ending", "true_dawn_ending", "gatekeeper_ending",
        "forge_master", "awaken_5", "awaken_10", "all_upgrades",
        "blood_moon", "cursed_quartet", "tycoon", "golem_slayer", "raider_slayer", "necro_slayer", "rift_slayer",
        "portal_s_warden", "portal_s_master", "portal_parry", "portal_resonance", "endless_70", "endless_100",
    },
    list = {
        first_clear = { steam = "ACH_FIRST_CLEAR", trigger = "contract_clear" },
        broker_clear = { steam = "ACH_BROKER_CLEAR", trigger = "contract_clear", difficulty = "broker" },
        veteran_clear = { steam = "ACH_VETERAN_CLEAR", trigger = "contract_clear", difficulty = "veteran" },
        abyss_clear = { steam = "ACH_ABYSS_CLEAR", trigger = "contract_clear", difficulty = "abyss" },
        monopoly_ending = { steam = "ACH_MONOPOLY", trigger = "ending", ending = "monopoly" },
        true_dawn_ending = { steam = "ACH_TRUE_DAWN", trigger = "ending", ending = "true_dawn" },
        gatekeeper_ending = { steam = "ACH_NEW_GATEKEEPER", trigger = "ending", ending = "new_gatekeeper" },
        forge_master = { steam = "ACH_FORGE_7", relic = "starforge_hammer", trigger = "forge_level", level = 7 },
        awaken_5 = { steam = "ACH_AWAKEN_5", trigger = "awakened", level = 5 },
        awaken_10 = { steam = "ACH_AWAKEN_10", trigger = "awakened", level = 10 },
        all_upgrades = { steam = "ACH_ALL_UPGRADES", trigger = "upgrades_maxed" },
        blood_moon = { steam = "ACH_FLAWLESS_BOSS", relic = "bloodmoon_chalice", trigger = "boss_untouched" },
        cursed_quartet = { steam = "ACH_CURSED_QUARTET", relic = "abyss_crown", trigger = "boss_killed_cursed", cursed = 4 },
        tycoon = { steam = "ACH_TYCOON", relic = "tycoon_ledger", trigger = "gold_held", gold = 3000 },
        golem_slayer = { steam = "ACH_SLAY_GOLEM", relic = "golem_heart", trigger = "boss_killed", boss = "gatekeeper_golem" },
        raider_slayer = { steam = "ACH_SLAY_RAIDER", relic = "raider_sack", trigger = "boss_killed", boss = "greed_raider" },
        necro_slayer = { steam = "ACH_SLAY_NECRO", relic = "necro_codex", trigger = "boss_killed", boss = "abyss_necromancer" },
        rift_slayer = { steam = "ACH_SLAY_RIFT", relic = "rift_prism", trigger = "boss_killed", boss = "rift_lord" },
        portal_s_warden = { steam = "ACH_PORTAL_S_WARDEN", trigger = "portal_style", boss = "warden", rank = "S" },
        portal_s_master = { steam = "ACH_PORTAL_S_MASTER", trigger = "portal_style", boss = "master", rank = "S" },
        portal_parry = { steam = "ACH_PORTAL_PARRY_REFLECT", trigger = "portal_parry" },
        portal_resonance = { steam = "ACH_PORTAL_RESONANCE_FINISH", trigger = "portal_resonance" },
        endless_70 = { steam = "ACH_ENDLESS_70", trigger = "endless_day", day = 70 },
        endless_100 = { steam = "ACH_ENDLESS_100", trigger = "endless_day", day = 100 },
    },
}
