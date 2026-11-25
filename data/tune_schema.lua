-- data/tune_schema.lua
-- --tune 패널(ui/TunePanel)이 보여 주는 조절 항목과 슬라이더 범위. 로직 없음.
-- path = data/tune_overrides.lua 와 같은 경로("data 모듈.필드.필드"), label = 로케일 tune.item.<label>, min · max · step = 슬라이더.
-- 손맛 탭은 그룹마다 [테스트] 데모(demo — ui/TunePanelDemos)가 있다. 기본값은 각 data 파일 그대로이고 여기서는 범위만 정한다.

return {
    feel = {
        { id = "forge", demo = "forge", items = {
            { path = "forge.anticipation", label = "anticipation", min = 0.05, max = 0.6, step = 0.01 },
            { path = "forge.risky_anticipation", label = "risky_anticipation", min = 0.1, max = 1.0, step = 0.01 },
            { path = "forge.strike.shake", label = "shake", min = 0, max = 1.5, step = 0.01 },
            { path = "forge.strike.shake_big", label = "shake_big", min = 0, max = 1.5, step = 0.01 },
            { path = "forge.strike.shake_break", label = "shake_break", min = 0, max = 2.0, step = 0.01 },
            { path = "forge.strike.sparks", label = "sparks", min = 0, max = 120, step = 1 },
            { path = "forge.strike.sparks_big", label = "sparks_big", min = 0, max = 200, step = 1 },
        } },
        { id = "lane", demo = "lane", items = {
            { path = "hero.lane.speed", label = "lane_speed", min = 100, max = 400, step = 5 },
            { path = "hero.lane.engage", label = "lane_engage", min = 40, max = 240, step = 5 },
            { path = "hero.lane.stagger", label = "lane_stagger", min = 0, max = 1.2, step = 0.05 },
            { path = "ui.chain.window", label = "chain_window", min = 0.5, max = 3, step = 0.1 },
            { path = "ui.chain.show", label = "chain_show", min = 2, max = 10, step = 1 },
            { path = "ui.chain.burst", label = "chain_burst", min = 4, max = 20, step = 1 },
            { path = "ui.chain.style", label = "chain_style", min = 1, max = 2, step = 1 },
        } },
        { id = "portal", demo = "portal", items = {
            { path = "portal_combat.hero.speed", label = "portal_speed", min = 120, max = 420, step = 5 },
            { path = "portal_combat.hero.roll.distance", label = "roll_distance", min = 60, max = 260, step = 5 },
            { path = "portal_combat.hero.roll.time", label = "roll_time", min = 0.08, max = 0.5, step = 0.01 },
            { path = "hero.base.roll_invuln", label = "roll_invuln", min = 0, max = 0.6, step = 0.01 },
            { path = "portal_combat.hero.block.just_window", label = "just_window", min = 0.05, max = 0.5, step = 0.01 },
            { path = "portal_combat.feel.just_slow.real", label = "slow_time", min = 0, max = 0.6, step = 0.01 },
            { path = "portal_combat.feel.just_slow.scale", label = "slow_scale", min = 0.05, max = 1.0, step = 0.01 },
            { path = "portal_combat.feel.zoom.scale", label = "zoom", min = 1.0, max = 1.25, step = 0.005 },
            { path = "portal_combat.resonance.freeze", label = "freeze", min = 0, max = 0.8, step = 0.01 },
        } },
    },
    -- 효과음 탭: 소리마다 "audio.sfx.<이름>.volume" · "audio.sfx.<이름>.jitter"(분류 지터 폭 배율, 0 = 끔) — 루프는 "audio.loops.<이름>.volume"
    sfx = {
        volume = { min = 0, max = 1.5, step = 0.05 },
        jitter = { min = 0, max = 2, step = 0.25 },
    },
    -- UI 탭: 스킨 슬롯 여백 "ui_skin.slots.<슬롯>.left|right|top|bottom" (원본 이미지 픽셀)
    ui = {
        inset = { min = 0, max = 96, step = 1 },
        sides = { "left", "right", "top", "bottom" },
    },
}
