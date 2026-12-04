-- 시너지 배율 화살표와 구분되는 양방향 연결. 낮·밤 툴팁과 전투가 같은 조합 판정을 쓴다.
local Combos = require("systems.RelicCombos")
local I18n = require("systems.I18n")
local Slots = require("ui.Slots")
local Draw = require("ui.Draw")
local palette = require("ui.ComboEffects").colors
local C = require("data.ui").color
local LG = love.graphics
local ComboLinks = {}
local UNLOCK = require("data.weapon_evolution").unlock_star

-- 같은 연계를 여러 개 놓아도 한 번만 터지므로 툴팁에도 한 번만 표시한다.
function ComboLinks.describe(lines, w, index, add)
    local seen = {}
    for _, pair in ipairs(Combos.pairs(w)) do
        local id = pair.id
        if not seen[id] and (pair.a == index or pair.b == index) then
            local partner = w.inventory:get("grid", pair.a == index and pair.b or pair.a)
            local prefix = "combo." .. id
            local title = I18n.t("combo.pair", { name = I18n.t(prefix .. ".name"), partner = I18n.item_name(partner) })
            add(lines, title, palette[id], "synergy")
            add(lines, I18n.t(prefix .. ".brief"), C.text, "synergy")
            local kind = id == "plasma" and "lightning" or (id == "shatter" and "frost")
            if kind then
                local source = partner.proto.damage_type == kind and partner or w.inventory:get("grid", index)
                if source:star_level() < UNLOCK then
                    add(lines, I18n.t(id == "plasma" and "combo.shock_tip" or "combo.slow_tip"), C.text_dim, "synergy")
                end
            end
            seen[id] = true
        end
    end
end

local function corners(i, color)
    local x,y,w,h = Slots.rect("grid", i)
    Draw.set_color(color, 0.92)
    LG.setLineWidth(2)
    for sx=-1,1,2 do
        for sy=-1,1,2 do
            local a,b = x+w/2+sx*(w/2-4), y+h/2+sy*(h/2-4)
            LG.line(a-10*sx,b,a,b,a,b-10*sy)
        end
    end
end

-- 모양도 서로 다르게 해 색을 구분하기 어려워도 어떤 연계인지 알 수 있게 한다.
local function mark(id, x, y, lit, t)
    local color = palette[id]
    Draw.glow(x, y, lit and 22 or 13, color, lit and 0.72 or 0.35)
    LG.push()
    LG.translate(x,y)
    local k = lit and 1.22 or 1
    LG.scale(k,k)
    LG.setColor(0.05,0.035,0.055,0.98)
    LG.polygon("fill",0,-9,9,0,0,9,-9,0)
    Draw.set_color(color,0.88+0.11*math.sin(t*3))
    LG.setLineWidth(1.4)
    LG.polygon("line",0,-8,8,0,0,8,-8,0)
    if id == "plasma" then
        LG.polygon("fill",1,-5,-4,1,0,1,-1,5,4,-1,0,-1)
    elseif id == "shatter" then
        for i=1,3 do LG.line(0,-4,0,4) LG.rotate(math.pi/3) end
    elseif id == "hellfire" then
        LG.polygon("fill",-3,1,-1,-1,0,-5,3,0,2,3,0,4,-2,3)
    elseif id == "harvest" then
        LG.circle("line",0,0,3.3,12)
        LG.line(0,-1.6,0,1.6)
    else
        LG.circle("fill",-2.7,0,1.8,10)
        LG.circle("fill",2.7,0,1.8,10)
    end
    LG.pop()
end

function ComboLinks.draw(w, input, hover, time)
    local list = Combos.pairs(w)
    for i,pair in ipairs(list) do
        local a,b = pair.a,pair.b
        local function same(other) return other and other.a == a and other.b == b end
        -- 같은 두 칸에서 서로 다른 조합을 만족할 수 있다 (예: 냉기 저주 + 황금 물리).
        local shift = same(list[i-1]) and 9 or (same(list[i+1]) and -9 or 0)
        local x1,y1 = Slots.center("grid",a)
        local x2,y2 = Slots.center("grid",b)
        local x,y = (x1+x2)/2, (y1+y2)/2
        local lit = hover == a or hover == b
        if not input.drag then
            if lit then
                corners(a,palette[pair.id])
                corners(b,palette[pair.id])
            end
            mark(pair.id, x+(x1==x2 and shift or 0), y+(y1==y2 and shift or 0), lit, time)
        end
    end
end

return ComboLinks
