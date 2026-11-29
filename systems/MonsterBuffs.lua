-- systems/MonsterBuffs.lua
-- 몬스터 버프 · 스킬 엔진 (패치 E — 그리기 없음, 수치 data/monster_buffs.lua). 밤 레인 마물(entities/Monster — systems/LaneBuffSkills)과
-- 포탈 결투 보스(systems/PortalBoss)가 같은 함수를 쓴다. 엔티티에 붙는 상태:
--   entity.buffs = { [버프 id] = { time, max } }  — 같은 버프는 겹치지 않고 남은 시간만 새로 잰다
--   entity.skill = { id, state("cooldown" | "ready" | "telegraph"), timer }
-- 버프:  apply · has · update(dt) · consume_shield(1회 방어막 — 있으면 없애고 true) · taken_mult(받는 피해 — 하한 floor) ·
--        dealt_mult(주는 피해) · active_list(아이콘 순서) · dispel_one(방어막부터 하나 해제 — 저스트 가드)
-- 스킬:  give_skill → tick_skill(dt, ctx): cooldown → ready → telegraph(예고) → cast → cooldown. ctx = { rng, allies(entity, radius),
--        engaged(교전 중 — self 스킬), interrupted(경직 — 예고가 끊긴다), portal, cooldown_mult }. 시전하면 "cast" 를 돌려준다
-- 이벤트: "monster:skill_telegraph" { monster, skill, time, x, y, portal } · "monster:skill_cast" { monster, skill, buff, targets, x, y, portal } ·
--         "monster:skill_interrupted" { monster, skill, x, y, portal } (방어막 파괴 "monster:shield_broken" · 해제 "monster:buff_dispelled" 는
--         피해를 적용하는 쪽 — systems/Combat · PortalBoss · PortalCombat — 이 발행한다)

local EventBus = require("core.EventBus")
local BUFFS = require("data.monster_buffs")

local MonsterBuffs = {}

local INTERRUPT_COOLDOWN = 0.5        -- 예고가 끊기면 쿨타임의 이 몫만 다시 기다린다

function MonsterBuffs.apply(entity, id)
    local spec = BUFFS.buffs[id]
    assert(spec ~= nil, "MonsterBuffs: unknown buff '" .. tostring(id) .. "'")
    entity.buffs = entity.buffs or {}
    entity.buffs[id] = { time = spec.duration, max = spec.duration }
    return true
end

function MonsterBuffs.has(entity, id)
    return entity.buffs ~= nil and entity.buffs[id] ~= nil
end

function MonsterBuffs.update(entity, dt)
    local buffs = entity.buffs
    if buffs == nil then
        return
    end
    for _, id in ipairs(BUFFS.order) do
        local buff = buffs[id]
        if buff ~= nil then
            buff.time = buff.time - dt
            if buff.time <= 0 then
                buffs[id] = nil
            end
        end
    end
end

function MonsterBuffs.consume_shield(entity)
    if MonsterBuffs.has(entity, "shield_1hit") then
        entity.buffs.shield_1hit = nil
        return true
    end
    return false
end

-- 받는 피해 배율 (버프 몫만 — 원래 피해의 floor 아래로는 줄지 않는다)
function MonsterBuffs.taken_mult(entity)
    local mult = 1
    for id in pairs(entity.buffs or {}) do
        mult = mult * (BUFFS.buffs[id].taken or 1)
    end
    return math.max(BUFFS.floor, mult)
end

function MonsterBuffs.dealt_mult(entity)
    local mult = 1
    for id in pairs(entity.buffs or {}) do
        mult = mult * (BUFFS.buffs[id].dealt or 1)
    end
    return mult
end

