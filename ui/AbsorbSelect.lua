-- ui/AbsorbSelect.lua
-- 무기 흡수 진화: 재료 고르기 + 빨려 드는 연출 (ui/WorkshopInput 이 소유 — 규칙 systems/WeaponEvolution, 그림 ui/AbsorbFx ·
-- ui/AbsorbPanel, 시간 data/animations.lua 의 absorb).
--   열기 : 무기 우클릭 메뉴의 [흡수](ui/StorageMenu) → open(기준) / 진열장 · 주인공 장비창의 무기를 같은 계열 무기 위에 끌어 놓음,
--          또는 전용 보관함의 무기를 진열장 · 장비창의 같은 계열 무기 위에 끌어 놓음 → open(기준, 그 재료, 자리 교체 함수) —
--          실수로 무기를 잃지 않게 그 재료가 골라진 채 열리고 [자리 교체]가 함께 있다 (흡수 = [선택 완료], 맞바꿈 = [자리 교체])
--          (작업대에서 끌어 놓거나 보관함끼리면 예전처럼 바로 흡수 — drop 이 pull 로 넘긴다)
--   고르기: 화면이 어두워지고 기준(금빛) · 재료 후보(청록, +충전량) · 위조(붉게, 흡수 불가)만 밝다. 후보 칸을 눌러 고르고 다시 눌러 뺀다
--          (여러 개). 고른 만큼으로 이미 5성이면 더 고를 수 없다. [선택 완료](Enter) · [취소](Esc · 우클릭)
--   흡수 : 고른 순서대로 재료가 기준 무기로 빨려 들고(ui:absorb_pull 소리), 닿는 순간 하나씩 실제로 흡수된다(evolution:absorbed —
--          ui/FeedbackMarket 연출). 그동안 입력은 잠기고, 다른 창이 열리면(release) 남은 재료를 그 자리에서 마저 흡수한다
--   is_busy() 동안 ui/MorningGuild 는 3성 분기 창 같은 자동 창을 미룬다.

local Class = require("lib.classic")
local EventBus = require("core.EventBus")
local Input = require("core.Input")
local I18n = require("systems.I18n")
local WeaponEvolution = require("systems.WeaponEvolution")
local AbsorbFx = require("ui.AbsorbFx")
local AbsorbPanel = require("ui.AbsorbPanel")
local Button = require("ui.Button")
local Slots = require("ui.Slots")
local SpriteBank = require("ui.SpriteBank")
local ANIM = require("data.animations")

local AbsorbSelect = Class:extend()

function AbsorbSelect:new(workshop)
    self._workshop = workshop
    self.target, self.picked, self._swap, self._pull = nil, {}, nil, nil
    self._entries, self._time = {}, 0
    self.buttons = {
        Button(AbsorbPanel.button_rect(1), function() return I18n.t("evolution.absorb.confirm") end, {
            style = "primary", key_hint = "Enter", enabled = function() return #self.picked > 0 end,
            disabled_message = function() return I18n.t("evolution.absorb.none") end, on_click = function() self:confirm() end }),
        Button(AbsorbPanel.button_rect(2), function() return I18n.t("evolution.absorb.cancel") end, {
            key_hint = "Esc", on_click = function() self:cancel() end }),
        Button(AbsorbPanel.button_rect(3), function() return I18n.t("evolution.absorb.swap") end, {
            visible = function() return self._swap ~= nil end, on_click = function()
                local swap = self._swap
                self:cancel()
                swap()
            end }),
    }
end

function AbsorbSelect:is_open() return self.target ~= nil end
function AbsorbSelect:is_pulling() return self._pull ~= nil end
function AbsorbSelect:is_busy() return self:is_open() or self:is_pulling() end

-- 빨려 드는 중이라 칸에서 숨길 유물인가 (유령을 대신 그린다)
function AbsorbSelect:is_pulled(item)
    for _, ghost in ipairs(self._pull and self._pull.ghosts or {}) do
        if ghost.item == item then
            return true
        end
    end
    return false
end

function AbsorbSelect:is_picked(item)
    for order, picked in ipairs(self.picked) do
        if picked == item then
            return order
        end
    end
    return nil
end

-- 재료 후보 { item, area, index, points, reason } (화면에 보이는 칸만)
function AbsorbSelect:entries() return self._entries end

