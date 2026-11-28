-- tools/SmokeAudioD1.lua
-- 패치 D-1 소리 검사 (SmokeTest 가 SmokeSfxDrafts 다음에 실행 — systems/AudioEvents · data/audio.lua 의 weapon_sounds · blind_reveal,
-- 팩 원본을 변환한 assets/sfx_custom/*.ogg):
--   ① 무기 원형마다 발사음 종류 · 소리 이름(모양 → 종류 → 소리, impact 지터 분류) · 종류 5개 이상 · 에셋이 있으면 모두 적재 ·
--      실제 combat:fired 가 그 소리를 요청 · 종류가 없는 모양은 예전 공용 발사음
--   ② [바로 매입] 정체 공개: 위조품(가짜 인장 + 낮은 진짜 등급) · 균열 + 부풀린 등급 = 숨은 문제 2 → 다중 결함음,
--      균열 하나 = 1 → 평소 적발음(uv_defect_reveal), 깨끗한 유물 = 정체 공개음 없음 (Audio.play 를 잠시 기록기로 바꿔 실제 요청을 본다)
--   ③ 종류 소리 파일이 없으면(교체 폴더를 끄고 그 소리 경로만 없는 파일로 다시 읽기) 공용 발사음 · 다중 결함음이 없으면 평소 적발음
--   --missing-assets 면 적재 검사만 건너뛰고(소리가 하나도 없다) 요청 경로는 그대로 본다.

local SmokeAudioD1 = {}

local function check(condition, message)
    if not condition then
        error("SmokeAudioD1: " .. message, 2)
    end
end

local EventBus = require("core.EventBus")
local Audio = require("systems.Audio")
local AudioBank = require("systems.AudioBank")
local AudioEvents = require("systems.AudioEvents")
local Item = require("entities.Item")
local AUDIO = require("data.audio")
local ITEMS = require("data.items")

local function always() return true end

-- Audio.play 를 잠시 기록기로 바꿔 fn 을 돌리고, 요청된 소리 이름 집합을 돌려준다
local function requests(fn)
    local asked = {}
    local real = Audio.play
    Audio.play = function(name)
        asked[name] = (asked[name] or 0) + 1
        return true
    end
    local ok, err = pcall(fn)
    Audio.play = real
    if not ok then
        error(err, 0)
    end
    return asked
end

local function fire(proto_id)
    return requests(function()
        EventBus.emit("combat:fired", { item = Item(proto_id), x = 300, y = 300, tx = 600, ty = 300, color = { 1, 1, 1 } })
    end)
end

local function weapon_ids()
    local ids = {}
    for id, proto in pairs(ITEMS.prototypes) do
        if proto.category == "weapon" then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

local EXPECT = {        -- 대표 무기 → 종류 (data/items.lua 의 shape)
    flame_sword = "blade", hex_scythe = "blade", cursed_dagger = "thrust", frost_crossbow = "bow", inferno_musket = "gun",
    lightning_orb = "spell", storm_rod = "spell", necro_codex = "spell", midas_gauntlet = "blunt", coin_golem = "blunt",
    starforge_hammer = "blunt",
}

local function check_mapping(missing_assets)
    local kinds, rows = {}, {}
    local ids = weapon_ids()
    check(#ids >= 11, "all weapon prototypes are listed (" .. #ids .. ")")
    for _, id in ipairs(ids) do
        local proto = ITEMS.prototypes[id]
        local kind, sound = AudioEvents.weapon_sound(proto)
        check(kind ~= nil and sound ~= nil, id .. " resolves to a sound category")
        check(EXPECT[id] == nil or EXPECT[id] == kind, id .. " is a " .. tostring(EXPECT[id]) .. " weapon, got " .. tostring(kind))
        local spec = AUDIO.sfx[sound]
        check(spec ~= nil and spec.category == "impact", sound .. " is a registered impact (jittered) sound")
        check(AudioEvents.shot_for(proto, always) == sound, id .. " plays its category sound when it is loaded")
        check(missing_assets or Audio.has(sound), sound .. " loads from assets/sfx_custom")
        check(fire(id)[missing_assets and AudioEvents.shot_for(proto, Audio.has) or sound] == 1,
            "combat:fired from " .. id .. " requests " .. sound)
        if kinds[kind] == nil then
            kinds[kind] = true
            rows[#rows + 1] = kind
        end
    end
    check(#rows >= 5, "weapons split into at least 5 sound categories (" .. #rows .. ")")
    check(AudioEvents.shot_for({ shape = "pebble", projectile = "laser" }, always) == AUDIO.weapon_sounds.generic.laser
        and AudioEvents.shot_for({ shape = "pebble", projectile = "bullet" }, always) == AUDIO.weapon_sounds.generic.default,
        "a shape without a category keeps the old generic shot")
    table.sort(rows)
    return #ids, rows
end

-- 작업대를 비우고 손님 유물을 올려 감정 없이 산다 → identity_revealed payload, 요청된 소리
local function blind_buy(w, item)
    local current = w.appraisal:bench_item()
    if current ~= nil then
        w.inventory:remove(current)
    end
    local caught = nil
    local probe = {}
    EventBus.subscribe("appraisal:identity_revealed", function(p) caught = p end, { owner = probe })
    local asked = requests(function()
        w.appraisal:present_customer(item)
        check(w.appraisal:buy(), "the blind buy goes through")
    end)
    EventBus.unsubscribe_owner(probe)
    w.inventory:remove(item)
    check(caught ~= nil and caught.item == item, "a blind buy reveals the identity")
    return caught, asked
end

local function check_reveal()
    local Workshop = require("systems.Workshop")
    local REVEAL = AUDIO.blind_reveal
    local multi = Audio.has(REVEAL.multi) and REVEAL.multi or REVEAL.single     -- --missing-assets: 다중 결함음 대신 평소 적발음
    local w = Workshop({ difficulty = "broker" })
    w.gold = 100000
    local mark = { x = 0, y = 0 }
    local cases = {
        { "forged", Item("flame_sword", { grade = "common", claimed_grade = "rare", flaw = "forged", flaw_mark = mark }), 2 },
        { "crack + inflated grade", Item("frost_crossbow", { grade = "common", claimed_grade = "legendary", flaw = "crack",
            flaw_mark = mark }), 2 },
        { "curse only", Item("storm_rod", { grade = "rare", flaw = "curse", flaw_mark = mark }), 1 },
        { "crack only", Item("coin_golem", { grade = "rare", flaw = "crack", flaw_mark = mark }), 1 },
        { "clean", Item("flame_sword", { grade = "rare" }), 0 },
    }
    for _, case in ipairs(cases) do
        local label, item, defects = case[1], case[2], case[3]
        local payload, asked = blind_buy(w, item)
        check(payload.defects == defects, label .. ": " .. defects .. " hidden problems (got " .. tostring(payload.defects) .. ")")
        check((asked.coin_buy or 0) == 1, label .. ": the purchase coin still plays")
        if defects >= REVEAL.multi_at then
            check((asked[multi] or 0) == 1 and (multi == REVEAL.single or asked[REVEAL.single] == nil),
                label .. ": the heavy multi-defect reveal plays instead of the single one")
        elseif defects > 0 then
            check(payload.hidden and asked[REVEAL.single] == 1 and asked[REVEAL.multi] == nil, label .. ": the usual reveal sound plays")
        else
            check(not payload.hidden and asked[REVEAL.single] == nil and asked[REVEAL.multi] == nil, label .. ": no reveal sound")
        end
    end
    w:destroy()
    check(AudioEvents.reveal_for({ defects = 2, hidden = true }, function(name) return name ~= REVEAL.multi end) == REVEAL.single,
        "a missing multi-defect file falls back to the single reveal sound")
    check(AudioEvents.reveal_for({ defects = 0, hidden = false }, always) == nil, "a clean blind buy has no reveal sound")
    return #cases
end

-- 종류 소리 파일이 없을 때: 교체 폴더를 끄고 shoot_blade 의 경로만 없는 파일로 바꿔 다시 읽는다 → 공용 발사음
local function check_missing_file(missing_assets)
    local spec = AUDIO.sfx.shoot_blade
    local file, custom_on = spec.file, AudioBank.custom_enabled()
    local sword = ITEMS.prototypes.flame_sword
    check(AudioEvents.shot_for(sword, function(name) return name ~= "shoot_blade" end) == AUDIO.weapon_sounds.generic.default,
        "an unloaded category sound falls back to the generic shot")
    AudioBank.set_custom_enabled(false)
    spec.file = "assets/sfx_custom/smoke_missing_shoot_blade.ogg"
    local ok, err = pcall(function()
        Audio.reload()
        check(not Audio.has("shoot_blade"), "the blade sound file is gone")
        local asked = fire("flame_sword")
        check(asked[AUDIO.weapon_sounds.generic.default] == 1 and asked.shoot_blade == nil,
            "combat:fired with the blade file missing requests shoot_bullet")
        check(missing_assets or Audio.has("shoot_bullet"), "the generic shot is still loaded")
    end)
    spec.file = file
    AudioBank.set_custom_enabled(custom_on)
    Audio.reload()
    if not ok then
        error(err, 0)
    end
    check(missing_assets or Audio.has("shoot_blade"), "reloading restores the blade sound")
end

function SmokeAudioD1.run(log, shots, missing_assets)
    Audio.init()
    local weapons, kinds = check_mapping(missing_assets)
    local cases = check_reveal()
    check_missing_file(missing_assets)
    log("audio D-1 ok (%d weapons -> %d shot categories: %s; blind-buy reveal %d cases: 2 hidden = %s, 1 = %s, 0 = silent; "
        .. "missing category file -> generic shot)", weapons, #kinds, table.concat(kinds, ", "), cases,
        AUDIO.blind_reveal.multi, AUDIO.blind_reveal.single)
end

return SmokeAudioD1
