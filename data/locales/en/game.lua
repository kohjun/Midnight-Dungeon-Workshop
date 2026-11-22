-- data/locales/en/game.lua
-- Difficulty, contract, tutorial, workshop upgrade, guild shop, black market and permanent stat text (English). No logic.
-- Keys match the ids in data/difficulties, tutorial, upgrades, shop, events and meta.

return {
    difficulty = {
        apprentice = {
            name = "Apprentice Appraiser", tier = "Easy", playtime = "about 1 hour",
            summary = { "30 days · Start 200 G", "Upkeep x0.9 · due every 10 days", "Forge +10%p · Overclock x1.4 · No extra wear" },
            briefing = "The guild's shortest contract: thirty days. Learn appraisal and night defense free of overclock wear while you save for the move.",
        },
        broker = {
            name = "Midnight Broker", tier = "Normal", playtime = "about 2 hours",
            summary = { "60 days · Start 180 G", "Upkeep x1.4 · More grade fakers", "Overclock wear x1.8" },
            briefing = "For sixty days the guild collector comes every tenth day. Spot the liars and ration your overclock.",
        },
        veteran = {
            name = "Veteran of Graven", tier = "Hard", playtime = "about 4 hours",
            summary = { "120 days · Seasons every 30 days", "Overclock wear x2.3 · Hot summer · Sly autumn", "Winter: tough foes · Upkeep +15%" },
            briefing = "A 120-day contract. Every 30 days a new season rewrites the rules of running the shop. Only appraisers who read the seasons survive.",
        },
        abyss = {
            name = "Fence of the Abyss", tier = "Nightmare", playtime = "about 5 hours",
            summary = { "120 days · Extreme seasons (x1.35)", "Overclock wear x3.0 · Many curses", "Strong bosses · Legendary x2.5" },
            briefing = "The abyss beyond the portal is boiling. To last 120 days you must brave extreme seasons and wield even cursed relics.",
        },
        master_trace = {
            name = "The Master's Trace", tier = "True End", playtime = "about 2 hours",
            summary = { "60-day true-ending campaign · Rift", "UV silver seals → 6 master's journals", "Light 4 seal sockets · Final boss" },
            briefing = "A contract open only to appraisers who outlasted the Nightmare. Customers' relics arrive stamped with your "
                .. "master's silver seal. Gather the journals, light the seal array, and close the rift on the last night.",
            veiled = {      -- before a Nightmare clear: the burnt-parchment "???" seal card
                name = "???", tier = "Sealed", playtime = "???",
                summary = { "Blotted out in black ink", "Clauses the Guild won't speak of", "Unseal: complete Nightmare" },
            },
        },
    },

    story = {
        signature_label = "Sign:",
        signature_role = "(Owner of the Graven outskirts workshop)",
        name_placeholder = "Write your name",
        empty_name = "You must write a name on the signature line to sign.",
        default_name = "Nameless",
        address = "Boss {name}",
    },

    tutorial = {
        label = "Tutorial",
        skip = "Skip",
        next = "Next",
        steps = {
            hud_status = "Top-left status cards.\nThe ^day^ (today / contract length) · day/night badge · ^wall^ durability — 0 means defeat\nYour ^gold^ and ^tempering stones^ (fuel for +2 and higher) live here too.",
            hud_tribute = "^Ward upkeep^ is collected at dawn every 10 days (days 10, 20, 30…).\n`Have the gold ready by then` — fall short and you are evicted on the spot!\nA red pulsing card is your warning.",
            menu_bar = "Top menu: ^[Guild]^ upkeep & supplies · ^[Quests]^ bonus jobs · ^[Codex]^ relics & monsters\n^[Upgrades]^ permanent upgrades · ^[Menu]^ volume & language\nOpening the menu during a night battle pauses it.",
            areas = "The workshop has three areas.\nLeft: the ^bench^ — guests, appraisal, cleaning, forging\nTop-right: the ^hero gear^ + spare rack · Bottom-right: the ^5x5 resonance showcase^ (your night defense)",
            scan = "Your first guest, {address}!\nTurn on the ^[UV Scanner] (1)^ and `sweep while holding the button`.\nGenuine, high grades are good finds — exposing forged seals, hidden curses or cracks cuts the price.",
            buy = "Crack exposed! The tag shows the flaw and the asking price dropped.\n`Buy it cheap` with ^[Buy] (3)^.",
            clean = "Turn on the ^[Scrub Brush] (2)^ and `scrub it to 0% grime` — sale price and attack x1.5\nUV battery and purifying water run down as you use them and refill only a little each morning.",
            forge_info = "^Alchemy Forge (4)^: +1 to +10 — +1 costs gold only; +2 and up also take stones.\nHigher levels hit harder (+10 = x4.8) but risk more: -1 level from +4, may shatter from +6\nSuccess restores 100% durability · +10 is the immortal seal (no more wear).\n`Press ^[Next]^ to continue`.",
            stash = "Send the cleaned relic off with ^[Auto-place]^.\nWeapons & relics → first free cell of the 5x5 showcase · Armor → equipped on the hero's empty slot\nNo room? It goes to the spare rack — normal purchases are auto-placed the same way.",
            place = "Items come in three kinds — ^weapons^ (showcase + hero) · ^armor^ (hero only) · ^relics^ (showcase only)\nShowcase cells are wired by mana conduits; the center is the resonance circuit core.\n`Drag to move` or ^right-click^ to swap — the weapon you equip, {address}, is the one you swing at night.",
            night = "All set!\nPress ^[Close Shop] (Space)^ to drop the shutter and `start your first defense`.",
            night_grid = "Night has fallen (the battle waits while you read).\nRelics amplify their neighbors along the conduits, and the power gathers on you at the door.\nPhysical knockback · fire splash · lightning shock & stagger · curses\n^Amplifiers^ boost adjacent weapons — `keep them next to your weapons`.",
            night_lever = "^Overclock lever (Space)^: forces the circuit's output up — fire rate x{rate} · kill gold x{gold}!\nRelics wear faster from metal fatigue meanwhile (gauge under each cell · no extra wear for Apprentice).\nAt 0% a relic stops working — `forge it by day to restore 100%`.",
            night_speed = "Top-right ^[x1 x2 x3] (Tab)^ sets the battle speed.\nHover a monster to see its HP and resistances; in a pinch ^[Menu] (Esc)^ pauses.\n`Press ^[Next]^ to start the battle!`",
            defend = "Monsters pour from the portal!\n`Clear the whole wave` and morning comes after the dawn tally — survive your first night.",
        },
        exploded = "The relic exploded! Take a new customer and try again.",
        completed = "Tutorial complete! This workshop is yours now, {address}.",
    },

    upgrades = {
        grid = {
            name = "Showcase Expansion", description = "Unseals more grid cells.",
            levels = { "3x3 → 3x4", "3x4 → 4x4", "4x4 → 4x5", "4x5 → 5x5" },
        },
        lens = {
            name = "UV Lens Upgrade", description = "Wider lens · lower battery drain.",
            levels = { "Radius +12 · Drain -20%", "Radius +24 · Drain -40%", "Drain -50% · Auto-detects 1 flaw on customer relics" },
        },
        brush = {
            name = "High-Pressure Brush", description = "Less water used · higher full-clean bonus.",
            levels = { "Water use -25%", "Water use -40% · Full clean x1.75" },
        },
        furnace = {
            name = "Furnace Stabilizer", description = "Higher forge success · more scrap on failure.",
            levels = { "Success +5%p", "Success +10%p · Scrap x2", "Success +15%p · Scrap x3" },
        },
        wall = {
            name = "Wall Reinforcement", description = "Raises max wall HP (healed by the amount gained).",
            levels = { "Max HP +20", "Max HP +45", "Max HP +75" },
        },
    },

    shop = {
        uv_pack = { name = "Concentrated UV Battery Pack", text = "UV battery +60%" },
        water_barrel = { name = "Blessed Water Barrel", text = "Purified water +60%" },
        repair_kit = { name = "Wall Repair Kit", text = "Wall HP +30" },
        tempering_stone = { name = "Tempering Stone", text = "Fuel for +2 and higher forging (1 per day)" },
        appraisal_scroll = { name = "Instant Appraisal Scroll", text = "Fully appraises the bench relic once (no battery)" },
        rare_relic = { name = "Guild-Certified Rare Relic", text = "A cleaned, appraised rare relic or armor piece (auto-placed)" },
    },

    events = {
        mystery_boxes = {
            name = "Mystery Sealed Boxes",
            banner = "A black market dealer brought 3 sealed boxes that cannot be appraised.",
            boxes = { "Rusty Sealed Box", "Silver Sealed Box", "Obsidian Sealed Box" },
        },
        fence_request = {
            name = "Fence's Urgent Request",
            banner = "Fence: \"I'll buy flawed goods as-is for 2.5x. Only until sundown.\"",
        },
        blood_moon = {
            name = "Blood Moon",
            banner = "A blood moon rises. Monsters grow stronger tonight, but survive and the guild cuts your ward upkeep.",
        },
    },

    meta = {
        start_capital = { name = "Starting Capital", text = "Starting gold +40 G / Lv" },
        trade = { name = "Trade Savvy", text = "Sale prices +6% / Lv" },
        appraisal_eye = { name = "Appraiser's Eye", text = "UV battery drain -10% / Lv" },
        alchemy = { name = "Alchemy Mastery", text = "Forge success +3%p / Lv" },
        workshop_design = { name = "Workshop Blueprint", text = "Wall HP +10 / Lv · Lv.3: start with a 3x4 grid" },
        black_market = { name = "Black Market Ties", text = "Black market chance +8%p · Summon cost -4 G / Lv" },
    },
}
