-- data/battle_anim.lua
-- 2D 격자 스프라이트 시트 애니메이션 규격 (재생 상태 systems/SheetAnimPlayer · 그리기 ui/SheetAtlas, 그림 규격 _research/battle_anim_spec.md).
-- assets/anim/<file> 이 있으면 그 시트를 재생하고, 없거나 · 규격이 안 맞거나 · --missing-assets 면 호출 측이 지금의 코드 모션으로 그린다. 로직 없음.
-- 시트마다 defaults 위에 바뀐 값만 적는다 (SheetAnimPlayer.spec(id) 가 defaults 로 빈 칸을 채워 읽는다):
--   file        : dir 안의 PNG 이름 (경로 = dir .. "/" .. file)
--   cols · rows : 격자 칸 수 — 칸 순서는 왼쪽 위가 1, 왼쪽 → 오른쪽, 다음 줄 (6 x 5 = 30 표준, 8 x 4 같은 다른 격자도 된다)
--   frame_count : 실제 프레임 수 (<= cols x rows, 남는 칸은 비워 둔다)
--   fps · loop  : 초당 프레임 · 반복(true) / 한 번(false — 마지막 프레임에서 멈추고 done)
--   frame_w · frame_h : 한 칸 픽셀 — 시트가 정확히 cols x frame_w · rows x frame_h 가 아니면(또는 너비 > max_width) 쓰지 않는다
--   anchor      : 발 중심 { x, y } (칸 안 0~1) — x 가 그리기 기준점, y 는 baseline 이 없을 때만
--   baseline    : 칸 위에서 땅선(발바닥)까지 px — 모든 프레임이 같은 땅선을 밟는다 (anchor.y x frame_h 와 같게)
--   scale       : 그리기 배율 — 호출 측이 opts.size(코드 몸체를 그리는 긴 변 px)를 주면 칸 긴 변 = size x scale,
--                 안 주면 칸 px x scale (그 위에 opts.scale · sx · sy 를 곱한다)
--   flip        : 그림이 코드가 기대하는 방향의 반대를 보면 true (주인공 = 오른쪽(포탈) · 몬스터 = 왼쪽(방벽)을 봐야 한다)
--   events      : { [프레임] = "이름" | { "이름", … } } — 그 프레임에 들어서는 순간 한 번 (SheetAnimPlayer:consume_events)
-- fps · scale 은 처음 값이다 — 그림이 들어오면 사람이 보고 고른다 (마감 원칙 4).

local STEPS = { [8] = "step", [23] = "step" }   -- 걷기 30프레임 = 두 걸음 (무거운 몬스터의 먼지 · 쿵)
local STRIKE = { [13] = "hit" }                 -- 주인공 망치 내려찍기가 닿는 프레임
local GUARD = { [5] = "guard" }                 -- 주인공 방패 파동이 터지는 프레임
local BITE = { [14] = "hit" }                   -- 몬스터 방벽 공격이 닿는 프레임
local FALL = { [18] = "fall" }                  -- 쓰러진 몸이 땅에 닿는 프레임
local BOSS_CELL = { x = 0.5, y = 0.9375 }       -- 192 칸의 발 중심 (baseline 180)