function AbsorbSelect:_refresh()
    self._entries = {}
    for _, entry in ipairs(self._workshop.evolution:candidates(self.target)) do
        if Slots.is_visible(entry.area) then
            self._entries[#self._entries + 1] = entry
        end
    end
end

function AbsorbSelect:_entry_of(item)
    for _, entry in ipairs(self._entries) do
        if entry.item == item then
            return entry
        end
    end
    return nil
end

-- 고른 재료의 충전량 합 · 환급 골드 합
function AbsorbSelect:totals()
    local points, refund = 0, 0
    for _, item in ipairs(self.picked) do
        local entry = self:_entry_of(item)
        points, refund = points + (entry and entry.points or 0), refund + WeaponEvolution.refund(item)
    end
    return points, refund
end

function AbsorbSelect:open(target, material, swap)
    if self:is_busy() or not self._workshop:is_day() or not self._workshop.evolution:can_target(target) then
        return false
    end
    self.target, self.picked, self._swap = target, {}, swap
    self:_refresh()
    if material ~= nil then
        self:toggle(material)
    end
    return true
end

function AbsorbSelect:cancel()
    local was = self:is_open()
    self.target, self.picked, self._swap, self._entries = nil, {}, nil, {}
    return was
end

local function message(key)
    EventBus.emit("ui:message", { text = I18n.t(key), kind = "warn" })
    return false
end

-- 후보를 고르거나 뺀다. 고른 상태가 바뀌었으면 true
function AbsorbSelect:toggle(item)
    local entry, order = self:_entry_of(item), self:is_picked(item)
    if entry == nil then
        return false
    elseif order ~= nil then
        table.remove(self.picked, order)
    elseif entry.reason ~= nil then
        return message(entry.reason)
    elseif select(3, WeaponEvolution.preview(self.target, (self:totals()))) == nil then
        return message("msg.evo_max")                              -- 고른 만큼으로 이미 5성
    else
        self.picked[#self.picked + 1] = item
    end
    EventBus.emit("ui:button_pressed", { enabled = true })
    return true
end

function AbsorbSelect:confirm()
    if not self:is_open() or #self.picked == 0 then
        return false
    end
    local target, items = self.target, self.picked
    self:cancel()
    return self:pull(target, items)
end

-- 재료들을 기준 무기로 빨아들인다 (from_x, from_y = 끌어 놓은 자리 — 생략하면 그 재료의 칸, preview = --tune 연출만)
function AbsorbSelect:pull(target, items, from_x, from_y, preview)
    local inventory, A, ghosts = self._workshop.inventory, ANIM.absorb, {}
    local gap = math.min(A.stagger, A.spread / math.max(1, #items - 1))
    for i, item in ipairs(items) do
        local area, index = inventory:locate(item)
        local x, y = Slots.center(area, index)
        ghosts[i] = { item = item, x = from_x or x, y = from_y or y, size = Slots.item_size(area), t = -(i - 1) * gap,
            side = i % 2 == 0 and -1 or 1, trail = {} }
    end
    local tx, ty = Slots.center(inventory:locate(target))
    self._pull = { target = target, ghosts = ghosts, x = tx, y = ty, settle = A.settle, glow = 0, preview = preview }
    EventBus.emit("ui:absorb_pull", { count = #items, x = tx, y = ty })
    return true
end

function AbsorbSelect:_land(ghost)
    if self._pull.preview or self._workshop.evolution:absorb_owned(ghost.item, self._pull.target) then
        SpriteBank.pop(self._pull.target)
    end
end

-- 다른 창이 열리거나 밤이 된다: 고르기는 취소, 빨려 들던 재료는 그 자리에서 마저 흡수
function AbsorbSelect:release()
    self:cancel()
    local pull = self._pull
    if pull ~= nil then
        while #pull.ghosts > 0 do
            self:_land(table.remove(pull.ghosts, 1))
        end
        self._pull = nil
    end
end

-- 끌어 놓기 중 고르기 화면(재료가 골라진 채 + [자리 교체])으로 물을 자리: 진열장 · 장비창 무기를 끌었거나,
-- 전용 보관함의 무기를 진열장 · 장비창의 무기 위에 놓았다 (작업대 · 보관함끼리는 바로 흡수)
local ASK_FROM = { grid = true, hero = true }
local ASK_ONTO = { grid = true, hero = true }

-- 끌어 놓기를 흡수로 처리했으면 true (아니면 호출 측이 평소처럼 옮긴다 — 거절 안내 · 맞바꿈)
function AbsorbSelect:drop(drag, area, index, x, y)
    local w = self._workshop
    local target = w.inventory:get(area, index)
    if target == nil or not w:is_day() or not drag.item.owned or w.forge:is_locked(drag.item)
        or not w.evolution:can_target(target) or (WeaponEvolution.material_points(drag.item, target) or 0) <= 0 then
        return false
    end
    local ask = ASK_FROM[drag.area] or (drag.area == "storage" and ASK_ONTO[area])
    if ask then                                       -- 흡수할지 서로 바꿀지 고른다
        return self:open(target, drag.item, function() w:move_item(drag.area, drag.index, area, index, true) end)
    elseif w.evolution:wants_absorb(drag.item, drag.area, target) then
        return self:pull(target, { drag.item }, x, y)
    end
    return false
end

function AbsorbSelect:update(dt, pointer_x, pointer_y)
    self._time = self._time + dt
    local pull = self._pull
    if pull ~= nil then
        for _, ghost in ipairs(pull.ghosts) do
            ghost.t = ghost.t + dt
            AbsorbFx.remember(ghost, pull.x, pull.y)
        end
        while pull.ghosts[1] ~= nil and pull.ghosts[1].t >= ANIM.absorb.pull do
            self:_land(table.remove(pull.ghosts, 1))
        end
        pull.glow = math.min(1, pull.glow + dt * 5)
        if #pull.ghosts == 0 then
            pull.settle = pull.settle - dt
            if pull.settle <= 0 then
                self._pull = nil
            end
        end
    elseif self:is_open() then
        if not self._workshop:is_day() or not self._workshop.evolution:can_target(self.target) then
            self:cancel()
            return
        end
        self:_refresh()
        for i = #self.picked, 1, -1 do                              -- 그새 사라진 재료는 뺀다
            if self:_entry_of(self.picked[i]) == nil then
                table.remove(self.picked, i)
            end
        end
        for _, button in ipairs(self.buttons) do
            button:update(dt, pointer_x, pointer_y)
        end
    end
end

-- 포인터가 고를 수 있는 것 위인가 (커서 — ui/WorkshopCursor)
function AbsorbSelect:is_hot(x, y)
    for _, button in ipairs(self.buttons) do
        if button:contains(x, y) then
            return button:is_enabled()
        end
    end
    local area, index = Slots.at(x, y)
    return area ~= nil and self:_entry_of(self._workshop.inventory:get(area, index)) ~= nil
end

-- 열려 있거나 빨아들이는 동안 모든 클릭을 받는다
function AbsorbSelect:mousepressed(x, y, button)
    if not self:is_open() then
        return self:is_pulling()
    elseif Input.is_mouse_action(button, "cancel") then
        return self:cancel()
    elseif Input.is_mouse_action(button, "primary") then
        for _, candidate in ipairs(self.buttons) do
            if candidate:contains(x, y) then
                candidate:press()
                return true
            end
        end
        local area, index = Slots.at(x, y)
        local item = area ~= nil and self._workshop.inventory:get(area, index) or nil
        if item ~= nil then
            self:toggle(item)
        end
    end
    return true
end

function AbsorbSelect:keypressed(key)
    if self:is_open() and (key == "return" or key == "kpenter") then
        self.buttons[1]:press()
    end
    return self:is_busy()
end

function AbsorbSelect:draw()
    local pull = self._pull
    if pull ~= nil then
        local fade = #pull.ghosts > 0 and 1 or math.max(0, pull.settle / ANIM.absorb.settle)
        AbsorbFx.draw_vortex(pull.x, pull.y, pull.glow * fade, self._time)
        for i = #pull.ghosts, 1, -1 do
            AbsorbFx.draw_ghost(pull.ghosts[i], pull.x, pull.y, self._time)
        end
    elseif self:is_open() then
        AbsorbPanel.draw(self, self._workshop, self._time)
    end
end

return AbsorbSelect
