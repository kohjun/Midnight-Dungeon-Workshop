-- tools/SmokePatchDFilm.lua
-- 패치 D-2 몸놀림 필름 (--shots 일 때만 smoke_d2_motion.png): 위 줄 = 주인공 대기 → 선딜 → 타격 → 후딜 → 대기,
-- 가운데 줄 = 고블린 · 오우거 보행 사이클 5컷(실제로 움직인 거리로 걷는다), 아래 줄 = 처치 잔상 4컷. 눈으로 보는 검수용.

local SmokePatchDFilm = {}

local DT = 1 / 60

-- ui/LaneHero.draw 와 같은 변환(발 중심 축 기울기 · 짓눌림)으로 한 컷
local function hero_frame(LaneHeroArt, m, x, y, height)
    love.graphics.push()
    love.graphics.translate(x, y + m.hop)
    love.graphics.rotate(m.tilt)
    love.graphics.scale(m.sx, m.sy)
    love.graphics.translate(-x, -(y + m.hop))
    LaneHeroArt.figure(m.sprite, x, y + m.hop, height, 1, { dx = m.dx, facing = 1 })
    love.graphics.pop()
end

local function monster_frame(motion, monster, x, y, pose_fn)
    local SpriteCatalog, SpriteBank = require("ui.SpriteCatalog"), require("ui.SpriteBank")
    local image, art = SpriteCatalog.monster_image(monster)
    local pose = pose_fn()
    local r = monster.radius * require("data.layout").night.sprite_scale
    if image ~= nil then
        SpriteBank.draw_monster(image, monster, x, y, r * require("ui.LaneView").SPRITE_SCALE, { 1, 1, 1 }, pose.flash, art, pose)
    else
        love.graphics.setColor(0.6, 0.5, 0.4, pose.alpha or 1)
        love.graphics.circle("fill", x + (pose.dx or 0), y + (pose.dy or 0), r)
    end
end

function SmokePatchDFilm.render(shots)
    if not shots then
        return
    end
    local K = require("tools.SmokeTraceBattle").kit
    local LaneHeroArt, LaneHeroMotion = require("ui.LaneHeroArt"), require("ui.LaneHeroMotion")
    local EntityMotion, Monster = require("ui.EntityMotion"), require("entities.Monster")
    local EventBus, ANIM = require("core.EventBus"), require("data.animations")
    local M = ANIM.hero.motion
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local motion = EntityMotion(require("ui.Effects")(), w)
    local scale = require("data.layout").night.field_scale
    local goblin, ogre = Monster("goblin", 900, 300, 1, 0.3, 1, scale), Monster("ogre", 900, 300, 1, 0.3, 1, scale)
    local combat = { monsters = { goblin, ogre } }
    K.render("smoke_d2_motion.png", true, function()
        love.graphics.clear(0.12, 0.11, 0.12, 1)
        local hero, ai, left = LaneHeroMotion(), { x = 0, facing = 1 }, 1
        local source = { next_strike_in = function() return left end }
        local shots_at = { { "ready", 0 }, { "windup", M.windup * 0.8 }, { "strike", M.strike * 0.7 }, { "recover", M.recover * 0.3 },
            { "recover", M.recover * 0.8 } }
        for i, step in ipairs(shots_at) do
            hero:reset(0)
            left = 1
            hero:update(DT, ai, source)
            if step[1] == "windup" then
                left = M.windup - step[2]
                hero:update(DT, ai, source)
            elseif step[1] ~= "ready" then
                hero:strike()
                hero:update(step[1] == "strike" and step[2] or M.strike + 0.001, ai, source)
                if step[1] == "recover" then
                    hero:update(step[2], ai, source)
                end
            end
            hero_frame(LaneHeroArt, hero:pose(300, 4), 120 + (i - 1) * 240, 220, 150)
        end
        for i = 1, 5 do                                                 -- 보행: 고블린 위 · 오우거 아래 반 칸
            for _ = 1, 9 do
                goblin.x, ogre.x = goblin.x - goblin.speed * DT, ogre.x - ogre.speed * DT
                motion:update(DT, combat)
            end
            monster_frame(motion, goblin, 120 + (i - 1) * 240, 380, function() return motion:pose(goblin, i * 0.1) end)
            monster_frame(motion, ogre, 200 + (i - 1) * 240, 410, function() return motion:pose(ogre, i * 0.1) end)
        end
        EventBus.emit("combat:monster_killed", { monster = goblin, gold = 0, x = goblin.x, y = goblin.y })
        local ghost = motion:ghosts()[1]
        for i = 1, 4 do
            ghost.t = ANIM.death.time * (i - 1) / 4
            monster_frame(motion, goblin, 160 + (i - 1) * 300, 600, function() return motion:ghost_pose(ghost, 1) end)
        end
    end)
    motion:destroy()
    w:destroy()
end

return SmokePatchDFilm
