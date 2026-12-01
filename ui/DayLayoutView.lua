-- ui/DayLayoutView.lua
-- 낮(영업) 화면 배치 (좌표 LAYOUT.day). 전투 레인·과부하 레버는 없다 (레버는 밤 화면에만).
--   왼쪽 55%  : 대형 작업대 (ui/WorkbenchView — 손님 카운터(모험가 프로필)·감정·세척·용광로)
--   오른쪽 45%: 탭 없이 한 화면 — 위 주인공 장비창 4칸 + 임시 거치대 3칸 / 아래 5x5 진열장(ui/GridView).
--              장비창 ↔ 거치대 ↔ 진열장 ↔ 작업대·용광로 사이로 바로 끌어 옮긴다 (시너지는 칸 테두리 · 연결선 · 유물 툴팁).
-- 길드 보급 상점 · 길드 의뢰는 길드 창(ui/GuildModalView)의 탭, 공방 개조는 설계도 창(ui/UpgradeTreeModal).
-- 규칙 계산 없음: 시스템 상태를 읽기만 한다.

local I18n = require("systems.I18n")
local Draw = require("ui.Draw")
local Frame = require("ui.Frame")
local Slots = require("ui.Slots")
local GridView = require("ui.GridView")
local WorkbenchView = require("ui.WorkbenchView")
local Grid = require("systems.Grid")
local ART = require("data.art")
local LAYOUT = require("data.layout")
local UI = require("data.ui")
local HeroEquipView = require("ui.HeroEquipView")
local WaveIntelView = require("ui.WaveIntelView")

local DayLayoutView = {}

local C = UI.color
local SIZE = UI.font_size
local DAY = LAYOUT.day
local SECTION_FILL = { 0.08, 0.07, 0.09, 0.92 }

-- 진열장 머리줄 제목이 쓸 수 있는 폭 ('스승의 흔적'이면 오른쪽 [수기] 버튼 앞까지) — 좁으면 글자를 줄인다
DayLayoutView.TITLE_SIZES = { "item_name", SIZE.small, SIZE.tiny }
function DayLayoutView.grid_title_width(campaign)
    local section = DAY.grid_section
    return campaign and LAYOUT.buttons.journal.x - 6 - (section.x + 16) or section.w - 32
end

local function draw_grid_section(workshop, input, time)
    local section = DAY.grid_section
    Frame.inset(section.x, section.y, section.w, section.h, 10, SECTION_FILL)
    local title = I18n.t("grid.board", { stage = Grid.stage_label(workshop.upgrades:grid_stage()):gsub("x", " x ") })  -- "진열장 4 x 4"
    local width = DayLayoutView.grid_title_width(workshop.master_trace ~= nil)
    Draw.text(title, section.x + 16, section.y + 6, width, "left", Draw.fit_size(title, width, DayLayoutView.TITLE_SIZES), C.text)
    GridView.draw_grid(workshop, input, time)
end

-- ambient: ui/AmbientEffects (주인장 반응 · 유물 튀어 오름 · 금빛 먼지)
function DayLayoutView.draw(workshop, input, time, ambient)
    WorkbenchView.draw(workshop, input, time, ambient)
    WaveIntelView.draw(workshop, time)      -- 오늘 밤 웨이브 제보 배지 ('나의 작업대' 간판 왼쪽 — systems/WaveIntel)
    if ambient ~= nil then
        ambient.flaw_hint:draw(workshop, time)  -- 공방 개조 '자동 판별 보조' 의심 표식 (ui/FlawHint)
        ambient:draw_forge(time)            -- 용광로 오버클럭 가열·대성공 배너·파괴 균열 (ui/ForgeDrama)
    end
    local panel = DAY.panel
    Frame.panel(panel.x, panel.y, panel.w, panel.h, {
        style = "iron", texture = "stone", texture_alpha = 0.45, fill_alpha = ART.panel_fill_alpha,
    })
    HeroEquipView.draw(workshop, input, time)      -- 주인공 4부위 장비창 + 임시 거치대 3칸 (예전 보관함 자리)
    draw_grid_section(workshop, input, time)
    if ambient ~= nil then
        ambient:draw_motes()
    end
end

return DayLayoutView
