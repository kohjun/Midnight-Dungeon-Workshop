-- tools/SmokeSuite.lua
-- 스모크 테스트 모듈 목록 (tools/SmokeTest 가 시나리오 전에 차례로 돌린다).
--   기본(lovec . --smoke-test)      = 핵심(core) 모듈만 — 규칙 · 경제 · 전투 · 장비 · 진화 · 포탈 · 툴팁 · 로케일
--   전체(lovec . --smoke-test --full) = 아래 순서 그대로 모두 (예전 전체 실행과 같은 순서 — 앞 모듈이 남긴 상태에 기대는
--                                      검사가 있을 수 있어 순서를 바꾸지 않는다)
-- 항목: { 모듈 이름, 부르는 함수(ctx, log), core = 핵심 여부 } — run 의 인자 순서가 모듈마다 달라 함수로 감싼다.

local SmokeSuite = {}

local function mod(name)
    return require("tools." .. name)
end

local SUITE = {
    { "SmokeSystems", function(c, log) mod("SmokeSystems").run(log, c.missing_assets) end, core = true },
    { "SmokeStory", function(c, log) mod("SmokeStory").run(log, c.shots) end, core = true },
    { "SmokeStoryArt", function(c, log) mod("SmokeStoryArt").run(log, c.shots, c.missing_assets) end },
    { "SmokeFonts", function(_, log) mod("SmokeFonts").run(log) end, core = true },
    { "SmokeText", function(c, log) mod("SmokeText").run(log, c.shots) end },
    { "SmokeSim", function(c, log) mod("SmokeSim").run(c.shots, log) end, core = true },
    { "SmokeEconomy", function(_, log) mod("SmokeEconomy").run(log) end, core = true },
    { "SmokeSummons", function(c, log) mod("SmokeSummons").run(log, c.shots) end },
    { "SmokeUpgradeTree", function(_, log) mod("SmokeUpgradeTree").run(log) end, core = true },
    { "SmokeProgression", function(c, log) mod("SmokeProgression").run(log, c.shots) end },
    { "SmokeAwaken", function(c, log) mod("SmokeAwaken").run(log, c.shots) end },
    { "SmokeContracts", function(c, log) mod("SmokeContracts").run(log, c.shots) end },
    { "SmokeGuild", function(c, log) mod("SmokeGuild").run(log, c.shots) end },
    { "SmokeQuests", function(_, log) mod("SmokeQuests").run(log) end, core = true },
    { "SmokeGuildOverhaul", function(c, log) mod("SmokeGuildOverhaul").run(log, c.shots, c.missing_assets) end },
    { "SmokeShopArt", function(c, log) mod("SmokeShopArt").run(log, c.shots, c.missing_assets) end },
    { "SmokeForge", function(c, log) mod("SmokeForge").run(log, c.shots) end, core = true },
    { "SmokeWear", function(_, log) mod("SmokeWear").run(log) end },
    { "SmokeCurse", function(_, log) mod("SmokeCurse").run(log) end },
    { "SmokeBalanceReport", function(_, log) mod("SmokeBalanceReport").run(log) end },
    { "SmokeWaves", function(c, log) mod("SmokeWaves").run(log, c.shots) end, core = true },             -- + 체력 곡선 · 몬스터 버프
    { "SmokeCrowd", function(_, log) mod("SmokeCrowd").run(log) end },
    { "SmokeNightRoles", function(c, log) mod("SmokeNightRoles").run(log, c.missing_assets) end },
    { "SmokeBosses", function(_, log) mod("SmokeBosses").run(log) end, core = true },                    -- + 분기 군주
    { "SmokeCollection", function(c, log) mod("SmokeCollection").run(log, c.missing_assets) end },
    { "SmokeMasterTrace", function(_, log) mod("SmokeMasterTrace").run(log) end },
    { "SmokeTraceScreens", function(c, log) mod("SmokeTraceScreens").run(log, c.shots, c.missing_assets) end },
    { "SmokeTraceUI", function(c, log) mod("SmokeTraceUI").run(log, c.shots) end },
    { "SmokeTraceBattle", function(c, log) mod("SmokeTraceBattle").run(log, c.shots) end },
    { "SmokeEvolution", function(c, log) mod("SmokeEvolution").run(log, c.shots) end, core = true },     -- + 흡수 조작 · 호버
    { "SmokeAuctionHistory", function(c, log) mod("SmokeAuctionHistory").run(log, c.shots) end },
    { "SmokeWard", function(c, log) mod("SmokeWard").run(log) end },
    { "SmokeGradeReveal", function(c, log) mod("SmokeGradeReveal").run(log, c.shots, c.missing_assets) end },   -- 감정 등급 판명 연출 · 소리
    { "SmokePatchB", function(c, log) mod("SmokePatchB").run(log, c.shots) end },
    { "SmokePatchC", function(c, log) mod("SmokePatchC").run(log, c.shots) end },
    { "SmokeLaneHero", function(c, log) mod("SmokeLaneHero").run(log, c.shots, c.missing_assets) end },
    { "SmokeNightUI", function(c, log) mod("SmokeNightUI").run(log, c.shots) end },
    { "SmokeRelicCombos", function(_, log) mod("SmokeRelicCombos").run(log) end, core = true },
    { "SmokeComboLinks", function(c, log) mod("SmokeComboLinks").run(log, c.shots) end },
    { "SmokeComboEffects", function(c, log) mod("SmokeComboEffects").run(log, c.shots) end },
    { "SmokeComboCodex", function(c, log) mod("SmokeComboCodex").run(log, c.shots) end },
    { "SmokeReadability", function(c, log) mod("SmokeReadability").run(log, c.shots) end, core = true }, -- 툴팁 · 튜토리얼 · 일수
    { "SmokeHeroEquip", function(c, log) mod("SmokeHeroEquip").run(log, c.shots, c.missing_assets) end, core = true },
    { "SmokePortalCombat", function(c, log) mod("SmokePortalCombat").run(log, c.shots, c.missing_assets) end, core = true },
    { "SmokePortalClimax", function(c, log) mod("SmokePortalClimax").run(log, c.shots, c.missing_assets) end },
    { "SmokeEndless", function(c, log) mod("SmokeEndless").run(log, c.shots) end },
    { "SmokeSteam", function(c, log) mod("SmokeSteam").run(log, c.shots) end },
    { "SmokeBuild", function(c, log) mod("SmokeBuild").run(log, c.shots, c.missing_assets) end },
    { "SmokeLocaleAudit", function(c, log) mod("SmokeLocaleAudit").run(log, c.shots) end, core = true },
    { "SmokePolishTools", function(c, log) mod("SmokePolishTools").run(log, c.shots, c.missing_assets) end },
    { "SmokeVfx", function(c, log) mod("SmokeVfx").run(log, c.shots, c.missing_assets) end },
    { "SmokeUiArt", function(c, log) mod("SmokeUiArt").run(log, c.shots, c.missing_assets) end },
    { "SmokePolishPanel", function(c, log) mod("SmokePolishPanel").run(log, c.shots) end },
    { "SmokePostFx", function(c, log) mod("SmokePostFx").run(log, c.shots) end },
    { "SmokePatchD", function(c, log) mod("SmokePatchD").run(log, c.shots) end },
    { "SmokeBattleAnim", function(c, log) mod("SmokeBattleAnim").run(log, c.shots, c.missing_assets) end },
    { "SmokeHeroFrames", function(c, log) mod("SmokeHeroFrames").run(log, c.shots, c.missing_assets) end },
    { "SmokeIdleAnim", function(c, log) mod("SmokeIdleAnim").run(log, c.shots, c.missing_assets) end },      -- 대기 시트 · 부분 흔들림 · 깜빡임
    { "SmokeDemo", function(c, log) mod("SmokeDemo").run(log, c.shots) end },
    { "SmokeNightFeedback", function(c, log) mod("SmokeNightFeedback").run(log, c.shots) end },
    { "SmokeSfxDrafts", function(c, log) mod("SmokeSfxDrafts").run(log, c.shots, c.missing_assets) end },
    { "SmokeAudioD1", function(c, log) mod("SmokeAudioD1").run(log, c.shots, c.missing_assets) end },
    { "SmokeCapture", function(_, log) mod("SmokeCapture").run(log) end },
    { "SmokeTransitions", function(_, log) mod("SmokeTransitions").run(log) end },
    { "SmokeAnimation", function(c, log) mod("SmokeAnimation").run(log, c.shots) end },
    { "SmokeCursor", function(c, log) mod("SmokeCursor").run(log, c.shots) end },
    { "SmokeCursorHammer", function(c, log) mod("SmokeCursorHammer").run(log, c.shots) end },
    { "SmokeCombatFeel", function(_, log) mod("SmokeCombatFeel").run(log) end },
    { "SmokeNightClock", function(c, log) mod("SmokeNightClock").run(log, c.shots) end },
    { "SmokeTitleFx", function(c, log) mod("SmokeTitleFx").run(log, c.shots, c.missing_assets) end },
}

-- ctx.full 이면 전부, 아니면 핵심만. 돌린 모듈 수를 돌려준다
function SmokeSuite.run(ctx, log)
    local count = 0
    for _, entry in ipairs(SUITE) do
        if ctx.full or entry.core then
            entry[2](ctx, log)
            count = count + 1
        end
    end
    mod("SmokeTutorialScenario").check_skip_saves(log)     -- 끝나면 진행도를 처음 플레이 상태로 되돌린다 (시나리오 A 의 전제)
    log("%s suite: %d / %d modules", ctx.full and "full" or "core", count, #SUITE)
    return count
end

return SmokeSuite
