-- systems/MonsterBuffs.lua
-- 몬스터 버프 · 스킬 엔진 (패치 E — 그리기 없음, 수치 data/monster_buffs.lua). 밤 레인 마물(entities/Monster — systems/LaneBuffSkills)과
-- 포탈 결투 보스(systems/PortalBoss)가 같은 함수를 쓴다. 엔티티에 붙는 상태:
--   entity.buffs = { [버프 id] = { time, max } }  — 같은 버프는 겹치지 않고 남은 시간만 새로 잰다
--   entity.skill = { id, state("cooldown" | "ready" | "telegraph"), timer }
-- 버프:  apply(체력 증가는 최대 체력 · 체력을 함께 늘린다) · has · update(dt — 풀리면 늘어난 최대 체력을 되돌린다) ·
--        consume_shield(1회 방어막 — 있으면 없애고 true) · taken_mult(받는 피해 — 피해 감소 · 방어력 증가, 하한 floor) ·
--        defense(버프 방어력 몫 — 툴팁) · dealt_mult(주는 피해) · active_list(아이콘 순서) · dispel_one(방어막부터 하나 해제 — 저스트 가드)
-- 스킬:  give_skill → tick_skill(dt, ctx): cooldown → ready → telegraph(예고) → cast → cooldown (첫 시전은 등장하자마자 — data 의 first,
--        그 뒤 쿨타임마다). ctx = { rng, allies(entity, radius), interrupted(경직 — 예고가 끊긴다), portal, cooldown_mult }.
--        시전하면 "cast" 를 돌려준다
-- 이벤트: "monster:skill_telegraph" { monster, skill, time, x, y, portal } · "monster:skill_cast" { monster, skill, buff, targets, x, y, portal } ·
--         "monster:skill_interrupted" { monster, skill, x, y, portal } (방어막 파괴 "monster:shield_broken" · 해제 "monster:buff_dispelled" 는
--         피해를 적용하는 쪽 — systems/Combat · PortalBoss · PortalCombat — 이 발행한다)

local EventBus = require("core.EventBus")
local BUFFS = require("data.monster_buffs")

local MonsterBuffs = {}

local INTERRUPT_COOLDOWN = 0.5        -- 예고가 끊기면 쿨타임의 이 몫만 다시 기다린다

-- 체력 증가(hp_mult): 걸리는 순간 최대 체력과 체력을 함께 늘리고(added 에 남긴다), 같은 버프를 다시 받으면 시간만 새로 잰다
function MonsterBuffs.apply(entity, id)
    local spec = BUFFS.buffs[id]
    assert(spec ~= nil, "MonsterBuffs: unknown buff '" .. tostring(id) .. "'")
    entity.buffs = entity.buffs or {}
    local buff = entity.buffs[id]
    if buff ~= nil then
        buff.time, buff.max = spec.duration, spec.duration
        return true
    end
    buff = { time = spec.duration, max = spec.duration }
    if spec.hp_mult ~= nil and entity.max_hp ~= nil and entity.hp ~= nil then
        buff.added = entity.max_hp * (spec.hp_mult - 1)
        entity.max_hp, entity.hp = entity.max_hp + buff.added, entity.hp + buff.added
    end
    entity.buffs[id] = buff
    return true
end

function MonsterBuffs.has(entity, id)
    return entity.buffs ~= nil and entity.buffs[id] ~= nil
end

-- 버프 하나를 떼어 낸다 (체력 증가는 늘어난 최대 체력을 되돌리고 체력을 그 안으로)
local function remove(entity, id)
    local buff = entity.buffs[id]
    entity.buffs[id] = nil
    if buff ~= nil and buff.added ~= nil then
        entity.max_hp = math.max(1, entity.max_hp - buff.added)
        entity.hp = math.min(entity.hp, entity.max_hp)
    end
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
                remove(entity, id)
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

-- 받는 피해 배율 (버프 몫만 — 피해 감소 taken · 방어력 증가 defense, 원래 피해의 floor 아래로는 줄지 않는다)
function MonsterBuffs.taken_mult(entity)
    local mult = 1
    for id in pairs(entity.buffs or {}) do
        local spec = BUFFS.buffs[id]
        mult = mult * (spec.taken or 1) * (1 - (spec.defense or 0))
    end
    return math.max(BUFFS.floor, mult)
end

-- 버프로 더해진 방어력 몫 (몬스터 툴팁 방어력 칩)
function MonsterBuffs.defense(entity)
    local total = 0
    for id in pairs(entity.buffs or {}) do
        total = total + (BUFFS.buffs[id].defense or 0)
    end
    return total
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
            remove(entity, id)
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

-- 쿨타임이 끝나면 언제든 시전한다 (포탈에서 나오자마자 첫 시전 — self 스킬도 교전 · 체력과 무관). hp_trigger 가 있는 스킬만 그 몫 이하에서
local function can_cast(entity, skill, ctx)
    if skill.hp_trigger ~= nil then
        return entity.hp <= entity.max_hp * skill.hp_trigger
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
