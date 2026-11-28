-- data/locales/en/market.lua
-- Patch A text: guest ledger (history) · weapon absorb evolution (evolution) · guild auction (auction). Numbers and short words only.

return {
    history = {
        title = "{name}'s Ledger",
        priors = "Priors {count} / {size}",
        odds = "Defect odds {pct}%",
        discount = "UV discount {min}~{max}%",
        day = "Day {day}",
        before = "Earlier",
        verdicts = {
            clean = "Clean", crack = "Crack", curse = "Curse", forged = "Forged", declared = "Curse (declared)", unknown = "Unchecked",
        },
    },

    evolution = {
        star = "{star}-Star",
        gauge = "Gauge {gauge} / {need}",
        max = "Ultimate",
        locked = "Traits locked\n2-Star",
        offer_pending = "3-Star branch pending",
        no_absorb = "No absorb",
        crack_rule = "Neighbor wear x{mult}\nAbsorb {pct}%",
        neighbor_wear = "Cracked neighbor wear x{mult}",
        skill_line = "{name}\n{cooldown}s | x{power}",
        kinds = { focus = "Focus", spread = "Spread" },
        branch_title = "3-Star Evolution: {name}",
        branch_sub = "Pick one",
        branch_hint = "1, 2 or click",
        skills = { meteor = "Meteor", storm = "Thunderstorm", reap = "Reap", midas = "Midas Burst" },
        catalysts = { mid = "Catalyst +300", high = "Greater Catalyst +900" },
        branches = {
            fire = {
                focus = { name = "Inferno Focus", desc = "Burning targets +{pct}% damage" },
                spread = { name = "Wildfire", desc = "Burn spreads {radius}px\n{dps}/s" },
            },
            lightning = {
                focus = { name = "Overcurrent", desc = "Shocked targets +{pct}% damage" },
                spread = { name = "Chain Storm", desc = "{chance}%\nchain {count}\n{pct}% damage" },
            },
            curse = {
                focus = { name = "Execution Brand", desc = "Direct hits +{pct}% damage" },
                spread = { name = "Hex Wave", desc = "{radius}px around\n{pct}% damage" },
            },
            gold = {
                focus = { name = "Golden Strike", desc = "Direct hits +{pct}%\nKill gold x{mult}" },
                spread = { name = "Coin Storm", desc = "{radius}px around\n{pct}% damage\nKnockback" },
            },
        },
    },

    auction = {
        start = "Open auction",
        running = "Auction running",
        used = "Done today",
        reset = "Resets at dawn",
        title = "Guild Auction",
        left = "Left today {left} / {max}",
        lots_title = "Lots on offer",
        lot_star = "{min}~{max}-Star rare weapons",
        lot_forge = "+{min}~+{max} high-forged goods",
        lot_buy = "Buys at {min}~{max}% of value",
        lot_catalyst = "Evolution catalysts",
        limit = "Time limit {seconds}s",
        today = "Today {count} / {max}",
        gold = "Gold {gold} G",
        time = "{seconds}s left",
        kind_sell = "Selling",
        kind_buy = "Buying",
        buy = "Buy {price} G",
        sell = "Sell {price} G",
        price = "{price} G",
        offer = "Offer {price} G",
        offer_none = "No match",
        ratio = "Market x{ratio}",
        item_name = "+{level} {name} | {star}",
        item_name_plain = "{name} | {star}",
        want = "{name} | {star}-Star+",
        waiting = "Waiting for lots",
        no_match = "No matching item",
    },
}
