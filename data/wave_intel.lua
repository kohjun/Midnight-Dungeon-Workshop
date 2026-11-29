-- data/wave_intel.lua
-- 낮 웨이브 제보 (systems/WaveIntel · 낮 공방 배지 ui/WaveIntelView, 문구 data/locales/<언어>/intel.lua 의 intel.*). 로직 없음.
-- 그날 밤 웨이브 표(systems/WaveSpawner:plan — 실제 밤과 같은 생성자 · 같은 표, 난수 없음)의 예상 마릿수로 특성을 고른다.
--   groups  : 특성별 몬스터 id (data/enemies.lua 의 monster_order)
--   traits  : 검사 순서 — 그 특성의 예상 비중이 share 이상이면 채택 (count 가 있으면 예상 마릿수 기준). 처음 맞는 하나가 주 특성,
--             그다음 맞는 하나(있으면)가 부 특성. advice = 권장 키워드 id. 아무것도 맞지 않으면 fallback
--   headliner: 우두머리 밤 — 대보스 · 중간 보스 패턴별 권장 키워드 (data/enemies.lua 의 pattern)
--   top     : 툴팁에 보이는 예상 구성 상위 몬스터 수
--   resist  : 속성 저항 개체(systems/MonsterResist.forecast)의 한 속성 비중(전체 마릿수 대비)이 share 이상이면 배지에 "{속성} 저항 우세"

return {
    groups = {
        heavy = { "ogre", "shield_bearer", "mid_tank" },
        swift = { "goblin", "shadow_assassin", "mid_rusher" },
        artillery = { "mid_artillery" },
        swarm = { "slime" },
    },
    traits = {
        { id = "heavy", share = 0.30, advice = "pierce" },
        { id = "swift", share = 0.40, advice = "rapid" },
        { id = "artillery", count = 1.5, advice = "intercept" },
        { id = "swarm", share = 0.55, advice = "area" },
    },
    fallback = { id = "mixed", advice = "balanced" },
    headliner = {
        boss = { web = "web", greed = "burst", necro = "area", rift = "mixed_damage", lord = "burst" },
        midboss = { vanguard = "pierce", dash = "rapid", hex = "burst", stalker = "area" },
    },
    top = 4,
    resist = { share = 0.2 },
}
