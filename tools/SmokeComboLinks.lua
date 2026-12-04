-- 진열장 조합 기호, 툴팁, 비활성 상태와 일반 밤의 자동 발동을 한 화면에서 확인한다.
local Links = {}
local K = require("tools.SmokeTraceBattle").kit
local Slots = require("ui.Slots")
local I18n = require("systems.I18n")
local Tooltip = require("ui.Tooltip")
local function contains(lines, value)
    for _,line in ipairs(lines) do
        if line.text and line.text:find(value, 1, true) then return true end
    end
    return false
end
function Links.run(log, shots)
    local w = require("systems.Workshop")({difficulty="broker"})
    local ui = K.attach_ui(w)
    local a = K.ready(w, "flame_sword", 0, 7)
    local b = K.ready(w, "lightning_orb", 0, 8)
    local function details() return Tooltip.synergy_lines(a, w:grid_stats().stats[a], w) end
    local title = I18n.t("combo.plasma.name")
    assert(contains(details(), title) and contains(details(), I18n.item_name(b)))
    assert(contains(details(), I18n.t("combo.shock_tip")))
    b.star = 2
    assert(not contains(details(), I18n.t("combo.shock_tip")))
    Slots.set_mode_provider(function() return "night" end)
    assert(w:start_night())
    assert(not w.combat.resonance and not ui.input:button("night_resonance"))
    ui.input:keypressed("f")
    assert(not w.combat.overclock and #w.combat.projectiles == 0)
    local x,y = Slots.center("grid",7)
    local right = Slots.center("grid",8)
    ui.input:mousemoved(x,y)
    ui.input:update(0.1)
    local grid = K.grid_only(w, ui, 1)
    assert(K.any_pixel(grid,(x+right)/2,y,4,function(r,g,blue) return blue>0.85 and r>0.65 and g<0.72 end))
    K.render("smoke_combo_links.png", shots, function()
        require("ui.NightLayoutView").draw(w,ui.input,1,ui)
        ui.hud:draw(w,1)
        Tooltip.draw_hovered(w,ui.input)
    end)
    w.combat:spin_web(8,1,3)
    assert(not contains(details(),title))
    w.combat:hit_web(8)
    assert(contains(details(),title))
    b.durability = 0
    assert(not contains(details(),title))
    Slots.set_mode_provider(nil)
    ui.destroy()
    w:destroy()
    log("combo links ok (tooltip, status source, rune, webs, wear, ordinary night F removed)")
end
return Links
