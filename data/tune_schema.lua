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
        { id = "motion", demo = "lane", items = {       -- 패치 D-2 몸놀림 (ui/LaneHeroMotion · ui/EntityMotion) · 격자 시트 (ui/SheetBodies)
            { path = "animations.hero.motion.windup", label = "hero_windup", min = 0.04, max = 0.4, step = 0.01 },
            { path = "animations.hero.motion.lunge", label = "hero_lunge", min = 0, max = 40, step = 1 },
            { path = "animations.hero.motion.recover", label = "hero_recover", min = 0.06, max = 0.6, step = 0.01 },
            { path = "animations.death.time", label = "death_time", min = 0.15, max = 1.2, step = 0.01 },
            { path = "battle_anim.defaults.scale", label = "sheet_scale", min = 0.6, max = 1.8, step = 0.01 },
            { path = "battle_anim.defaults.fps", label = "sheet_fps", min = 10, max = 60, step = 1 },
            { path = "battle_anim.play.hurt_share", label = "hurt_share", min = 0.05, max = 1, step = 0.01 },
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
        { id = "vfx", demo = "forge", items = {
            { path = "ui.fx.particle_density", label = "particle_density", min = 0.25, max = 2.0, step = 0.05 },
            { path = "ui.fx.shader_intensity", label = "shader_intensity", min = 0.2, max = 2.0, step = 0.05 },
            { path = "ui.fx.ui_sheen", label = "ui_sheen", min = 0.0, max = 2.0, step = 0.05 },
        } },
        { id = "ramp", demo = "ramp", items = {        -- 패치 E 일차 체력 곡선 (systems/DayHpRamp)
            { path = "combat.day_hp_ramp.start", label = "ramp_start", min = 1, max = 20, step = 1 },
            { path = "combat.day_hp_ramp.curve", label = "ramp_curve", min = 0.6, max = 3, step = 0.05 },
            { path = "combat.day_hp_ramp.tail", label = "ramp_tail", min = 0, max = 1, step = 0.05 },
            { path = "combat.day_hp_ramp.tail_days", label = "ramp_tail_days", min = 10, max = 200, step = 5 },
            { path = "difficulties.modes.apprentice.hp_ramp", label = "ramp_apprentice", min = 1, max = 3, step = 0.05 },
            { path = "difficulties.modes.broker.hp_ramp", label = "ramp_broker", min = 1, max = 3, step = 0.05 },
            { path = "difficulties.modes.veteran.hp_ramp", label = "ramp_veteran", min = 1, max = 3, step = 0.05 },
            { path = "difficulties.modes.abyss.hp_ramp", label = "ramp_abyss", min = 1, max = 3, step = 0.05 },
            { path = "difficulties.modes.master_trace.hp_ramp", label = "ramp_master_trace", min = 1, max = 3, step = 0.05 },
            { path = "portal_combat.hp_ramp_share", label = "ramp_portal", min = 0, max = 1.5, step = 0.05 },
        } },
        { id = "buffs", demo = "buffs", items = {       -- 패치 E 몬스터 버프 스킬 (systems/MonsterBuffs · LaneBuffSkills)
            { path = "monster_buffs.floor", label = "buff_floor", min = 0.1, max = 1, step = 0.05 },
            { path = "monster_buffs.buffs.shield_1hit.duration", label = "buff_shield_time", min = 2, max = 16, step = 0.5 },
            { path = "monster_buffs.buffs.atk_x2.duration", label = "buff_atk_time", min = 1, max = 12, step = 0.5 },
            { path = "monster_buffs.buffs.def_x2.duration", label = "buff_def_time", min = 1, max = 12, step = 0.5 },
            { path = "monster_buffs.buffs.hp_up.duration", label = "buff_hp_time", min = 1, max = 16, step = 0.5 },
            { path = "monster_buffs.buffs.hp_up.hp_mult", label = "buff_hp_mult", min = 1, max = 2, step = 0.05 },
            { path = "monster_buffs.skills.ally_shield_3.cooldown", label = "skill_shield_cd", min = 3, max = 30, step = 0.5 },
            { path = "monster_buffs.skills.ally_hp_3.cooldown", label = "skill_hp_cd", min = 3, max = 30, step = 0.5 },
            { path = "monster_buffs.skills.ally_atk_3.cooldown", label = "skill_atk_cd", min = 3, max = 30, step = 0.5 },
            { path = "monster_buffs.skills.ally_def_3.cooldown", label = "skill_def_cd", min = 3, max = 30, step = 0.5 },
            { path = "monster_buffs.skills.self_fortify_5s.cooldown", label = "skill_fortify_cd", min = 3, max = 30, step = 0.5 },
            { path = "monster_buffs.lane.share.to", label = "skill_share", min = 0, max = 1, step = 0.05 },
            { path = "monster_buffs.hexes.cooldown", label = "hex_cd", min = 2, max = 30, step = 0.5 },
            { path = "monster_buffs.hexes.kinds.goo.rate", label = "hex_goo_rate", min = 0.1, max = 1, step = 0.05 },
            { path = "monster_buffs.hexes.kinds.curse.attack", label = "hex_curse_attack", min = 0.1, max = 1, step = 0.05 },
            { path = "monster_buffs.hexes.kinds.goo.duration", label = "hex_goo_time", min = 1, max = 15, step = 0.5 },
            { path = "monster_buffs.hexes.kinds.curse.duration", label = "hex_curse_time", min = 1, max = 15, step = 0.5 },
            { path = "monster_buffs.icons.size", label = "buff_icon_size", min = 12, max = 32, step = 1 },
            { path = "monster_buffs.icons.gap", label = "buff_icon_gap", min = 0, max = 10, step = 1 },
        } },
        { id = "ink", demo = "ink_click", items = {      -- 패치 F 먹선 이펙트 (data/ink_vfx.lua — ui/InkTextures · InkFx · CursorFx)
            { path = "ink_vfx.density", label = "ink_density", min = 0.25, max = 2.0, step = 0.05 },
            { path = "ink_vfx.outline", label = "ink_outline", min = 0, max = 1, step = 0.05 },
            { path = "ink_vfx.outline_px", label = "ink_outline_px", min = 0, max = 5, step = 0.1 },
            { path = "ink_vfx.tone.saturation", label = "ink_saturation", min = 0.2, max = 1, step = 0.02 },
            { path = "ink_vfx.recipes.cursor_click.arc_size", label = "click_size", min = 8, max = 60, step = 1 },
            { path = "ink_vfx.recipes.cursor_click.arc_life", label = "click_life", min = 0.08, max = 0.5, step = 0.01 },
        } },
        { id = "ink_strike", demo = "ink_strike", items = {
            { path = "ink_vfx.recipes.hero_strike.arc_size", label = "strike_arc", min = 0.8, max = 4, step = 0.05 },
            { path = "ink_vfx.recipes.hero_strike.arc_life", label = "strike_arc_life", min = 0.08, max = 0.5, step = 0.01 },
            { path = "ink_vfx.recipes.hero_strike.stamp_size", label = "strike_stamp", min = 0.4, max = 3, step = 0.05 },
            { path = "ink_vfx.recipes.hero_strike.stamp_life", label = "strike_stamp_life", min = 0.04, max = 0.3, step = 0.01 },
            { path = "ink_vfx.recipes.hero_strike.gravity", label = "strike_gravity", min = 0, max = 2000, step = 20 },
            { path = "ink_vfx.recipes.hero_strike.spin", label = "strike_spin", min = 0, max = 30, step = 1 },
        } },
        { id = "ink_link", demo = "ink_link", items = {
            { path = "ink_vfx.recipes.skill_link.time", label = "link_time", min = 0.2, max = 1.2, step = 0.02 },
            { path = "ink_vfx.recipes.skill_link.travel", label = "link_travel", min = 0.2, max = 0.95, step = 0.01 },
            { path = "ink_vfx.recipes.skill_link.width", label = "link_width", min = 2, max = 16, step = 0.5 },
            { path = "ink_vfx.recipes.skill_link.lift", label = "link_lift", min = 0, max = 0.9, step = 0.02 },
            { path = "ink_vfx.recipes.telegraph.sigil_size", label = "sigil_size", min = 1, max = 4, step = 0.05 },
            { path = "ink_vfx.recipes.telegraph.spin", label = "sigil_spin", min = 0, max = 8, step = 0.1 },
        } },
        { id = "absorb", demo = "absorb", items = {     -- 무기 흡수: 재료가 빨려 드는 연출 (ui/AbsorbSelect · ui/AbsorbFx)
            { path = "animations.absorb.pull", label = "absorb_pull", min = 0.2, max = 1.5, step = 0.01 },
            { path = "animations.absorb.stagger", label = "absorb_stagger", min = 0, max = 0.5, step = 0.01 },
            { path = "animations.absorb.swirl", label = "absorb_swirl", min = 0, max = 140, step = 2 },
            { path = "animations.absorb.spin", label = "absorb_spin", min = 0, max = 16, step = 0.5 },
            { path = "animations.absorb.vortex", label = "absorb_vortex", min = 20, max = 140, step = 2 },
        } },
    },
    -- 효과음 탭: 소리마다 "audio.sfx.<이름>.volume" · "audio.sfx.<이름>.jitter"(분류 지터 폭 배율, 0 = 끔) — 루프는 "audio.loops.<이름>.volume"
    sfx = {
        volume = { min = 0, max = 1.5, step = 0.05 },
        jitter = { min = 0, max = 2, step = 0.25 },
    },
    -- 후처리 탭(ui/TunePanelPostFx): master = 마스터 ON/OFF 경로, 그룹마다 toggle = 그 효과 ON/OFF 경로(true / false) ·
    -- items = 슬라이더 (기본값은 data/post_fx.lua). 그룹 id = moonshine 효과 이름 (로케일 tune.postfx.groups.<id>)
    post_fx = {
        master = "post_fx.enabled",
        groups = {
            { id = "vignette", toggle = "post_fx.vignette.enabled", items = {
                { path = "post_fx.vignette.opacity", label = "opacity", min = 0, max = 0.8, step = 0.01 },
                { path = "post_fx.vignette.radius", label = "radius", min = 0.3, max = 1.6, step = 0.01 },
                { path = "post_fx.vignette.softness", label = "softness", min = 0.05, max = 1.2, step = 0.01 },
            } },
            { id = "colorgradesimple", toggle = "post_fx.colorgradesimple.enabled", items = {
                { path = "post_fx.colorgradesimple.factors.1", label = "r", min = 0.7, max = 1.3, step = 0.01 },
                { path = "post_fx.colorgradesimple.factors.2", label = "g", min = 0.7, max = 1.3, step = 0.01 },
                { path = "post_fx.colorgradesimple.factors.3", label = "b", min = 0.7, max = 1.3, step = 0.01 },
            } },
            { id = "glow", toggle = "post_fx.glow.enabled", items = {
                { path = "post_fx.glow.strength", label = "strength", min = 0, max = 8, step = 1 },
                { path = "post_fx.glow.min_luma", label = "min_luma", min = 0.5, max = 1.0, step = 0.01 },
            } },
            { id = "chromasep", toggle = "post_fx.chromasep.enabled", items = {
                { path = "post_fx.chromasep.peak_radius", label = "peak_radius", min = 0, max = 12, step = 0.5 },
                { path = "post_fx.chromasep.decay_sec", label = "decay_sec", min = 0.04, max = 0.6, step = 0.01 },
            } },
        },
    },
    -- UI 탭: 스킨 슬롯 여백 "ui_skin.slots.<슬롯>.left|right|top|bottom" · 배율 "scale"
    ui = {
        inset = { min = 0, max = 96, step = 1 },
        scale = { min = 0.25, max = 1.5, step = 0.05 },
        sides = { "left", "right", "top", "bottom" },
    },
}
