-- data/locales/en/tooltips.lua
-- Hover tooltips for the top HUD and workshop tools (English, ui/HoverTooltip). No logic.

return {
    hover = {
        badge = {
            title = "Day {day} / {max}",
            day = "Day — call guests, appraise and buy their relics, then clean, forge and arrange the showcase. [Close Shop] starts the night.",
            night = "Night — monsters pour out of the portal. Clear the whole wave and dawn comes.",
            contract = "Survive to day {max} to win. Upkeep at dawn of days 10, 20, 30… · mid-bosses on days 5, 15, 25… · great bosses on days 10, 20, 30….",
        },
        ward = {
            title = "Wall {hp} / {max}",
            body = "Drops when monsters reach the workshop or cursed relics gnaw at it. At 0 you lose. Reinforce it in [Upgrades].",
        },
        tribute = {
            title = "Ward upkeep",
            none = "No more ward upkeep is due in this contract.",
            due = "{amount} G is collected at dawn of {date} (D-{days}). You hold {gold} G.",
            short = "{shortfall} G short — miss it and the ward falls: instant eviction (bankrupt)!",
            ready = "Ready — it is paid automatically at dawn.",
        },
        gold = {
            title = "Gold {gold} G",
            body = "Spent on buying, summoning guests, +1 refining, guild supplies and ward upkeep. Showcase income arrives every morning.",
        },
        stones = {
            title = "Tempering stones: {count}",
            body = "Fuel for forging +2 and higher.",
            costs = { "+2~3: 1  ·  +4~5: 2", "+6~7: 3  ·  +8~10: 4~6" },
            sources_title = "Where to get them",
            sources = { "Night kills (at most 1 a night)", "Mid-bosses · great bosses (always)", "[Guild] shop (1 a day)", "Guild request rewards" },
        },
        guild = { title = "Guild",
            lines = { "Clerk Elina's guild window (day only)", "[Guild Requests] three new requests every 3 days from day 2\nOn refresh mornings you must pick one", "[Guild Shop] UV battery · water · wall repair · stones" },
            hint = "The game pauses while it is open." },
        quests = { title = "Quest Board",
            lines = { "A pin board of the requests you accepted", "Progress · time left · reward\n[Collect] · [Deliver]", "Badge = rewards to collect + requests to pick" },
            hint = "The game pauses while it is open." },
        compendium = { title = "Codex",
            lines = { "All 32 relics — stats · synergies · unlocks", "Ending collection · true-ending medal" },
            hint = "The game pauses while it is open." },
        upgrades = { title = "Upgrades",
            lines = { "The workshop blueprint (branching tree)", "Appraisal · trade / showcase · circuit\nwall · forging / owner drills", "Finish a node to reveal the next" },
            hint = "Upgrades can be bought by day only." },
        supply_shop = "Refill: [Guild] shop {price} G → +{amount}%",
        supply_upgrades = "Workshop supply upgrades: +{morning}% each morning · {chance}% of kills +{drop}% · bosses +{boss}%",
        supply_locked = "Morning refills and kill drops open with the Supply Cache · Salvage upgrades",
        summon = {
            title = "Call Guest {cost} G",
            body = "Calls an adventurer who sets a relic on your bench. There are no free guests — every call costs gold.",
            rule = "Each call today costs +{step} G more, capped at {max} G. Back to {base} G tomorrow morning.",
            today = "Calls today: {count}. The button dims when you cannot afford the next call.",
        },
        settings = {
            title = "Menu (Esc)",
            body = "System menu: resume · settings · restart · return to title.",
            pause = "Opening the menu during a night battle pauses the battle.",
        },
        uv = {
            title = "UV Scanner (1)",
            body = "Turn it on, then hold the left button and sweep over the bench relic. Exposing the true grade, forgeries, curse marks or cracks lowers the price.",
            cost = "Drains {rate}% UV battery per second while the lens is lit (now {value}% · warns below {low}%).",
        },
        brush = {
            title = "Scrub Brush (2)",
            body = "Scrub your relic to remove grime. Fully clean (0%) means sale price and attack x1.5.",
            cost = "Uses {cost}% purified water per 10% grime · {full}% for a full clean (now {value}% · warns below {low}%).",
        },
        furnace = {
            title = "Alchemy Furnace (4)",
            body = "Forge +1 to +10 — gold, plus stones from +2.",
            odds = "Odds  +2 {c2}% · +5 {c5}% · +8 {c8}% · +10 {c10}%",
            power = "Power · synergy multiplier: x4.8 at +10",
            risk = "Failure: +2~3 keep · +4~5 -1\n+6 and up drop or break",
            durability = "Success = 100% durability  ·  +10 = immortal (no wear)",
        },
        storage = { title = "Spare Rack", body = "Three slots for swapping armor, queuing forges, or overflow when the showcase is full. Drag items out, or right-click to equip or display them at once. Racked items do not fight at night." },
        grid = {
            title = "5x5 Resonance Showcase",
            body = "Twenty-five sockets wired side to side and top to bottom by mana conduits. Weapons set here fire through the circuit at night. Amplifiers boost the weapons wired next to them; sealed cells open via [Upgrades].",
            income = "Showcase income: the top {full} earners pay in full · the rest pay {tail}%",
            core = "Resonance circuit core (3,3): the heart of the circuit — the relic here tints the hero's aura at the door. The weapon the hero actually swings is equipped in the weapon slot of the gear panel.",
        },
    },
}
