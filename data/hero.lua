-- data/hero.lua
-- 주인공(공방주) 수치 (순수 데이터). 장비창 · 스탯 합산은 systems/HeroEquip · systems/HeroStats, 밤 전투 연동은 systems/HeroCombat.
-- 방어구 스탯은 data/armors.lua, 문구는 로케일 hero.* (data/locales/<언어>/hero.lua).
--   slots   : 장비창 칸 순서 = Inventory "hero" 영역의 1~4번 (무기 · 투구 · 갑옷 · 신발)
--   base    : 장비가 없을 때의 기본 스탯. move_speed 는 배율(1 = 기본), roll_* 은 포탈 결투장(2단계)의 구르기
--   caps    : 합산 상한 (강화·등급 배율이 겹쳐도 넘지 않는다)
--   weapon  : attack_share = 장착 무기 공격력 중 주인공의 근접 타격에 실리는 몫 (진열장 사격보다 약하다 — 문 앞 최후 방어선)
--   melee   : 일반 밤 레인 근접 타격 — interval 초마다(이동속도 보너스의 speed_share 만큼 간격이 줄어든다) 손이 닿는 마물을 친다.
--             장착 무기의 휘두르기 속도 = (무기 fire_rate / rate_ref)^rate_share (rate_min~rate_max) 배로 간격을 더 줄인다
--             (가벼운 연사 무기는 빠르게, 무거운 무기는 느리게 — 원거리 무기도 밤 레인에서는 근접으로 휘두른다)
--             range = 반격 · 방벽 앞 판정 거리(px, field_scale 적용 전)
--   lane    : 일반 밤 레인의 주인공 (systems/LaneHeroAI) — 근접으로만 친다 (원거리 무기도 밤 레인에서는 근접).
--             밤이 시작되면 공방 문 안쪽(door)에서 home 까지 걸어 나온 뒤(exit_speed 배), 포탈 쪽으로 천천히 전진한다(advance 배 —
--             전선 front = 조준 구역 끝에서 이만큼 앞까지). 앞뒤 engage px 안에 마물이 들어오면 멈춰 다가가(speed px/s × 이동속도 배율)
--             손이 닿으면(reach) 친다. 마물이 주인공을 지나쳐 방벽에 붙어 치기 시작하면(systems/WallSiege) 무엇보다 먼저 그 마물에게
--             달려 돌아간다 (가장 가까운 것부터). 다 처리하면 그 자리에서 다시 전진한다. stagger = 타격 경직(초, 몬스터 저항만큼 짧다).
--             guard_range = 이만큼 방벽 가까이 있을 때만 방벽 피격을 막고 반격한다. 몬스터는 주인공을 노리지 않는다(주인공은 피격되지 않는다)
--   guard   : 방벽이 맞을 때 주인공이 막는 비율 = 방어력 × per_defense (상한 max)
--   counter : 방벽이 맞은 직후의 반격 — range 안의 가장 앞선 마물에게 공격력 × (base + 이동속도 보너스 × per_speed)
--   wear    : 장착 장비 마모 — data/durability.lua 의 wear.per_second 대비 배율(per_second) · 타격 1회(per_strike = per_shot 배율,
--             레인을 누비며 자주 치므로 예전보다 낮다)
--             · 방어 1회당 방어구 %p(per_block). 과부하 가속은 받지 않는다 (과부하는 진열장 회로를 몰아붙인다)
--   skills  : 액티브 스킬 3종 — Q = 장착 무기(피해 속성별) · E = 장착 갑옷(data/armors.lua 의 skill) · R = 공방주 과부하 각성.
--             cooldown 은 기본 쿨타임(초, 투구의 쿨타임 감소가 줄인다) · power 는 공격력 배율. 포탈 원정 결투에서 발동한다
--             (실전 효과 data/portal_combat.lua 의 skills, systems/PortalSkills)

return {
    slots = { "weapon", "helmet", "chest", "boots" },

    base = {
        max_hp = 100, attack = 4, defense = 0, crit = 0.05, crit_mult = 1.8,
        move_speed = 1.0, roll_cooldown = 1.0, roll_invuln = 0.26, resist = 0, cooldown = 0,
    },
    caps = { crit = 0.6, defense = 60, resist = 0.8, cooldown = 0.5, move_speed = 2.0, roll_cooldown_min = 0.4 },

    weapon = { attack_share = 0.4 },
    melee = { range = 95, interval = 1.1, speed_share = 0.5, rate_ref = 1.0, rate_share = 0.6, rate_min = 0.8, rate_max = 1.3 },
    lane = { home = 46, door = -26, exit_speed = 0.6, speed = 230, advance = 0.2, front = 40, reach = 60, engage = 110,
        stagger = 0.45, guard_range = 150 },
    guard = { per_defense = 0.006, max = 0.3 },
    counter = { base = 0.35, per_speed = 0.8 },          -- 반격: 손이 닿는(lane.reach) 마물에게만 (원거리 없음)
    wear = { per_second = 0.35, per_strike = 0.6, per_block = 0.15 },

    skills = {
        weapon = {                                   -- Q: 장착 무기의 피해 속성 (저주 무기는 curse)
            fire = { id = "ember_smash", cooldown = 8, power = 2.4 },
            lightning = { id = "chain_surge", cooldown = 7, power = 1.6 },
            frost = { id = "frost_cleave", cooldown = 9, power = 1.8 },
            physical = { id = "crushing_blow", cooldown = 8, power = 2.8 },
            curse = { id = "blood_brand", cooldown = 10, power = 3.2 },
        },
        unarmed = { id = "bare_swing", cooldown = 6, power = 1.5 },       -- Q: 무기 없음
        bare_chest = { id = "steady_breath", cooldown = 20 },             -- E: 갑옷 없음
        overdrive = { id = "overdrive_awakening", cooldown = 45, duration = 6, power = 1.5 },     -- R: 공방주 과부하 각성
    },
}