return {
    dir = "assets/anim",
    max_width = 4096,
    defaults = {
        cols = 6, rows = 5, frame_count = 30, fps = 30, loop = true,
        frame_w = 160, frame_h = 160, anchor = { x = 0.5, y = 0.9375 }, baseline = 150,
        scale = 1.15, flip = false,
    },
    -- 밤 레인에서 고르는 규칙 (ui/SheetBodies — 시트가 있을 때만): moving = 이보다 빠르면(px/초) 걷는 클립 /
    -- hurt_share = 최대 체력의 이 몫 이상을 한 번에 잃으면(또는 경직) 피격 클립 · hurt_time = 그 길이(초) · hurt_gap = 다시 시작하는 최소 간격
    play = { moving = 12, hurt_share = 0.25, hurt_time = 0.5, hurt_gap = 0.6 },
    -- 만드는 순서 (앞일수록 먼저 — 화면에 늘 있거나 가장 많이 보이는 것부터, _research/battle_anim_spec.md)
    order = {
        "hero_idle", "hero_walk", "hero_run", "hero_attack",                       -- 1 주인공 (매 밤 화면 가운데)
        "goblin_walk", "goblin_attack", "goblin_hit", "goblin_death",              -- 2 초반 물량 몬스터
        "slime_walk", "slime_attack", "slime_hit", "slime_death",
        "hero_block", "hero_hit",                                                  -- 3 주인공 반응
        "skeleton_walk", "skeleton_attack", "skeleton_hit", "skeleton_death",      -- 4 중반 몬스터
        "ogre_walk", "ogre_attack", "ogre_hit", "ogre_death",
        "shield_bearer_walk", "shield_bearer_attack", "shield_bearer_hit", "shield_bearer_death",
        "shadow_assassin_walk", "shadow_assassin_attack", "shadow_assassin_hit", "shadow_assassin_death",
        "mid_rusher_walk", "mid_rusher_attack", "mid_rusher_hit", "mid_rusher_death",   -- 5 중간급 대표
        "gatekeeper_golem_walk", "gatekeeper_golem_attack", "gatekeeper_golem_hit", "gatekeeper_golem_death",   -- 6 월말 대보스
        "greed_raider_walk", "greed_raider_attack", "greed_raider_hit", "greed_raider_death",
        "abyss_necromancer_walk", "abyss_necromancer_attack", "abyss_necromancer_hit", "abyss_necromancer_death",
        "rift_lord_walk", "rift_lord_attack", "rift_lord_hit", "rift_lord_death",
    },
    sheets = {
        -- 주인공 (ui/LaneHero — 오른쪽 = 포탈을 본다, 왼쪽으로 달릴 때는 코드가 뒤집는다)
        hero_idle = { file = "hero_idle.png", fps = 15 },
        hero_walk = { file = "hero_walk.png", events = { [1] = "step", [16] = "step" } },
        hero_run = { file = "hero_run.png", events = { [1] = "step", [16] = "step" },
            frame_w = 192, frame_h = 192, baseline = 180, scale = 192 / 140 },
        hero_attack = { file = "hero_attack.png", loop = false, events = STRIKE, fps = 75,
            frame_w = 240, frame_h = 240, baseline = 220, anchor = { x = 0.45, y = 220 / 240 }, scale = 240 / 154 },
        hero_block = { file = "hero_block.png", loop = false, events = GUARD, fps = 60 },
        hero_hit = { file = "hero_hit.png", loop = false, fps = 60 },

        -- 레인 몬스터 (왼쪽 = 방벽을 본다). 중간 보스 4종은 data/enemies.lua 의 sprite 로 이 시트를 다시 쓴다
        goblin_walk = { file = "goblin_walk.png", events = STEPS },
        goblin_attack = { file = "goblin_attack.png", loop = false, events = BITE },
        goblin_hit = { file = "goblin_hit.png", loop = false, fps = 60 },
        goblin_death = { file = "goblin_death.png", loop = false, events = FALL },
        slime_walk = { file = "slime_walk.png", events = STEPS },
        slime_attack = { file = "slime_attack.png", loop = false, events = BITE },
        slime_hit = { file = "slime_hit.png", loop = false, fps = 60 },
        slime_death = { file = "slime_death.png", loop = false, events = FALL },
        skeleton_walk = { file = "skeleton_walk.png", events = STEPS },
        skeleton_attack = { file = "skeleton_attack.png", loop = false, events = BITE },
        skeleton_hit = { file = "skeleton_hit.png", loop = false, fps = 60 },
        skeleton_death = { file = "skeleton_death.png", loop = false, events = FALL },
        ogre_walk = { file = "ogre_walk.png", events = STEPS },
        ogre_attack = { file = "ogre_attack.png", loop = false, events = BITE },
        ogre_hit = { file = "ogre_hit.png", loop = false, fps = 60 },
        ogre_death = { file = "ogre_death.png", loop = false, events = FALL },
        shield_bearer_walk = { file = "shield_bearer_walk.png", events = STEPS },
        shield_bearer_attack = { file = "shield_bearer_attack.png", loop = false, events = BITE },
        shield_bearer_hit = { file = "shield_bearer_hit.png", loop = false, fps = 60 },
        shield_bearer_death = { file = "shield_bearer_death.png", loop = false, events = FALL },
        shadow_assassin_walk = { file = "shadow_assassin_walk.png", events = STEPS },
        shadow_assassin_attack = { file = "shadow_assassin_attack.png", loop = false, events = BITE },
        shadow_assassin_hit = { file = "shadow_assassin_hit.png", loop = false, fps = 60 },
        shadow_assassin_death = { file = "shadow_assassin_death.png", loop = false, events = FALL },
        mid_rusher_walk = { file = "mid_rusher_walk.png", events = STEPS },
        mid_rusher_attack = { file = "mid_rusher_attack.png", loop = false, events = BITE },
        mid_rusher_hit = { file = "mid_rusher_hit.png", loop = false, fps = 60 },
        mid_rusher_death = { file = "mid_rusher_death.png", loop = false, events = FALL },

        -- 월말 대보스 4종 (192 칸 — 1152 x 960 시트)
        gatekeeper_golem_walk = { file = "gatekeeper_golem_walk.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, events = STEPS },
        gatekeeper_golem_attack = { file = "gatekeeper_golem_attack.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = BITE },
        gatekeeper_golem_hit = { file = "gatekeeper_golem_hit.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, fps = 60 },
        gatekeeper_golem_death = { file = "gatekeeper_golem_death.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = FALL },
        greed_raider_walk = { file = "greed_raider_walk.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, events = STEPS },
        greed_raider_attack = { file = "greed_raider_attack.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = BITE },
        greed_raider_hit = { file = "greed_raider_hit.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, fps = 60 },
        greed_raider_death = { file = "greed_raider_death.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = FALL },
        abyss_necromancer_walk = { file = "abyss_necromancer_walk.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, events = STEPS },
        abyss_necromancer_attack = { file = "abyss_necromancer_attack.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = BITE },
        abyss_necromancer_hit = { file = "abyss_necromancer_hit.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, fps = 60 },
        abyss_necromancer_death = { file = "abyss_necromancer_death.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = FALL },
        rift_lord_walk = { file = "rift_lord_walk.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, events = STEPS },
        rift_lord_attack = { file = "rift_lord_attack.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = BITE },
        rift_lord_hit = { file = "rift_lord_hit.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, fps = 60 },
        rift_lord_death = { file = "rift_lord_death.png", frame_w = 192, frame_h = 192, anchor = BOSS_CELL, baseline = 180, loop = false, events = FALL },
    },
}
