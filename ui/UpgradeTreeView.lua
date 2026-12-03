-- ui/UpgradeTreeView.lua
-- 공방 개조 설계도 — 가지뻗기 분기 트리 (ui/UpgradeTreeModal 이 소유 — 규칙 systems/WorkshopUpgrades, 노드 data/upgrades.lua,
-- 좌표 LAYOUT.upgrade_tree).
--   왼쪽 트리: 가운데 기초 정비에서 갈래 여섯이 양쪽으로 — 갈래 영역 상자 · 이름(ui/UpgradeTreeZones) 위에
--   노드(원) + 부모 → 자식 연결선. 세 단계로 확실히 다르게 그린다 —
--     완료(1단계 이상): 가지 색 채움 + 황금 테두리 + 아이콘, 여러 단계면 아래 단계 눈금 / 개조 가능(공개 · 미완료): 밝은 양피지 + 호버 강조 /
--     미공개(선행 미완료): 어두운 잠금 원 "???" + 흐린 점선 가지 — 이름 · 아이콘 · 효과 · 가격을 전혀 보여 주지 않는다.
--     연결선: 둘 다 완료 = 황금 실선 · 자식이 공개만 = 흐린 황동 실선 · 자식 미공개 = 점선. 구매하면 새로 공개된 노드가 잠깐 빛난다.
--   오른쪽 상세: 고른 노드(클릭, 처음엔 개조할 수 있는 첫 노드)의 가지 · 이름 · 단계 · 설명 · 지금 효과 · 다음 단계 효과 · [개조 N G].
--   노드 호버 = 테두리 맥동만 (설명은 클릭해 고른 노드의 상세에), 막히면 사유 토스트.
--   좌표(스모크 테스트): UpgradeTreeView.node_center(id) · upgrade_rect() · node_at(x, y)

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Button = require("ui.Button")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Icons = require("ui.Icons")
local TooltipBox = require("ui.TooltipBox")
local ShockwaveShader = require("ui.ShockwaveShader")
local ParticleBrushes = require("ui.ParticleBrushes")
local UpgradeTreeZones = require("ui.UpgradeTreeZones")
local UPGRADES = require("data.upgrades")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local UpgradeTreeView = Class:extend()

local LG = love.graphics
local L = LAYOUT.upgrade_tree
local T, D = L.tree, L.detail
local C = UI.color
local SIZE = UI.font_size
local GOLD, BRASS, PARCH, DARK = { 1.0, 0.82, 0.38 }, { 0.62, 0.48, 0.26 }, { 0.88, 0.80, 0.62 }, { 0.10, 0.09, 0.11 }
local GLOW_TIME = 1.6

function UpgradeTreeView.node_center(id)
    local pos = UPGRADES.nodes[id].pos
    return T.x + 30 + pos[1] * T.col, T.y + 18 + pos[2] * T.row
end

function UpgradeTreeView.node_at(x, y)
    for _, id in ipairs(UPGRADES.order) do
        local cx, cy = UpgradeTreeView.node_center(id)
        if (x - cx) ^ 2 + (y - cy) ^ 2 <= (T.radius + 4) ^ 2 then
            return id
        end
    end
    return nil
end

function UpgradeTreeView.upgrade_rect()
    return { x = D.x + 14, y = D.y + D.h - L.button_h - 14, w = D.w - 28, h = L.button_h }
end

function UpgradeTreeView:new(workshop)
    self._workshop = workshop
    self._time, self._glow, self._hover_t = 0, {}, {}
    local upgrades = workshop.upgrades
    self.selected = "foundation"
    for _, id in ipairs(UPGRADES.order) do                    -- 처음 고를 노드: 지금 개조할 수 있는 첫 노드
        if upgrades:is_revealed(id) and upgrades:next_level(id) ~= nil then
            self.selected = id
            break
        end
    end
    self._button = Button(UpgradeTreeView.upgrade_rect(), function()
        local nxt = upgrades:next_level(self.selected)
        return nxt and I18n.t("guild_ui.upgrade", { cost = nxt.cost }) or I18n.t("guild_ui.maxed")
    end, {
        style = "primary", icon = "hammer",
        visible = function() return upgrades:is_revealed(self.selected) end,
        enabled = function() return (upgrades:can_buy(self.selected)) end,
        disabled_message = function() return select(2, upgrades:can_buy(self.selected)) end,
        on_click = function() self:buy(self.selected) end,
    })
end

