-- tools/SmokeVfx.lua
-- 2D 전투 VFX 스프라이트 시트 · 11슬롯 UI 스킨 연동 · 폴백 검사 (SmokeTest 가 SmokePolishTools 다음에 실행):
--   ① data/vfx_sprites.lua 10종 규격 (가로 1줄 시트, 너비 <= 4096, blend = alpha|add)
--   ② 에셋이 있을 때(--missing-assets 아님): assets/vfx/*.png 10종 · assets/ui/*.png 11종 전부 로드 · 치수 일치 ·
--      VfxPlayer 프레임 진행 후 자동 종료 · Effects:vfx / draw 정상 렌더
--   ③ 빈 폴더(VfxSprites.set_dir) · 비활성(set_enabled(false)) · --missing-assets: play() 가 false 를 돌려주고
--      AttackMarks · ForgeStrike · Effects 가 기존 코드 폴백으로 오류 없이 동작
--   (--shots: smoke_vfx_combat.png — 10종 VFX 중간 프레임 견본) — 끝에 tools/SmokeInkVfx (패치 F 먹선 VFX)

local SmokeVfx = {}

local EMPTY_DIR = "smoke_vfx_empty"

local function check(condition, message)
    if not condition then
        error("SmokeVfx: " .. message, 2)
    end
end

local function kit()
    return require("tools.SmokeTraceBattle").kit
end

local function check_specs()
    local VFX = require("data.vfx_sprites")
    check(#VFX.order == 10, "expected 10 VFX specs, got " .. #VFX.order)
    for _, id in ipairs(VFX.order) do
        local s = VFX.effects[id]
        check(s ~= nil and s.frames >= 4 and s.frame_w > 0 and s.frame_h > 0, id .. " has valid frame metrics")
        check(s.frame_w * s.frames <= 4096, id .. " sheet width exceeds 4096px")
        check(s.blend == "alpha" or s.blend == "add", id .. " blend must be alpha or add")
    end
end

local function check_assets(missing_assets)
    local VFX = require("data.vfx_sprites")
    local VfxSprites = require("ui.VfxSprites")
    local UiSkin = require("ui.UiSkin")
    VfxSprites.set_dir(nil)
    VfxSprites.set_enabled(true)
    local vfx_status = VfxSprites.status()
    local skin_status = UiSkin.status()
    if missing_assets then
        for _, entry in ipairs(vfx_status) do
            check(not entry.found, "missing-assets must not find VFX " .. entry.id)
        end
        for _, entry in ipairs(skin_status) do
            check(not entry.found, "missing-assets must not find UI skin " .. entry.slot)
        end
        return 0, 0
    end
    for _, entry in ipairs(vfx_status) do
        local spec = VFX.effects[entry.id]
        check(entry.found, "missing VFX sheet " .. entry.path)
        check(entry.width == spec.frame_w * spec.frames and entry.height == spec.frame_h,
            string.format("VFX %s size %dx%d != %dx%d", entry.id, entry.width, entry.height, spec.frame_w * spec.frames, spec.frame_h))
        check(entry.width <= 4096, "VFX " .. entry.id .. " exceeds 4096px wide")
    end
    check(#skin_status == 16, "expected 16 UI skin slots")
    for _, entry in ipairs(skin_status) do
        check(entry.found and entry.width > 0 and entry.height > 0, "missing UI skin slot " .. entry.path)
    end
    return #vfx_status, #skin_status
end

local function check_playback(shots, missing_assets)
    local VFX = require("data.vfx_sprites")
    local VfxPlayer = require("systems.VfxPlayer")
    local VfxSprites = require("ui.VfxSprites")
    local Effects = require("ui.Effects")
    local AttackMarks = require("ui.AttackMarks")
    local Draw = require("ui.Draw")

    -- 빈 폴더 · 비활성 상태는 반드시 false 반환 (코드 폴백 보장)
    local player = VfxPlayer()
    VfxSprites.set_dir(EMPTY_DIR)
    check(not VfxSprites.play(player, "slash", 100, 100) and player:count() == 0, "empty VFX dir returns false")
    VfxSprites.set_dir(nil)
    VfxSprites.set_enabled(false)
    check(not VfxSprites.play(player, "slash", 100, 100), "disabled VFX returns false")
    VfxSprites.set_enabled(true)

    -- 패치 F: 뿌연 원형 점 시트(soft)는 기본으로 먹선 폴백 — 시트 재생 경로는 replace_soft_sheets 를 잠시 끄고 검사한다
    local INK = require("data.ink_vfx")
    check(INK.replace_soft_sheets and VfxSprites.replaced("hit_spark") and not VfxSprites.replaced("slash"),
        "soft Kenney sheets are replaced by ink by default")
    check(not VfxSprites.play(player, "hit_spark", 100, 100), "a replaced soft sheet does not play (ink fallback)")
    INK.replace_soft_sheets = false
    local fx = Effects()
    local marks = AttackMarks(fx)
    for _, style in ipairs({ "fire", "lightning", "frost", "physical", "curse" }) do
        marks:impact(style, 640, 360, 48)
    end
    if missing_assets then
        INK.replace_soft_sheets = true
        check(fx:vfx_count() == 0, "missing-assets uses code fallback with zero sprite VFX")
        return
    end
    check(fx:vfx_count() >= 5, "combat impacts spawn 2D VFX sprite instances")
    fx:update(2.0)
    check(fx:vfx_count() == 0, "completed VFX instances expire cleanly")

    -- 10종 중간 프레임 견본 렌더 (--shots: smoke_vfx_combat.png)
    local showcase = VfxPlayer()
    local labels = {}
    for i, id in ipairs(VFX.order) do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        local cx, cy = 150 + col * 245, 200 + row * 310
        local spec = VFX.effects[id]
        check(VfxSprites.play(showcase, id, cx, cy, { scale = 1.15 }), "play failed for " .. id)
        local inst = showcase:instances()[#showcase:instances()]
        inst.time = (spec.frames * 0.35) / spec.fps
        inst.frame = math.max(1, math.min(spec.frames, math.floor(inst.time * spec.fps) + 1))
        labels[#labels + 1] = { x = cx - 100, y = cy + 115, text = id .. " (" .. spec.blend .. ")" }
    end
    local img = kit().render("smoke_vfx_combat.png", shots, function()
        Draw.clear({ 0.08, 0.07, 0.09 })
        VfxSprites.draw(showcase)
        for _, item in ipairs(labels) do
            Draw.text(item.text, item.x, item.y, 200, "center", 14, { 0.9, 0.85, 0.72 })
        end
    end)
    INK.replace_soft_sheets = true
    check(kit().brightness(img, 50, 80, 1180, 560) > 0.09, "rendered VFX showcase should contain visible sprites")
end

local function check_native_vfx(shots)
    local Brushes = require("ui.ParticleBrushes")
    local Emitters = require("ui.AmbientEmitters")
    local Shockwave = require("ui.ShockwaveShader")
    local UiSheen = require("ui.UiSheen")
    local ForgeShader = require("ui.ForgeShader")
    local CursorFx = require("ui.CursorFx")
    local StatusVfx = require("ui.StatusVfx")
    local Monster = require("entities.Monster")
    local Draw = require("ui.Draw")
    local CURSORS = require("data.cursors")

    for _, name in ipairs(Brushes.names()) do
        local img = Brushes.get(name)
        check(img ~= nil and img:getWidth() == Brushes.size() and img:getHeight() == Brushes.size(), "brush " .. name .. " valid")
    end
    check(Shockwave.available() and UiSheen.available() and ForgeShader.available(), "native VFX shaders compiled")

    local emitters = Emitters()
    check(emitters:available(), "GPU ParticleSystem ambient emitters available")
    emitters:update(0.2, "day")
    emitters:update(0.2, "night")
    check(emitters:counts() > 0, "ambient emitters spawn live GPU particles")

    CursorFx.clear()
    CursorFx.spawn_click(300, 300, "hover", CURSORS.states.hover.ripple, false)
    CursorFx.spawn_click(460, 300, "default", CURSORS.hammer.ripple, true)
    CursorFx.spawn_click(620, 300, "appraise", CURSORS.states.appraise.ripple, false)
    check(CursorFx.ripple_count() == 3 and CursorFx.particle_count() >= 12, "click ripples and particles spawned")
    CursorFx.update(0.08)

    local burn = Monster("goblin", 240, 520)
    burn:apply_burn(5, 3)
    local slow = Monster("ogre", 520, 520)
    slow:apply_slow(0.5, 3)
    local shock = Monster("shield_bearer", 800, 520)
    shock:apply_shock(3)

    local img = kit().render("smoke_vfx_native.png", shots, function()
        Draw.clear({ 0.07, 0.06, 0.09 })
        -- 상단: 충격파 링(금빛·먹물·보라) + UI 광택 카드 + 용광로 열기 · 균열 셰이더
        Shockwave.draw(160, 140, 68, { 1, 0.84, 0.34 }, 0.95, 0.35, 6, { seed = 1.2 })
        Shockwave.draw(320, 140, 62, { 0.03, 0.02, 0.03 }, 0.9, 0.4, 9, { seed = 2.4, ink = true })
        Shockwave.draw(480, 140, 68, { 0.72, 0.36, 1.0 }, 0.95, 0.45, 6, { seed = 4.1 })
        love.graphics.setColor(0.14, 0.10, 0.12, 1)
        love.graphics.rectangle("fill", 590, 80, 210, 120, 12, 12)
        UiSheen.draw(590, 80, 210, 120, { corner = 12, sweep = 0.52, band = 0.38, rim = 0.42, tint = { 1, 0.84, 0.36 }, time = 1.2 })
        ForgeShader.draw_heat(840, 75, 130, 130, 0.78, 1.4)
        ForgeShader.draw_shatter(1080, 140, 72, 0.28, 1.4)
        -- 중단: 클릭 파티클 · 파동 (호버 / 망치 / UV 감정)
        CursorFx.draw()
        -- 하단: 상태이상 오버레이 (화상 / 둔화 / 감전) + GPU 환경 이미터
        emitters:draw_motes()
        StatusVfx.draw(burn, 1.2)
        StatusVfx.draw(slow, 1.2)
        StatusVfx.draw(shock, 1.2)
    end)
    check(kit().brightness(img, 80, 60, 1100, 560) > 0.04, "native VFX showcase renders visible pixels")

    -- 셰이더/브러시 비활성 폴백 무오류 확인
    Shockwave.set_enabled(false)
    UiSheen.set_enabled(false)
    ForgeShader.set_enabled(false)
    Brushes.set_enabled(false)
    check(not Shockwave.draw(100, 100, 40, { 1, 1, 1 }, 1, 0.5, 4), "disabled ShockwaveShader returns false")
    check(not UiSheen.draw(0, 0, 100, 40), "disabled UiSheen returns false")
    check(not ForgeShader.draw_heat(0, 0, 100, 100, 0.5, 1), "disabled ForgeShader returns false")
    Shockwave.set_enabled(true)
    UiSheen.set_enabled(true)
    ForgeShader.set_enabled(true)
    Brushes.set_enabled(true)
    CursorFx.update(1.0)
    check(CursorFx.ripple_count() == 0 and CursorFx.particle_count() == 0, "click VFX expire cleanly")
end

function SmokeVfx.run(log, shots, missing_assets)
    local ok, err = pcall(function()
        check_specs()
        local vfx_n, skin_n = check_assets(missing_assets)
        check_playback(shots, missing_assets)
        check_native_vfx(shots)
        log("vfx ok (%d VFX sheets, %d UI skin slots, native brushes/ParticleSystem/3 GLSL shaders/CursorFx/StatusVfx verified)",
            vfx_n, skin_n)
    end)
    require("ui.VfxSprites").set_dir(nil)
    require("ui.VfxSprites").set_enabled(true)
    require("data.ink_vfx").replace_soft_sheets = true
    require("ui.ShockwaveShader").set_enabled(true)
    require("ui.UiSheen").set_enabled(true)
    require("ui.ForgeShader").set_enabled(true)
    require("ui.ParticleBrushes").set_enabled(true)
    require("ui.CursorFx").clear()
    if not ok then
        error(err, 0)
    end
    require("tools.SmokeInkVfx").run(log, shots, missing_assets)      -- 패치 F 먹선 VFX · UV 돋보기 PNG 훅
end

return SmokeVfx
