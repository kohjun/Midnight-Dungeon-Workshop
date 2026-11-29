-- ui/QuestText.lua
-- 길드 창 [길드 의뢰] 탭(ui/GuildQuestTab)·토스트(ui/FeedbackEconomy)에 보일 의뢰 문구를 만든다 (현재 언어로, 그릴 때마다). 규칙 계산 없음.
--   QuestText.describe(workshop, entry) → { name, source, story, goal, reward, penalty, deadline?, risk, risk_level, progress? }
--   QuestText.name(quest) · QuestText.payout_text(payload) (의뢰 달성 토스트의 실제 보상)
-- 문구 키: 길드 의뢰 quests.<id>.{name, story, goal} · quest_ui.* · risk.<level> (data/locales/<언어>/guild.lua)

local I18n = require("systems.I18n")
local QuestRules = require("systems.QuestRules")
local WaveSpawner = require("systems.WaveSpawner")
local CalendarText = require("ui.CalendarText")
local QUESTS = require("data.quests")

local QuestText = {}

-- 이름·조건 문구 변수 (속성 이름 · 보스 시기 · 보스 이름 · 등급 …)
local function vars(quest)
    local v = { target = quest.target, level = quest.level }
    if quest.element ~= nil then
        v.element = I18n.t("quest_ui.element." .. quest.element)
    end
    if quest.grade ~= nil then
        v.grade = I18n.grade(quest.grade)
    end
    if quest.kind == "boss" then
        local boss, kind = quest.boss, quest.boss_kind              -- 게시 때 정한 보스 (옛 저장이면 일정으로 다시 계산)
        if boss == nil then
            boss, kind = WaveSpawner.headliner(quest.deadline)
        end
        v.boss_time = I18n.t(kind == "midboss" and "quests.boss_time.mid" or "quests.boss_time.month_end")
        v.boss = I18n.t("monsters." .. boss)
        v.date = CalendarText.date(quest.deadline)
    end
    return v
end

function QuestText.name(quest)
    return I18n.t("quests." .. quest.id .. ".name", vars(quest))
end

-- 달성 조건 한 줄 (의뢰 카드)
function QuestText.goal(quest)
    return I18n.t("quests." .. quest.id .. ".goal", vars(quest))
end

-- 카드 · 게시판의 보상은 한 줄에 하나씩 (quest_ui.reward_join = 줄바꿈), 한 줄짜리 토스트는 세로 구분선 " | "
local function join(parts, inline)
    return table.concat(parts, inline and " | " or I18n.t("quest_ui.reward_join"))
end

function QuestText.reward_text(reward)
    local parts = {}
    if (reward.gold or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_gold", { gold = reward.gold })
    end
    if (reward.stones or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_stones", { stones = reward.stones })
    end
    if (reward.discount or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_discount", { percent = math.floor(reward.discount * 100 + 0.5) })
    end
    if (reward.repair or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_repair", { amount = reward.repair })
    end
    return join(parts)
end

-- quest:completed 페이로드의 실제 지급분 (할인액 G · 실제 수리량)
function QuestText.payout_text(p)
    local parts = {}
    if (p.gold or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_gold", { gold = p.gold })
    end
    if (p.stones or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.reward_stones", { stones = p.stones })
    end
    if (p.discount or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.payout_discount", { amount = p.discount })
    end
    if (p.repair or 0) > 0 then
        parts[#parts + 1] = I18n.t("quest_ui.payout_repair", { amount = p.repair })
    end
    return join(parts, true)
end

-- 카드 한 줄 기한: "기한 27일 밤까지 (D-2)" — 아직 수락하지 않은 후보(보스 토벌 제외)는 "기한: 수락한 날부터 3일"
function QuestText.deadline_short(workshop, quest)
    if (quest.state == "offer" or quest.state == "closed") and quest.kind ~= "boss" then
        return I18n.t("quest_ui.card_window", { days = quest.days or 1 })
    end
    local days = quest.deadline - workshop.day
    if days <= 0 then
        return I18n.t("quest_ui.card_deadline_today")
    end
    return I18n.t("quest_ui.card_deadline", { date = CalendarText.date(quest.deadline), days = days })
end

local function guild_progress(workshop, quest)
    if quest.state == "done" then
        return I18n.t("quest_ui.progress_done"), "good"
    elseif quest.state == "failed" then
        return I18n.t("quest_ui.progress_failed"), "bad"
    elseif quest.state ~= "accepted" then
        return nil
    elseif quest.kind == "overclock" then
        local now = workshop.phase == "night" and math.floor(workshop.combat.overclock_time or 0) or quest.progress
        return I18n.t("quest_ui.progress_overclock", { now = now, target = quest.target }), "info"
    elseif QuestRules.is_delivery(quest) then
        local ready = QuestRules.candidate(workshop, quest) ~= nil
        return I18n.t(ready and "quest_ui.progress_deliver_ready" or "quest_ui.progress_deliver_wait"), ready and "good" or "info"
    end
    return I18n.t("quest_ui.progress_count", { now = quest.progress, target = quest.target }), "info"
end

local function describe_guild(workshop, entry)
    local quest, prefix = entry.quest, "quests." .. entry.id
    local days = quest.deadline - workshop.day + 1
    local deadline = days <= 1 and I18n.t("quest_ui.deadline_today")
        or I18n.t("quest_ui.deadline", { date = CalendarText.date(quest.deadline), days = days })
    if quest.state ~= "accepted" and quest.state ~= "done" and quest.kind ~= "boss" then
        deadline = QuestText.deadline_short(workshop, quest)
    end
    local progress, tone = guild_progress(workshop, quest)
    return {
        name = QuestText.name(quest),
        source = I18n.t("quest_ui.source_guild", { category = I18n.t("quest_ui.category." .. quest.category) }),
        story = workshop:personalize(I18n.t(prefix .. ".story", vars(quest))),
        goal = I18n.t(prefix .. ".goal", vars(quest)) .. "\n" .. deadline,
        reward = QuestText.reward_text(quest.reward),
        penalty = (quest.state == "offer" or quest.state == "accepted") and I18n.t("quest_ui.penalty_line",       -- 보유 골드의 몫 (지금 골드로 낸 값)
            { percent = math.floor(QUESTS.penalty_share * 100 + 0.5), reward_pct = math.floor(QUESTS.penalty_reward_share * 100 + 0.5),
              fine = QuestRules.penalty_for(workshop, quest) }) or nil,
        card_line = (quest.state == "offer" or quest.state == "accepted") and QuestText.deadline_short(workshop, quest) or nil,
        risk_level = quest.risk, progress = progress, tone = tone, category = quest.category,
    }
end

function QuestText.describe(workshop, entry)
    local text = describe_guild(workshop, entry)
    text.risk = I18n.t("risk." .. (text.risk_level or "none"))
    return text
end

-- 위험도 → 0~1 (막대·색)
function QuestText.risk_ratio(level)
    for i, id in ipairs(QUESTS.risk_order) do
        if id == level then
            return (i - 1) / (#QUESTS.risk_order - 1)
        end
    end
    return 0
end

return QuestText
