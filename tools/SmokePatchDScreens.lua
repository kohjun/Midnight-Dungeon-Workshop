-- tools/SmokePatchDScreens.lua
-- 패치 D-1 화면 검사 (tools/SmokePatchD 가 부른다):
--   ① 계약서 5열: 다섯 장이 한 줄 · 같은 높이 · 양피지 안, 계약서 화면을 그리는 동안 글자 그림자(Draw.shadow_text · label_text ·
--      Lettering 그림자)가 한 번도 없다, 카드마다 특수 규칙이 규칙 칸 안에 다 들어간다(ko · en), 처음(잠김 · 봉인) · 모두 열림 · 영문 화면
--   (--shots: smoke_d1_contracts.png · smoke_d1_contracts_open.png · smoke_d1_contracts_en.png + 경매장 · 정산 그래프는 SmokePatchDBoard)

local SmokePatchDScreens = {}

local function check(condition, message)
    if not condition then
        error("SmokePatchDScreens: " .. message, 2)
    end
end

local K = require("tools.SmokeTraceBattle").kit

-- 계약서 화면을 그리는 동안의 글자 그림자 호출 수
local function count_shadows(draw)
    local Draw, Lettering = require("ui.Draw"), require("ui.Lettering")
    local shadow_text, label_text, lettering = Draw.shadow_text, Draw.label_text, Lettering.draw
    local count = 0
    Draw.shadow_text = function(...) count = count + 1; return shadow_text(...) end
    Draw.label_text = function(...) count = count + 1; return label_text(...) end
    Lettering.draw = function(text, x, y, w, align, spec, style, alpha, opts)
        if opts == nil or opts.shadow ~= false then
            count = count + 1
        end
        return lettering(text, x, y, w, align, spec, style, alpha, opts)
    end
    local ok, err = pcall(draw)
    Draw.shadow_text, Draw.label_text, Lettering.draw = shadow_text, label_text, lettering
    if not ok then
        error(err, 0)
    end
    return count
end

local function contract_screen(name, shots)
    local state = require("states.DifficultyState")()
    state:enter()
    for _ = 1, 30 do
        state:update(0.1)
    end
    local shadows = 0
    K.render(name, shots, function()
        shadows = count_shadows(function() state:draw() end)
    end)
    state:exit()
    return shadows
end

local function check_contracts(shots)
    local ContractCards, Column = require("ui.ContractCards"), require("ui.ContractColumn")
    local Progress, I18n, Settings = require("systems.Progress"), require("systems.I18n"), require("systems.Settings")
    local DIFFICULTIES, LAYOUT = require("data.difficulties"), require("data.layout")
    local paper = LAYOUT.difficulty.parchment
    for i = 1, #DIFFICULTIES.order do
        local r = ContractCards.rect(i)
        check(r.y == ContractCards.rect(1).y and r.h == ContractCards.rect(1).h, "card " .. i .. " shares the row and height")
        check(r.x >= paper.x and r.x + r.w <= paper.x + paper.w and r.y + r.h < LAYOUT.difficulty.endless_y,
            "card " .. i .. " fits on the parchment above the footer")
    end
    local shipped_fonts = love.filesystem.getInfo("assets/fonts/body.ttf") ~= nil    -- 대체 글꼴은 높이가 달라 배포 글꼴일 때만 잰다
    for _, code in ipairs(shipped_fonts and { "ko", "en" } or {}) do
        Settings.set("language", code)
        for _, id in ipairs(DIFFICULTIES.order) do
            for _, key in ipairs({ "difficulty." .. id .. ".rules", "difficulty." .. id .. ".veiled.rules" }) do
                if I18n.has(key) then
                    local h = Column.rules_height(I18n.list(key), ContractCards.inner_width())
                    check(h <= Column.rules_room(ContractCards.rect(1).h), string.format("%s: %s fit the rules area (%d px)", code, key, h))
                end
            end
        end
    end
    Settings.set("language", "ko")
    Progress.use_memory_only()
    check(contract_screen("smoke_d1_contracts.png", shots) == 0, "the contract screen draws no text shadows (first run)")
    Progress.mark_cleared("veteran")
    Progress.mark_cleared("abyss")
    check(contract_screen("smoke_d1_contracts_open.png", shots) == 0, "the contract screen draws no text shadows (all open)")
    Settings.set("language", "en")
    local ok, err = pcall(function()
        check(contract_screen("smoke_d1_contracts_en.png", shots) == 0, "the English contract screen draws no text shadows")
    end)
    Settings.set("language", "ko")
    Progress.use_memory_only()
    if not ok then
        error(err, 0)
    end
end

function SmokePatchDScreens.run(log, shots)
    check_contracts(shots)
    if love.filesystem.getInfo("tools/SmokePatchDBoard.lua") ~= nil then
        require("tools.SmokePatchDBoard").run(log, shots)
    end
end

return SmokePatchDScreens