-- 개조 (공개 · 단계 · 골드 · 낮이면): 새로 공개된 노드가 잠깐 빛난다
function UpgradeTreeView:buy(id)
    local upgrades = self._workshop.upgrades
    local before = {}
    for _, node in ipairs(UPGRADES.order) do
        before[node] = upgrades:is_revealed(node)
    end
    if not upgrades:buy(id) then
        return false
    end
    self._glow[id] = self._time
    for _, node in ipairs(UPGRADES.order) do
        if upgrades:is_revealed(node) and not before[node] then
            self._glow[node] = self._time
        end
    end
    return true
end

function UpgradeTreeView:select(id)
    self.selected = id
end

function UpgradeTreeView:update(dt, px, py)
    self._time = self._time + dt
    self._button:update(dt, px, py)
    self._hover = UpgradeTreeView.node_at(px, py)
    local speed = math.min(1, dt * 14)
    for _, id in ipairs(UPGRADES.order) do
        local target = (self._hover == id or self.selected == id) and 1 or 0
        self._hover_t[id] = (self._hover_t[id] or 0) + (target - (self._hover_t[id] or 0)) * speed
    end
end

function UpgradeTreeView:mousepressed(x, y)
    if self._button:contains(x, y) then
        self._button:press()
        return true
    end
    local id = UpgradeTreeView.node_at(x, y)
    if id ~= nil then
        self.selected = id
        return true
    end
    return false
end

local function dotted(x1, y1, x2, y2)
    local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    for s = 0, len - 6, 10 do
        local a, b = s / len, (s + 5) / len
        LG.line(x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b)
    end
end

function UpgradeTreeView:_edges()
    local upgrades = self._workshop.upgrades
    local spark = ParticleBrushes.get("spark")
    local half = ParticleBrushes.size() / 2
    for _, id in ipairs(UPGRADES.order) do
        local cx, cy = UpgradeTreeView.node_center(id)
        for _, parent in ipairs(UPGRADES.nodes[id].parents) do
            local px, py = UpgradeTreeView.node_center(parent)
            if not upgrades:is_revealed(id) then
                Draw.set_color({ 0.45, 0.42, 0.40 }, 0.55)
                LG.setLineWidth(2)
                dotted(px, py, cx, cy)
            else
                local lit = upgrades:is_owned(id)
                local age = self._glow[id] and (self._time - self._glow[id]) or nil
                local glow = age and math.max(0, 1 - age / GLOW_TIME) or 0
                Draw.set_color(lit and GOLD or BRASS, lit and 1 or 0.6 + 0.4 * glow)
                LG.setLineWidth(lit and 4 or 2.5 + 2 * glow)
                LG.line(px, py, cx, cy)
                if age ~= nil and age < 0.48 then            -- 해금 에너지 파동이 부모 → 자식으로 흘러간다
                    local p = age / 0.48
                    local ex, ey = px + (cx - px) * p, py + (cy - py) * p
                    Draw.glow(ex, ey, 22, GOLD, 0.9 * (1 - p * 0.4))
                    if spark ~= nil then
                        LG.setBlendMode("add")
                        Draw.set_color({ 1, 0.96, 0.8 }, 0.95 * (1 - p * 0.3))
                        LG.draw(spark, ex, ey, math.atan2(cy - py, cx - px), 22 / half, 8 / half, half, half)
                        LG.setBlendMode("alpha")
                    end
                end
            end
        end
    end
end

