-- ui/HoverTooltip.lua
-- 범용 호버 툴팁 (RunState 소유): 상단 HUD 상태 카드 · 메뉴 버튼과 낮 공방 도구(UV 스캐너 · 브러시 · 용광로 · 보관함 · 진열장 머리)에
-- 포인터를 잠깐(DELAY) 올려 두면 어두운 양피지·잉크 상자(ui/TooltipBox — 제목 / 본문 / 수치·상태 / 조작 힌트 영역 사이 얇은 구분선)
-- 로 설명을 띄운다. 화면 밖으로 잘리지 않게 클램핑한다.
-- 영역은 data/layout.lua 좌표에서 만들고, 문구는 로케일 hover.* (설정 버튼은 밤 전투 일시정지 안내 포함). 규칙 계산 없음.
-- '스승의 흔적' 런(workshop.master_trace)에서만: [수기 · 봉인진] 버튼(trace.hover.*) · 날짜 카드에 포탈 간섭 단계와 지금 효과
-- (trace.interference.level · hover_body — 수치는 workshop:season_mods()).

local Class = require("lib.classic")
local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local CalendarText = require("ui.CalendarText")
local TooltipBox = require("ui.TooltipBox")
local Drops = require("systems.Drops")
local BALANCE = require("data.balance")
local SHOP = require("data.shop")
local FORGE = require("data.forge")
local LAYOUT = require("data.layout")
local UI = require("data.ui")

local HoverTooltip = Class:extend()

local C = UI.color
local HeroText = require("ui.HeroText")
local PortalNotice = require("ui.PortalNotice")
local WaveIntelView = require("ui.WaveIntelView")
local LaneHero = require("ui.LaneHero")

local HUD, B, DAY, NIGHT = LAYOUT.hud, LAYOUT.buttons, LAYOUT.day, LAYOUT.night
local DELAY = 0.35
local WIDTH = 312
local PAD = 12
local HEADER = 30

local function header(rect)
    return { x = rect.x, y = rect.y, w = rect.w, h = HEADER }
end

local HERO_NIGHT = (function()                      -- 밤 레인의 주인공 스프라이트 둘레
    local x, ground_y, height = LaneHero.anchor()
    return { x = x - height * 0.36, y = ground_y - height - 4, w = height * 0.72, h = height + 8 }
end)()
-- { id, rect, phase = nil(둘 다) | "day" | "night", trace = true('스승의 흔적' 런에서만) } — 앞에 있는 영역이 먼저
local REGIONS = {
    { id = "badge", rect = HUD.badge }, { id = "ward", rect = HUD.ward }, { id = "tribute", rect = HUD.tribute },
    { id = "gold", rect = HUD.gold }, { id = "stones", rect = HUD.stones },
    { id = "guild", rect = B.guild }, { id = "quests", rect = B.quests }, { id = "compendium", rect = B.compendium },
    { id = "upgrades", rect = B.upgrades }, { id = "settings", rect = B.settings },
    { id = "journal", rect = B.journal, phase = "day", trace = true },
    { id = "journal", rect = B.journal_night, phase = "night", trace = true },
    { id = "uv", rect = B.uv, phase = "day" }, { id = "brush", rect = B.brush, phase = "day" },
    { id = "summon", rect = B.summon, phase = "day", when = function(w) return w.appraisal:bench_item() == nil end },
    { id = "furnace", rect = DAY.furnace_info, phase = "day" },
    { id = "hero", rect = DAY.hero_title, phase = "day" }, { id = "hero", rect = DAY.hero_stats, phase = "day" },
    { id = "hero", rect = HERO_NIGHT, phase = "night" },
    { id = "portal", rect = PortalNotice.RECT, phase = "day", when = PortalNotice.active },
    { id = "intel", rect = WaveIntelView.RECT, phase = "day", when = WaveIntelView.active },     -- 낮 웨이브 제보
    { id = "storage", rect = DAY.rack_title, phase = "day" },
    { id = "grid", rect = header(DAY.grid_section), phase = "day" },
    { id = "grid", rect = { x = NIGHT.grid_panel.x + 80, y = NIGHT.grid_panel.y - 16, w = NIGHT.grid_panel.w - 160, h = 30 }, phase = "night" },
}