-- 아이콘 순서대로 { id, time, max } 목록
function MonsterBuffs.active_list(entity)
    local list = {}
    for _, id in ipairs(BUFFS.order) do
        local buff = entity.buffs and entity.buffs[id]
        if buff ~= nil then
            list[#list + 1] = { id = id, time = buff.time, max = buff.max }
        end
    end
    return list
end

-- 활성 버프 하나 해제 (data 의 order — 방어막부터). 해제한 버프 id 또는 nil
function MonsterBuffs.dispel_one(entity)
    for _, id in ipairs(BUFFS.order) do
        if MonsterBuffs.has(entity, id) then
            entity.buffs[id] = nil
            return id
        end
    end
    return nil
end

-- delay: 첫 시전까지 (생략하면 스킬의 first 범위에서 rng 로)
function MonsterBuffs.give_skill(entity, id, rng, delay)
    local skill = BUFFS.skills[id]
    assert(skill ~= nil, "MonsterBuffs: unknown skill '" .. tostring(id) .. "'")
    entity.skill = { id = id, state = "cooldown", timer = delay or rng:float(skill.first[1], skill.first[2]) }
    return entity.skill
end

local function emit(event, entity, ctx, extra)
    local payload = { monster = entity, skill = entity.skill.id, x = entity.x, y = entity.y, portal = ctx.portal }
    for key, value in pairs(extra or {}) do
        payload[key] = value
    end
    EventBus.emit(event, payload)
end

-- 시전 대상: allies = 반경 안 다른 아군 중 무작위 count 마리 (없으면 자신) · self = 자신
function MonsterBuffs.targets(entity, skill, ctx)
    if skill.target ~= "allies" then
        return { entity }
    end
    local pool = ctx.allies and ctx.allies(entity, skill.radius) or {}
    if #pool == 0 then
        return { entity }
    end
    ctx.rng:shuffle(pool)
    local picked = {}
    for i = 1, math.min(skill.count, #pool) do
        picked[i] = pool[i]
    end
    return picked
end

local function can_cast(entity, skill, ctx)
    if skill.target == "self" then
        return ctx.engaged or (skill.hp_trigger ~= nil and entity.hp <= entity.max_hp * skill.hp_trigger)
    end
    return true
end

function MonsterBuffs.tick_skill(entity, dt, ctx)
    local state = entity.skill
    if state == nil or entity.dead then
        return nil
    end
    local skill = BUFFS.skills[state.id]
    state.since = (state.since or math.huge) + dt          -- 마지막 시전 뒤 지난 초 (시전 빛줄기 — ui/BuffIcons)
    if state.state == "cooldown" then
        state.timer = state.timer - dt
        if state.timer <= 0 then
            state.state = "ready"
        end
    end
    if state.state == "ready" and can_cast(entity, skill, ctx) then
        state.state, state.timer = "telegraph", skill.telegraph
        emit("monster:skill_telegraph", entity, ctx, { time = skill.telegraph })
        return "telegraph"
    end
    if state.state ~= "telegraph" then
        return nil
    end
    if ctx.interrupted then
        state.state, state.timer = "cooldown", skill.cooldown * INTERRUPT_COOLDOWN
        emit("monster:skill_interrupted", entity, ctx)
        return "interrupted"
    end
    state.timer = state.timer - dt
    if state.timer > 0 then
        return nil
    end
    local targets = MonsterBuffs.targets(entity, skill, ctx)
    for _, target in ipairs(targets) do
        MonsterBuffs.apply(target, skill.buff)
    end
    state.state, state.timer = "cooldown", skill.cooldown * (ctx.cooldown_mult or 1)
    state.last_targets, state.since = targets, 0
    emit("monster:skill_cast", entity, ctx, { buff = skill.buff, targets = targets })
    return "cast"
end

-- 예고 진행 몫 0~1 (시전 링 — ui/BuffIcons), 예고 중이 아니면 nil
function MonsterBuffs.telegraph_progress(entity)
    local state = entity.skill
    if state == nil or state.state ~= "telegraph" then
        return nil
    end
    local total = BUFFS.skills[state.id].telegraph
    return 1 - math.max(0, state.timer) / total
end

return MonsterBuffs