function UpgradeTreeView:_node(id)
    local upgrades = self._workshop.upgrades
    local spec, cx, cy = UPGRADES.nodes[id], UpgradeTreeView.node_center(id)
    local r, color = T.radius, UPGRADES.branch_colors[spec.branch]
    local age = self._glow[id] and (self._time - self._glow[id]) or nil
    local glow = age and math.max(0, 1 - age / GLOW_TIME) or 0
    if glow > 0 then
        Draw.glow(cx, cy, r * 2.5, GOLD, 0.55 * glow)
        if age < 0.65 then                                   -- 개조/해금 순간 황금 충격파 링
            local p = age / 0.65
            ShockwaveShader.draw(cx, cy, r * (1.0 + 1.8 * (1 - (1 - p) ^ 2)), GOLD, 1 - p, p, 4.5, { seed = cx * 0.1 })
        end
    end
    if not upgrades:is_revealed(id) then                     -- 미공개: 잠금 원 "???" (이름 · 아이콘 · 가격 없음)
        Draw.set_color(DARK)
        LG.circle("fill", cx, cy, r, 32)
        Draw.set_color({ 0.45, 0.42, 0.40 }, 0.7)
        LG.setLineWidth(2)
        LG.circle("line", cx, cy, r, 32)
        Draw.text(I18n.t("guild_ui.hidden_name"), cx - r, cy - 9, r * 2, "center", "label", { 0.6, 0.56, 0.52 })
        return
    end
    local owned, hover = upgrades:is_owned(id), self._hover == id or self.selected == id
    local ht = self._hover_t[id] or 0
    local pop = (age ~= nil and age < 0.45) and (1 + 0.22 * math.exp(-age * 8) * math.cos(age * 18)) or 1
    local scale = (1 + 0.08 * ht) * pop
    LG.push()
    LG.translate(cx, cy)
    LG.scale(scale)
    if self.selected == id then                              -- 선택 노드 회전 황동 결계 호
        LG.setBlendMode("add")
        Draw.set_color(GOLD, 0.45)
        LG.setLineWidth(2)
        for i = 0, 2 do
            local a = self._time * 1.4 + i * (math.pi * 2 / 3)
            LG.arc("line", "open", 0, 0, r + 6, a, a + 1.2, 12)
        end
        LG.setBlendMode("alpha")
    end
    Draw.set_color(owned and color or PARCH, owned and 0.95 or 1)
    LG.circle("fill", 0, 0, r, 32)
    Icons.draw(spec.icon, 0, 0, r * 1.15, owned and DARK or { 0.25, 0.18, 0.10 })
    Draw.set_color(owned and GOLD or BRASS, 1)
    LG.setLineWidth(owned and 4 or (hover and 3 or 2))
    LG.circle("line", 0, 0, r + (hover and 2 + math.sin(self._time * 6) or 0), 32)
    LG.pop()
    local max = #spec.levels
    if max > 1 then                                          -- 단계 눈금
        local rank = upgrades:rank(id)
        for k = 1, max do
            Draw.set_color(k <= rank and GOLD or { 0.3, 0.28, 0.3 })
            LG.circle("fill", cx - (max - 1) * 5 + (k - 1) * 10, cy + r + T.tick, 3.5, 12)
        end
    end
end

local function paragraph(text, x, y, w, size, color)
    local rows, step = TooltipBox.rows(text, size, w)
    for i, row in ipairs(rows) do
        Draw.text(row, x, y + (i - 1) * step, w + 4, "left", size, color)
    end
    return y + #rows * step
end

function UpgradeTreeView:_detail()
    local upgrades, id = self._workshop.upgrades, self.selected
    local spec = UPGRADES.nodes[id]
    Frame.inset(D.x, D.y, D.w, D.h, 10, { 0.08, 0.07, 0.09, 0.95 })
    local x, w, y = D.x + 14, D.w - 28, D.y + 14
    if not upgrades:is_revealed(id) then
        Draw.text(I18n.t("guild_ui.hidden_name"), x, y, w, "left", "item_name", C.text_dim)
        paragraph(I18n.t("guild_ui.hidden_body"), x, y + 34, w, SIZE.small, C.text_dim)
        return
    end
    local prefix, rank = "upgrades." .. id, upgrades:rank(id)
    Draw.text(I18n.t("guild_ui.branch." .. spec.branch), x, y, w, "left", "label", UPGRADES.branch_colors[spec.branch])
    local name = I18n.t(prefix .. ".name")
    y = paragraph(name, x, y + 20, w, { role = "display", size = 19 }, C.gold)
    Draw.text(I18n.t("guild_ui.rank", { rank = rank, max = #spec.levels }), x, y + 4, w, "left", "label", C.text_dim)
    y = paragraph(I18n.t(prefix .. ".description"), x, y + 28, w, SIZE.small, C.text)
    if rank > 0 then
        Draw.text(I18n.t("guild_ui.current_effect"), x, y + 10, w, "left", "label", C.good)
        y = paragraph(I18n.t(prefix .. ".levels." .. rank), x, y + 30, w, SIZE.small, C.good)
    end
    if rank < #spec.levels then
        Draw.text(I18n.t("guild_ui.next_effect"), x, y + 10, w, "left", "label", C.accent)
        paragraph(I18n.t(prefix .. ".levels." .. (rank + 1)), x, y + 30, w, SIZE.small, C.text)
    end
end

function UpgradeTreeView:draw()
    Draw.text(I18n.t("guild_ui.tree_hint"), T.zones.left.x, L.hint_y, D.x - T.zones.left.x - 20, "left", SIZE.tiny, C.text_dim)
    UpgradeTreeZones.draw()
    self:_edges()
    for _, id in ipairs(UPGRADES.order) do
        self:_node(id)
    end
    self:_detail()
    self._button:draw()
end

return UpgradeTreeView
