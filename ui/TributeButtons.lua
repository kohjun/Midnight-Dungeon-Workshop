-- ui/TributeButtons.lua
-- D-0 낮 결계 유지비 (systems/Tribute · Workshop:settle_tribute — 좌표 data/layout.lua 의 buttons.pay_tribute, '나의 작업대' 간판과
-- [영업 마감] 사이): [유지비 납부] 는 징수일 낮에 아직 안 냈을 때만 보이고, 골드가 모자라면 어둡게(사유 = 부족액 — 받을 의뢰 보상은
-- 누르는 순간 먼저 정산한다). start_night(input, w) = [영업 마감] — 밀린 유지비를 자동 납부하고 셔터를 내린다, 모자라면 퇴거
-- 경고 창(ui/EvictionModal, kind "eviction")을 열어 밤을 막는다.

local I18n = require("systems.I18n")
local TransitionManager = require("ui.TransitionManager")

local TributeButtons = {}

-- 받을 의뢰 보상 골드 (아직 [보상 수령]을 누르지 않은 달성 의뢰 — 납부 때 먼저 받는다)
local function ready_gold(w)
    local sum = 0
    for _, quest in ipairs(w.quests.board or {}) do
        if quest.state == "done" and quest.reward ~= nil then
            sum = sum + (quest.reward.gold or 0)
        end
    end
    return sum
end

-- 받을 의뢰 보상까지 쳐도 모자라는 액수 (0 = 낼 수 있다)
function TributeButtons.shortfall(w)
    return math.max(0, w:tribute_shortfall() - ready_gold(w))
end

-- [영업 마감]: 밀린 결계 유지비를 자동 납부(받을 의뢰 보상 먼저)한 뒤 셔터, 모자라면 퇴거 경고 창
function TributeButtons.start_night(input, w)
    if not w:settle_tribute() then
        input:request_modal("eviction")
        return
    end
    TransitionManager.start("shutter_slam", function() w:start_night() end)
end

function TributeButtons.build(input, w)
    local function short()
        return TributeButtons.shortfall(w)
    end
    return {
        { "pay_tribute", function() return I18n.t("buttons.pay_tribute") end, {
            style = "danger", icon = "coin", emphasis = true, text = "button_small",
            visible = function()
                return w:is_day() and w.result == nil and w.tribute:due_today(w.day) ~= nil
            end,
            enabled = function() return short() <= 0 end,
            disabled_message = function() return I18n.t("disabled.tribute_short", { shortfall = short() }) end,
            on_click = function()
                if not w:settle_tribute() then
                    input:request_modal("eviction")
                end
            end,
        } },
    }
end

return TributeButtons
