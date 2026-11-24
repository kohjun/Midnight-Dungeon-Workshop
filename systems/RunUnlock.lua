-- systems/RunUnlock.lua
-- 1 · 2 · 3일차 점진적 해금 (수치 data/unlock_schedule.lua — workshop.unlock). 그리기 금지.
--   progressive = true (처음 플레이 · 튜토리얼 런 · 계약서 [1일차부터 모든 기능 열기]를 끈 런): 1일차 낮에는 핵심 루프(손님 호출 →
--     UV · 브러시 감정 → 매입 → 5x5 진열 → 용광로)만 열리고, 1일차 밤 과부하 레버 → 2일차 아침 [길드](의뢰 + 상점) · [의뢰] 핀 게시판
--     → 3일차 아침 방어구 손님 · 주인공 장비창 · [공방 개조] 순으로 열린다. 열릴 때마다 "unlock:opened" { feature, day }.
--   progressive = false (숙련자 · 개발 실행 · 밸런스 시뮬 · 예전 저장): 처음부터 모두 열려 있고 안내도 없다.
--   is_open(feature) · block(feature)(잠겼으면 버튼 비활성 사유 키) · pending_notice()(아직 보지 않은 해금 안내 묶음) ·
--   acknowledge(id) · supply_floor()(길드 상점이 닫힌 동안 UV · 정화수가 이 아래로 줄지 않는다).
--   저장: 평범한 값(progressive · opened · seen)이라 RunSave 하위 시스템으로 그대로 이어진다 — 버전 8 이하 저장은 모두 연다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local SCHEDULE = require("data.unlock_schedule")

local RunUnlock = Class:extend()

function RunUnlock:new(workshop, progressive)
    self._workshop = workshop
    self.progressive = progressive == true
    self.opened, self.seen = {}, {}
    if not self.progressive then
        self:open_all()
    end
    self:refresh("morning")
    EventBus.subscribe("phase:day_started", function()
        self:refresh("morning")
    end, { owner = self, priority = 90 })
    EventBus.subscribe("phase:night_started", function()
        self:refresh("night")
    end, { owner = self, priority = 90 })
end

function RunUnlock:destroy()
    EventBus.unsubscribe_owner(self)
end

-- 모든 기능을 열고 안내도 본 것으로 (숙련자 · 예전 저장)
function RunUnlock:open_all()
    for _, id in ipairs(SCHEDULE.order) do
        self.opened[id] = true
    end
    for _, notice in ipairs(SCHEDULE.notices) do
        self.seen[notice.id] = true
    end
end

-- 일정이 지난 기능을 연다 (at = "morning" | "night" — 지금 시점)
function RunUnlock:refresh(at)
    local day = self._workshop.day
    for _, id in ipairs(SCHEDULE.order) do
        local spec = SCHEDULE.features[id]
        local due = spec.day < day or (spec.day == day and (spec.at == "morning" or at == "night"))
        if due and not self.opened[id] then
            self.opened[id] = true
            EventBus.emit("unlock:opened", { feature = id, day = day })
        end
    end
end

function RunUnlock:is_open(feature)
    return self.opened[feature] == true
end

-- 잠긴 기능이면 버튼 비활성 사유 키 (열려 있으면 nil)
function RunUnlock:block(feature)
    if self:is_open(feature) then
        return nil
    end
    return "unlock.locked." .. feature
end

-- 열린 날 (잠긴 기능의 안내 문구용)
function RunUnlock.opens_on(feature)
    return SCHEDULE.features[feature].day
end

-- 기능이 모두 열렸는데 아직 보지 않은 안내 묶음 (없으면 nil)
function RunUnlock:pending_notice()
    for _, notice in ipairs(SCHEDULE.notices) do
        if not self.seen[notice.id] then
            local ready = true
            for _, id in ipairs(notice.features) do
                ready = ready and self:is_open(id)
            end
            if ready then
                return notice
            end
        end
    end
    return nil
end

function RunUnlock:acknowledge(id)
    self.seen[id] = true
end

-- 길드 상점이 닫혀 있는 동안 UV · 정화수 하한 % (열리면 0)
function RunUnlock:supply_floor()
    if self:is_open("guild") then
        return 0
    end
    return SCHEDULE.day1_supply_floor
end

-- 예전 저장(버전 8 이하 — 해금 단계가 없던 때)은 모든 기능이 열린 채 이어 간다
function RunUnlock:after_restore(version)
    if (version or 0) < 9 then
        self.progressive = false
        self:open_all()
    end
end

return RunUnlock
