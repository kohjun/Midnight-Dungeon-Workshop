-- systems/PortalStyle.lua
-- 포탈 결투의 실시간 스타일 등급 D → C → B → A → S (systems/PortalCombat 이 소유 — combat.style, 수치 data/portal_combat.lua 의 style).
--   점수(score 0 ~ max)가 thresholds 를 넘을 때마다 한 등급씩 오른다. 올리는 것: 기본 타격(콤보 단계마다 덤) · 스킬 · 저스트 가드 ·
--   투사체 반사 · 공명 필살기 발동과 영체 적중 · 무피격 유지(마지막 피격 뒤 clean.after 초부터 초당 덤).
--   내리는 것: 피격(hit) = 등급 hurt.drop 단계(최대 HP 의 heavy_ratio 이상이면 heavy 단계) 하락 — 그 등급의 바닥 점수로 /
--   비전투(마지막으로 피해를 준 뒤 decay.after 초)부터 초당 감쇠.
--   결과 = 보스를 쓰러뜨린 순간의 등급(final), 최고 등급(peak). reward_mult() = 그 등급의 승리 보상 배율.
-- 이벤트: "portal:style_rank" { rank, previous, up } — 등급이 바뀌는 순간 (연출 · 효과음)

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local PORTAL = require("data.portal_combat")

local PortalStyle = Class:extend()

local SPEC = PORTAL.style
local RANKS, LIMITS = SPEC.ranks, SPEC.thresholds

function PortalStyle:new()
    self.score, self.index, self.peak = 0, 1, 1
    self.since_hit, self.since_deal = 0, 0
    self.final = nil
end

-- 지금 등급 글자 · 번호(1 = D … 5 = S)
function PortalStyle:rank()
    return RANKS[self.index], self.index
end

-- 다음 등급까지 채운 비율 0~1 (S 면 max 까지)
function PortalStyle:progress()
    local low, high = LIMITS[self.index], LIMITS[self.index + 1] or SPEC.max
    return math.max(0, math.min(1, (self.score - low) / math.max(1, high - low)))
end

function PortalStyle:_settle_rank()
    local index = 1
    for i, limit in ipairs(LIMITS) do
        if self.score >= limit then
            index = i
        end
    end
    if index ~= self.index then
        local previous = self.index
        self.index, self.peak = index, math.max(self.peak, index)
        EventBus.emit("portal:style_rank", { rank = RANKS[index], previous = RANKS[previous], up = index > previous })
    end
end

-- 점수 덤 (kind = data 의 gain 키, times 배)
function PortalStyle:add(kind, times)
    if self.final ~= nil then
        return
    end
    self.score = math.min(SPEC.max, self.score + (SPEC.gain[kind] or 0) * (times or 1))
    self:_settle_rank()
end

-- 보스에게 피해를 줬다 (source: "attack" | "skill" | "parry" | "resonance" | "guard" | "shock" …)
function PortalStyle:on_strike(source, combo)
    self.since_deal = 0
    if source == "attack" then
        self:add("attack")
        self:add("combo", math.max(0, (combo or 1) - 1))
    elseif source == "skill" then
        self:add("skill")
    elseif source == "parry" then
        self:add("reflect")
    elseif source == "resonance" then
        self:add("spirit")
    end
end

-- 피격: 등급 1~2 단계 하락 (그 등급의 바닥 점수로)
function PortalStyle:on_hurt(damage, max_hp)
    if self.final ~= nil then
        return
    end
    self.since_hit = 0
    local drop = damage >= max_hp * SPEC.hurt.heavy_ratio and SPEC.hurt.heavy or SPEC.hurt.drop
    local index = math.max(1, self.index - drop)
    self.score = math.min(self.score, LIMITS[index])
    self:_settle_rank()
end

function PortalStyle:update(dt)
    if self.final ~= nil then
        return
    end
    self.since_hit, self.since_deal = self.since_hit + dt, self.since_deal + dt
    if self.since_hit >= SPEC.clean.after then
        self.score = math.min(SPEC.max, self.score + SPEC.clean.per_second * dt)
    end
    if self.since_deal >= SPEC.decay.after then
        self.score = math.max(0, self.score - SPEC.decay.per_second * dt)
    end
    self:_settle_rank()
end

-- 결투가 끝나는 순간 등급을 굳힌다
function PortalStyle:finish()
    self.final = self.final or RANKS[self.index]
    return self.final
end

-- 등급의 승리 보상 배율 (생략하면 굳힌 등급 · 지금 등급)
function PortalStyle.reward_mult_of(rank)
    return SPEC.reward_mult[rank] or 1
end

function PortalStyle:reward_mult()
    return PortalStyle.reward_mult_of(self.final or RANKS[self.index])
end

-- 등급 비교 (높을수록 큰 수, 모르는 등급 0)
function PortalStyle.order(rank)
    for i, value in ipairs(RANKS) do
        if value == rank then
            return i
        end
    end
    return 0
end

return PortalStyle
