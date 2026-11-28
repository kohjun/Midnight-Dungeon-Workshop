-- data/locales/en/endless.lua
-- Endless Abyss mode (endless.*) and the achievements screen / Steam link (steam.*). Same key layout as ko/endless.lua. No logic.

return {
    endless = {
        button = "Continue into the Endless Abyss",
        hud_day = "Day {day} (Endless)",
        badge_line = "Endless Abyss — since day {start}, endless day {days}. Monsters grow sharply stronger every night.",
        started = "Endless Abyss — day {day}. The contract is over, but the portal stays open",
        elite_offer = "Elite portal duel day — click the violet band at the top to take it on",
        elite_on = "Tonight you enter the elite portal duel",
        elite_off = "Elite duel skipped — tonight you defend the workshop",
        best_line = "Endless Abyss best: day {day} ({contract})",
        best_none = "No Endless Abyss record yet — win a contract, then continue from the result screen",
        portal = {
            title = "Elite Portal Duel",
            band_offer = "Elite duel #{index} (empowered {boss}) — click to accept",
            band_on = "Tonight: elite duel #{index} ({boss}) — click again to cancel",
            scale = "Elite duel #{index}\nBoss HP x{hp}\nBoss damage x{damage}",
            reward = "Victory: {stones} tempering stones\n{gold} G (style rank bonus)",
            toggle_on = "Click the band to fight tonight (default: defend the workshop)",
            toggle_off = "Accepted — click the band again to cancel",
            defeat = "Losing ends the Endless Abyss (final tally)",
        },
        result = {
            headline = "Endless Abyss Tally",
            reason = {
                defeat = "The ward wall fell",
                bankrupt = "Evicted — the ward upkeep went unpaid",
                portal = "Fell in an elite portal duel",
                abandoned = "You closed the workshop",
                victory = "Reached the safety day cap",
            },
            reached = "Reached day {day}",
            record_badge = "NEW",
            record_new = "New best! (previous: day {previous})",
            record_keep = "Best: day {best}",
            days = "Survived {days} days since day {start}",
            kills = "Kills {kills}  |  Elite duels won {elites}",
            gold = "Endless earnings {earned} G  |  Upkeep paid {tributes}x",
            best = "Best gear: +{level} {name}",
            awakened = "  |  {count} awakenings",
            best_none = "No forged gear",
        },
    },

    steam = {
        tab_relics = "Relics",
        tab_achievements = "Achievements",
        progress = "{done} / {total} unlocked",
        unlocked = "Unlocked",
        locked = "Locked",
        unlocked_line = "Achievement unlocked: {names}",
        relic_reward = "Reward: special relic '{relic}'",
        connected = "Linked to Steam achievements",
        offline = "Local record — the Steam version also unlocks them on Steam",
    },
}
