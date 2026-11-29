-- data/locales/en/tooltips.lua
-- Hover tooltips for the top HUD and workshop tools (English, ui/HoverTooltip). No logic.

return {
    hover = {
        badge = {
            title = "Day {day} / {max}",
            day = "Day — call guests, appraise and buy their relics, then clean, forge and arrange the showcase. [Close Shop] starts the night.",
            night = "Night — monsters pour out of the portal. Clear the whole wave and dawn comes.",
            contract = "Survive to day {max} to win\nWard upkeep: days 10, 20, 30…\nMid-bosses: days 5, 15, 25…\nGreat bosses: days 10, 20, 30…",
        },
        ward = {
            title = "Wall {hp} / {max}",
            body = "Drops when monsters reach the workshop or cursed relics gnaw at it. At 0 you lose. Reinforce it in [Upgrades].",
        },
        tribute = {
            title = "Ward upkeep",
            none = "No more ward upkeep is due in this contract.",
            due = "{amount} G is due on {date} (D-{days}). You hold {gold} G.",
            short = "{shortfall} G short — miss it and the ward falls: instant eviction (bankrupt)!",
            ready = "Ready — [Pay Upkeep] or paid at [Close Shop].",
        },
        gold = {
            title = "Gold {gold} G",
            body = "Spent on buying, summoning guests, +1 refining, guild supplies and ward upkeep. Showcase income arrives every morning.",
        },
        stones = {
            title = "Tempering stones: {count}",
            body = "Fuel for forging +2 and higher.",
            costs = { "+2~3: 1", "+4~5: 2", "+6~7: 3", "+8~10: 4~6" },
            sources_title = "Where to get them",
            sources = { "Night kills (at most 1 a night)", "Mid-bosses and great bosses (always)", "[Guild] shop (1 a day)", "Guild request rewards" },
        },
        guild = { title = "Guild",
            lines = { "Clerk Elina's guild window (day only)", "[Guild Requests] three new requests every 3 days from day 2\nOn refresh mornings you must pick one", "[Guild Shop] UV battery, water, wall repair, stones" },
            hint = "The game pauses while it is open." },
        quests = { title = "Quest Board",
            lines = { "A pin board of the requests you accepted", "Progress, time left, reward\n[Collect] and [Deliver]", "Badge = rewards to collect + requests to pick" },
            hint = "The game pauses while it is open." },
        compendium = { title = "Codex",
            lines = { "All 32 relics — stats, synergies, unlocks", "Ending collection and true-ending medal" },
            hint = "The game pauses while it is open." },
        upgrades = { title = "Upgrades",
            lines = { "The workshop blueprint (branching tree)", "Appraisal and trade\nShowcase and circuit\nWall, forging, owner drills", "Finish a node to reveal the next" },
            hint = "Upgrades can be bought by day only." },
        supply_shop = "Refill: [Guild] shop {price} G → +{amount}%",
        supply_upgrades = "Workshop supply upgrades\n+{morning}% each morning\n{chance}% of kills +{drop}%\nBosses +{boss}%",
        supply_locked = "Morning refills and kill drops open with the Supply Cache and Salvage upgrades",
        summon = {
            title = "Call Guest {cost} G",
            body = "{cap} guests a day\n{free} free each morning",
            rule = "Paid {base} G → +{step} G each",
            today = "Today {count} / {cap}\nResets at dawn",
        },
        settings = {
            title = "Menu (Esc)",
            body = "System menu: resume, settings, restart, return to title.",
            pause = "Opening the menu during a night battle pauses the battle.",
        },
        uv = {
            title = "UV Scanner (1)",
            body = "Turn it on, then hold the left button and sweep over the bench relic. Exposing the true grade, forgeries, curse marks or cracks lowers the price.",
            cost = "Drains {rate}% UV battery per second while the lens is lit\nNow {value}% (warns below {low}%)",
        },
        brush = {
            title = "Scrub Brush (2)",
            body = "Scrub your relic to remove grime. Fully clean (0%) means sale price and attack x1.5.",
            cost = "Uses {cost}% purified water per 10% grime\n{full}% for a full clean\nNow {value}% (warns below {low}%)",
        },
        furnace = {
            title = "Alchemy Furnace (4)",
            body = "Forge +1 to +10 — gold, plus stones from +2.",
            odds = "+2 odds {c2}%\n+5 odds {c5}%\n+8 odds {c8}%\n+10 odds {c10}%",
            power = "Power and synergy multiplier: x4.8 at +10",
            risk = "Failure: +2~3 keep\n+4~5 -1\n+6 and up drop or break",
            durability = "Success = 100% durability\n+10 = immortal (no wear)",
        },
        storage = { title = "Spare Rack", body = "Three slots for swapping armor, queuing forges, or overflow when the showcase is full. Drag items out, or right-click to equip, display, absorb or sell. Racked items do not fight at night." },
        grid = {
            title = "5x5 Resonance Showcase",
            body = "Twenty-five sockets wired side to side and top to bottom by mana conduits. Weapons set here fire through the circuit at night. Amplifiers boost the weapons wired next to them; sealed cells open via [Upgrades].",
            income = "Showcase income: the top {full} earners pay in full\nThe rest pay {tail}%",
            core = "Resonance circuit core (3,3): the heart of the circuit — the relic here tints the hero's aura at the door. The weapon the hero actually swings is equipped in the weapon slot of the gear panel.",
        },
    },
}