local function percent(v)
    return math.floor(v * 100 + 0.5)
end

-- [손님 호출]: 다음 비용 · 하루 상한 · 무료 몫 · 유료 호출 비용 차례(할인 반영) · 오늘 수 (data/balance.lua 의 workshop.summon)
local function summon_content(w)
    local S = BALANCE.workshop.summon
    local costs = {}
    for n = S.free_visits, w.appraisal:daily_cap() - 1 do
        costs[#costs + 1] = tostring(w.appraisal:summon_cost(n))
    end
    return I18n.t("hover.summon.title", { cost = w.appraisal:summon_cost() }),
        { { I18n.t("hover.summon.body", { cap = w.appraisal:daily_cap(), free = S.free_visits }) },
        { I18n.t("hover.summon.rule", { costs = table.concat(costs, " → ") }), C.gold },
        { I18n.t("hover.summon.today", { count = w.summons_today, cap = w.appraisal:daily_cap() }), nil, "hint" } }
end

-- UV 배터리 · 정화수 보충 경로: 기본은 [길드] 상점뿐 · 공방 개조(보급 창고 · 전리품 수습)가 연 아침 보충 · 처치 드랍 (실제 값)
local function refill(w, kind, lines)
    local id = kind == "uv" and "uv_pack" or "water_barrel"
    lines[#lines + 1] = { I18n.t("hover.supply_shop", { price = w.shop:price(id), amount = SHOP.offers[id].amount }), C.gold, "refill" }
    local morning = w.supplies:morning_amount()
    local chance, boss = Drops.supply_odds(w)
    if morning <= 0 and chance <= 0 and boss <= 0 then
        lines[#lines + 1] = { I18n.t("hover.supply_locked"), nil, "hint" }
        return lines
    end
    lines[#lines + 1] = { I18n.t("hover.supply_upgrades", { morning = morning, chance = math.floor(chance * 100 + 0.5),
        drop = BALANCE.supplies.drop_amount, boss = boss }), C.good, "refill" }
    return lines
end

-- 툴팁 내용: 제목 + 본문 줄들 { 문구, 색 }
local CONTENT = {
    badge = function(w)                -- 달력 칩: 일수 / 총 일수 · 낮/밤 (계절 · 간섭 · 호출비 · 타이머는 칩에도 툴팁에도 없다)
        local line = I18n.t(w.phase == "night" and "hover.badge.night" or "hover.badge.day")
        if w.endless ~= nil then           -- 심연 무한 모드: 계약 일정 대신 무한 모드 안내
            return I18n.t("endless.hud_day", { day = w.day }), { { line }, { I18n.t("endless.badge_line", {
                start = w.endless.start_day, days = w.endless:index() }), C.accent } }
        end
        return I18n.t("hover.badge.title", { day = w.day, max = w.max_days }), { { line },
            { I18n.t("hover.badge.contract", { day = w.day, max = w.max_days }), C.accent } }
    end,
    ward = function(w)
        return I18n.t("hover.ward.title", { hp = math.ceil(w.hp), max = w.max_hp }), { { I18n.t("hover.ward.body") } }
    end,
    tribute = function(w)
        local due, amount = w.tribute:next_due(w.day)
        if due == nil then
            return I18n.t("hover.tribute.title"), { { I18n.t("hover.tribute.none"), C.good } }
        end
        local lines = { { I18n.t("hover.tribute.due", { date = CalendarText.date(due), amount = amount, days = due - w.day,
            gold = w.gold }) } }
        if w.gold < amount then
            lines[2] = { I18n.t("hover.tribute.short", { shortfall = amount - w.gold }), C.danger }
        else
            lines[2] = { I18n.t("hover.tribute.ready"), C.good }
        end
        return I18n.t("hover.tribute.title"), lines
    end,
    gold = function(w)
        return I18n.t("hover.gold.title", { gold = w.gold }), { { I18n.t("hover.gold.body") } }
    end,
    stones = function(w)                -- 쓰임 · 단계별 개수 · 얻는 곳 (줄마다 한 가지)
        local lines = { { I18n.t("hover.stones.body") } }
        for _, line in ipairs(I18n.list("hover.stones.costs")) do
            lines[#lines + 1] = { line, C.gold }
        end
        lines[#lines + 1] = { I18n.t("hover.stones.sources_title"), C.accent, "sources" }
        for _, line in ipairs(I18n.list("hover.stones.sources")) do
            lines[#lines + 1] = { "› " .. line, nil, "sources" }
        end
        return I18n.t("hover.stones.title", { count = w.tempering_stones }), lines
    end,
    settings = function()
        return I18n.t("hover.settings.title"), { { I18n.t("hover.settings.body") }, { I18n.t("hover.settings.pause"), C.accent, "hint" } }
    end,
    uv = function(w)
        local rate = CalendarText.percent(w.appraisal:lens_drain_per_second() / 100)        -- 실제 소모량 (난이도·개조·영구 강화 반영)
        return I18n.t("hover.uv.title"), refill(w, "uv", { { I18n.t("hover.uv.body") }, { I18n.t("hover.uv.cost", { rate = rate,
            value = math.floor(w.supplies.uv), low = BALANCE.supplies.low_warning }), C.uv } })
    end,
    brush = function(w)
        return I18n.t("hover.brush.title"), refill(w, "water", { { I18n.t("hover.brush.body") },
            { I18n.t("hover.brush.cost", { cost = CalendarText.percent(w.appraisal:water_per_point() / 10),
                full = CalendarText.percent(w.appraisal:water_per_point()), value = math.floor(w.supplies.water),
                low = BALANCE.supplies.low_warning }), C.link_boost } })
    end,
    furnace = function(w)
        local chances = w.forge:chances()
        return I18n.t("hover.furnace.title"), { { I18n.t("hover.furnace.body") },
            { I18n.t("hover.furnace.odds", { c2 = percent(chances[2]), c5 = percent(chances[5]), c8 = percent(chances[8]),
                c10 = percent(chances[10]) }), C.gold }, { I18n.t("hover.furnace.power"), C.gold },
            { I18n.t("hover.furnace.risk"), C.danger, "rules" }, { I18n.t("hover.furnace.durability", { min = FORGE.levels[1].restore,
                max = FORGE.levels[FORGE.max_level - 1].restore }), C.link_boost, "rules" } }
    end,
    journal = function(w)
        local status = w.master_trace:status()
        return I18n.t("trace.hover.journal_title"), { { I18n.t("trace.hover.journal_body") },
            { I18n.t("trace.button", { journals = status.journals, total = status.journal_total, lit = status.lit,
                slots = status.slots }), C.link_boost } }
    end,
}

local function static(id)
    return function()
        return I18n.t("hover." .. id .. ".title"), { { I18n.t("hover." .. id .. ".body") } }
    end
end

-- 메뉴 버튼: 한 가지씩 줄을 나눈 본문 + 조작 힌트 (로케일 hover.<id>.lines · hint). 점진적 해금으로 잠겨 있으면 맨 위에 열리는 날
local LOCKABLE = { guild = true, quests = true, upgrades = true }
local function listed(id)
    return function(w)
        local lines = {}
        local locked = LOCKABLE[id] and w ~= nil and w.unlock:block(id) or nil
        if locked ~= nil then
            lines[1] = { I18n.t(locked, { day = w.unlock.opens_on(id) }), C.danger }
        end
        for _, line in ipairs(I18n.list("hover." .. id .. ".lines")) do
            lines[#lines + 1] = { line }
        end
        lines[#lines + 1] = { I18n.t("hover." .. id .. ".hint"), nil, "hint" }
        return I18n.t("hover." .. id .. ".title"), lines
    end
end

for _, id in ipairs({ "guild", "quests", "compendium", "upgrades" }) do
    CONTENT[id] = listed(id)
end
CONTENT.storage = static("storage")
CONTENT.summon = summon_content

-- 포탈 원정 낮의 예고 띠: 상대 · 적용 규칙 · 주인공 스탯 · 봉인진 · 보상 (ui/PortalNotice)
CONTENT.portal = function(w)
    return PortalNotice.tooltip(w)
end
CONTENT.intel = WaveIntelView.tooltip       -- 오늘 밤 예상 구성 · 특성 · 권장 (ui/WaveIntelView)

-- 주인공 전용 툴팁: 스탯 · 장착 4부위(+N · 내구도) · 스킬 Q / E / R (ui/HeroText)
CONTENT.hero = function(w)
    return HeroText.tooltip(w)
end

-- 공명 진열장: 마력 도선으로 이어진 25칸
CONTENT.grid = function()
    return I18n.t("hover.grid.title"), { { I18n.t("hover.grid.body") }, { I18n.t("hover.grid.income", { full = BALANCE.economy.income_full,
        tail = math.floor(BALANCE.economy.income_tail_share * 100 + 0.5) }), C.gold } }
end

function HoverTooltip:new(workshop)
    self._workshop = workshop
    self._region, self._time, self._x, self._y = nil, 0, 0, 0
end

-- blocked: 모달·드래그 중이면 숨긴다
function HoverTooltip:update(dt, pointer, blocked)
    local found = nil
    if not blocked then
        local phase = self._workshop.phase == "night" and "night" or "day"
        local hx, _, height = LaneHero.anchor(self._workshop)      -- 밤 레인의 주인공은 돌길을 누빈다
        HERO_NIGHT.x = hx - height * 0.36
        local trace = self._workshop.master_trace ~= nil
        for _, region in ipairs(REGIONS) do
            local r = region.rect
            if (region.phase == nil or region.phase == phase) and (trace or not region.trace)
                and (region.when == nil or region.when(self._workshop)) and pointer.x >= r.x
                and pointer.x <= r.x + r.w and pointer.y >= r.y and pointer.y <= r.y + r.h then
                found = region
                break
            end
        end
    end
    self._time = found ~= nil and found == self._region and self._time + dt or 0
    self._region, self._x, self._y = found, pointer.x, pointer.y
end

-- 지금 보이는 툴팁 id (개발 도구용, 없으면 nil)
function HoverTooltip:visible_id()
    return self._region ~= nil and self._time >= DELAY and self._region.id or nil
end

-- 지금 보이는 툴팁의 제목, 줄 목록 { { 문구, 색 } } (개발 도구용, 없으면 nil)
function HoverTooltip:content()
    local id = self:visible_id()
    if id == nil then
        return nil
    end
    return CONTENT[id](self._workshop)
end

-- 제목(영역 "head") + 본문 줄 { 문구, 색, 영역 } → ui/TooltipBox 의 어두운 양피지 상자 (영역마다 얇은 구분선 · 문단 여백 · 넉넉한 행간)
function HoverTooltip:draw()
    local title, lines = self:content()
    if title == nil then
        return
    end
    local rows = { { text = title, color = C.gold, size = "button", section = "head" } }
    for _, line in ipairs(lines) do
        rows[#rows + 1] = line.chips ~= nil and line or { text = line[1], color = line[2], section = line[3] }    -- 심볼 칩 줄은 그대로
    end
    TooltipBox.draw(TooltipBox.group(rows), self._x, self._y, WIDTH, PAD, "parchment")
end

return HoverTooltip
