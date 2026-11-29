-- tools/SmokeHoverInfo.lua
-- 경매 · 돌발 용사 호버 정보 + 도구 자동 꺼짐 검사 (tools/SmokeAbsorb 가 부른다):
--   ① 경매 매물 호버 (ui/AuctionTooltip · GuildAuctionTab): 팝니다 유물 = 유물 툴팁 + 경매가 · 시세 / 촉매 = 게이지 +N /
--      삽니다 = 내 유물이 있으면 그 유물 + 제시가, 없으면 찾는 원형 · 최소 성급 · 줄 밖 = 없음 · 빈 자리표시자 없음 · 화면에 실제로 그려짐
--   ② 돌발 용사 창 (ui/SpecialBuyerModal): 유물 칸에 올리면 그 유물 툴팁 · 밖이면 없음
--   ③ UV 는 정밀 스캔이 끝나면 · 브러시는 오염도 0% 가 되면 스스로 꺼진다 (그 전에는 켜진 채)
--   (--shots: smoke_auction_hover_item.png · smoke_auction_hover_want.png · smoke_buyer_hover.png)

local SmokeHoverInfo = {}

local DT = 1 / 60

local function check(condition, message)
    if not condition then
        error("SmokeHoverInfo: " .. message, 2)
    end
end

local function text_of(lines)
    local out = {}
    for _, line in ipairs(lines) do
        out[#out + 1] = line.text or ""
    end
    return table.concat(out, "\n")
end

-- 두 화면의 가로 x0 ~ x1 에서 달라진 픽셀 수 (4px 간격)
local function changed(a, b, x0, x1)
    local count = 0
    for y = 0, a:getHeight() - 1, 4 do
        for x = x0 or 0, (x1 or a:getWidth()) - 1, 4 do
            local r1, g1, b1 = a:getPixel(x, y)
            local r2, g2, b2 = b:getPixel(x, y)
            if math.abs(r1 - r2) + math.abs(g1 - g2) + math.abs(b1 - b2) > 0.3 then      -- 가리킨 줄의 옅은 강조는 세지 않는다
                count = count + 1
            end
        end
    end
    return count
end

local function check_auction(K, shots, weapon)
    local I18n, TIP = require("systems.I18n"), require("data.layout").guild.auction.tip
    local Tab, Tooltip = require("ui.GuildAuctionTab"), require("ui.AuctionTooltip")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    local auction = w.auction
    check(auction:start(), "the auction opens")
    local lot = require("systems.ItemFactory").make_ready("storm_rod", "rare", 4)        -- 실제 매물과 같은 방법
    lot.star = 2
    auction.listings = {
        { kind = "sell", item = lot, price = 1234, ratio = 0.95, life = 12, max_life = 12 },
        { kind = "sell", catalyst = "mid", price = 400, ratio = 1.1, life = 12, max_life = 12 },
        { kind = "buy", proto_id = "frost_crossbow", min_star = 2, min_level = 0, ratio = 1.05, life = 12, max_life = 12 },
        { kind = "buy", proto_id = "flame_sword", min_star = 1, min_level = 0, ratio = 1.0, life = 12, max_life = 12 },
    }
    local mine = weapon(w, "flame_sword", "grid", 13)
    mine.level = 2
    for i = 1, 4 do
        K.no_holes((Tooltip.lines(w, i)), "auction lot " .. i)
    end
    local sold = text_of((Tooltip.lines(w, 1)))
    check(sold:find(I18n.item_name(lot), 1, true) and sold:find("1234", 1, true) and sold:find("0.95", 1, true),
        "a lot for sale shows the relic, its price and the market ratio")
    check(text_of((Tooltip.lines(w, 2))):find("300", 1, true) ~= nil, "a catalyst shows its gauge")
    local want = text_of((Tooltip.lines(w, 3)))
    check(want:find(I18n.t("items.frost_crossbow.name"), 1, true) and want:find(I18n.t("auction.tip.want", { star = 2 }), 1, true),
        "a wanted lot without a match shows what is wanted")
    local offer = text_of((Tooltip.lines(w, 4)))
    check(offer:find(I18n.item_name(mine), 1, true) and offer:find(tostring(auction:offer_price(4)), 1, true),
        "a wanted lot with a match shows my relic and the offer")
    local view = require("ui.GuildModalView").open(w, "auction")
    view:update(0.6, 0, 0)
    local plain = K.render(nil, false, function() view:draw() end)
    check(view:tab_view():hovered_row() == nil, "no tooltip off the rows")
    for _, case in ipairs({ { 1, "smoke_auction_hover_item.png" }, { 2 }, { 3, "smoke_auction_hover_want.png" }, { 4 } }) do
        local r = Tab.row_rect(case[1])
        view:update(0, r.x + 120, r.y + r.h / 2)
        check(view:tab_view():hovered_row() == case[1], "hovering row " .. case[1])
        local shot = K.render(case[2], shots, function() view:draw() end)
        check(changed(plain, shot, TIP.x, TIP.x + 300) > 400, "the tooltip of row " .. case[1] .. " is drawn over the counter")
        local button = Tab.button_rect(case[1])
        check(changed(plain, shot, button.x, button.x + button.w) == 0, "the tooltip never covers the buy / sell buttons")
    end
    w:destroy()
end

local function check_buyer(K, shots)
    local Modal = require("ui.SpecialBuyerModal")
    local w = require("systems.Workshop")({ difficulty = "broker" })
    w.day = 5
    local relic = K.ready(w, "frost_crossbow", 4, 13)
    w.buyer.planned, w.buyer.deals, w.buyer.visited = 1, 1, false
    check(w.buyer:try_visit() and w.buyer:pending().item == relic, "a hero asks for the showcase relic")
    local modal = Modal.open(w)
    modal:update(0.6, 0, 0)
    check(not modal:is_item_hovered(), "no tooltip away from the relic")
    local plain = K.render(nil, false, function() modal:draw() end)
    local r = Modal.item_rect()
    modal:update(0, r.x + 60, r.y + 60)
    check(modal:is_item_hovered(), "hovering the relic")
    local shot, yes = K.render("smoke_buyer_hover.png", shots, function() modal:draw() end), Modal.button_rect(1)
    check(changed(plain, shot, 954, 1254) > 400, "the relic tooltip is drawn beside the window")
    check(changed(plain, shot, r.x + 170, yes.x + yes.w * 2) == 0, "the offer and the answers stay visible")
    check(not modal.closed and w.buyer:pending() ~= nil, "hovering answers nothing")
    w:destroy()
end

local function check_tools(scene, K)
    local Item = require("entities.Item")
    local s = scene(K)
    local w, input = s.w, s.input
    local item = Item("flame_sword", { grade = "common", adventurer = "bern", flaw = "crack" })
    item.contamination, item.cleaned = 0.3, false
    w.appraisal:present_customer(item)
    local cx, cy = require("ui.Slots").center("bench", 1)
    local size = require("ui.Slots").item_size("bench")
    input:set_tool("uv")
    input:mousemoved(cx, cy)
    input:mousepressed(cx, cy, 1)
    s.step(0.05)
    check(input.tool == "uv" and w.appraisal.lens_on, "the scanner stays on while there is more to find")
    for pass = 1, 3 do
        for gy = -0.5, 0.5, 0.2 do
            for gx = -0.5, 0.5, 0.1 do
                if input.tool == "uv" then
                    input:mousemoved(cx + gx * size * (pass % 2 == 0 and -1 or 1), cy + gy * size)
                    s.step(DT)
                end
            end
        end
    end
    check(input.tool == "none" and item.revealed.complete and item.revealed.grade and not w.appraisal.lens_on,
        "the UV scanner switches itself off when the scan is complete")
    input:mousereleased(cx, cy, 1)
    local uv = w.supplies.uv
    s.step(0.5)
    check(w.supplies.uv == uv, "no battery is spent after it")
    check(w.appraisal:buy(), "buy the relic")
    input:set_tool("brush")
    input:mousemoved(cx - 40, cy)
    input:mousepressed(cx - 40, cy, 1)
    for i = 1, 400 do
        if input.tool == "brush" then
            input:mousemoved(cx + (i % 2 == 0 and -40 or 40), cy + (i % 7) * 4 - 12)
            check(item.contamination > 0 or input.tool == "none", "the brush never stays on at 0%")
            s.step(DT)
        end
    end
    input:mousereleased(cx, cy, 1)
    check(input.tool == "none" and item.contamination == 0 and item.cleaned, "the brush switches itself off at 0% contamination")
    s.destroy()
end

function SmokeHoverInfo.run(K, shots, weapon, scene)
    check_auction(K, shots, weapon)
    check_buyer(K, shots)
    check_tools(scene, K)
end

return SmokeHoverInfo
