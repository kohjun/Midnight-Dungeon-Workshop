-- data/locales/en/trace.lua
-- Tier 5 true-ending campaign "The Master's Trace" strings (English): rift interference levels, the master's silver seal,
-- the six journals, seal sockets and the final boss. Journal ids and order follow data/master_trace.lua. No logic.

return {
    trace = {
        button = "Journals {journals}/{total} | Seals {lit}/{slots}",
        interference = {
            name = "Rift interference",
            badge = "Rift {level}",
            level = "Rift interference Lv.{level}",
            rose = "Rift interference rises to Lv.{level} — tougher monsters, faster overclock wear, more forgers",
            hover_body = "Rises one level every 10 days (max {max}).\nNow: monster HP +{hp}%\nDamage taken -{def}%\n"
                .. "Overclock heat risk +{heat}%p\nHonest customers -{honest}%",
        },
        seal = {
            name = "Master's silver seal",
            found = "Silver seal found! Buy this relic to unlock one of the master's journals",
            tag = "Silver seal",
            tag_value = "Master's trace — buy for a journal",
            claimed = "Journal taken",
            hint = "This relic bears a silver seal — [Buy] it to obtain the master's journal",
        },
        journal = {
            title = "The Master's Journals",
            subtitle = "Find a silver seal on a customer's relic with UV and buy it to open the next part ({count}/{total})",
            entry = "Part {index}: {title}",
            locked = "Sealed journal",
            locked_hint = "Not found yet — look for a silver seal on customers' relics",
            unlocked = "Master's journal {index}: \"{title}\" — read it in [Journals]",
            close = "Close",
            signature = "— Orwen",
            new = "New",
            array = "Seal array {lit}/{slots}",
            array_complete = "All four sockets burn",
            opens_hint = "This part's silver seal starts turning up on customers' relics on {date}.",
            seeking_hint = "Its silver seal can turn up on customers' relics from now on. Sweep them carefully with UV.",
            order_hint = "The journals open in order. Find the earlier parts first.",
            entries = {
                omen = {
                    title = "The Rift's Pulse",
                    lines = {
                        "You found it. All that nagging about fingerprints on the lens paid off.",
                        "Three months before the first storm, the relics began to tremble in unison each night. They all tipped a little toward the cliff.",
                        "Under UV, a silver-blue vein pulsed in the rock. A little faster every day.",
                        "The Guild said I was seeing things. That same night they sent surveyors. Without a single torch, mind you.",
                        "I put what I saw in these silver seals. Try laying one over the four marks on the showcase. It should fit each one.",
                    },
                },
                ledger = {
                    title = "The Guild's Ledger",
                    lines = {
                        "I bought the Guild treasurer a drink. Halfway through his second, he opened the ledger for me.",
                        "The survey listed the date of the first storm in advance. Beside it was the price of a dungeon pass.",
                        "The ward fees paid the surveyors and the printers. Not a penny went to the ward.",
                        "That flimsy ward lasted because our showcase held the monsters off night after night.",
                        "I lost my nerve about taking the ledger. I copied the account number onto my cuff.",
                    },
                },
                sockets = {
                    title = "Four Sockets in the Showcase",
                    lines = {
                        "I built a seal array when I was young. We ran out of shelf space, so I put a showcase over it.",
                        "Look at the corners of the central nine cells. In rows two and four, count across to the second and fourth cells.",
                        "Each has a seal socket. Flame, lightning, curse and gold each have a place of their own.",
                        "A relic in a socket still draws power from an amplifier beside it. You'll need that to get through the night.",
                        "I've marked what goes where on the next page. I hope you can still read my scrawl.",
                    },
                },
                resonance = {
                    title = "Five Temperings",
                    lines = {
                        "Four times I tempered it. Nothing. On the fifth the socket lit up. You’ll need at least +5 in all four.",
                        "Flame goes at the top left, lightning at the top right. Curse below flame, gold below lightning.",
                        "Relics in sockets wear 1.5 times as fast at night. When one wears out, its light goes out. A +10 Immortal relic never wears out.",
                        "A successful forging restores durability. On the last day, check all four before you step through.",
                        "See the silver-blue lines meeting in the middle of the case? Count all four before you come.",
                    },
                },
                confession = {
                    title = "From Inside the Gate",
                    lines = {
                        "The showcase held for years after the first storm. On the night of the second, the gate split wider.",
                        "I took my hammer and went in. I've got my shoulder against the gate now.",
                        "I stamp my seal on relics here, hoping an adventurer will pick one up and lay it on your bench.",
                        "My left hand hardly obeys me now. Last night my feet started walking toward the shop on their own.",
                        "I wanted you to open a shop inside the walls. Yet every time I hear footsteps, I hope it's you coming to take me home.",
                    },
                },
                last_will = {
                    title = "To My Last Apprentice",
                    lines = {
                        "On the sixtieth night, the rift will greet you with my face. It may even tap twice first. Don't let that fool you.",
                        "Light all four seals before you enter the portal, then defeat the Rift Shade. Leave one dark and you'll take my place at the gate.",
                        "I’ve scraped that request off the page so many times I’ve worn a hole in it.",
                        "If you're reading this, you must still be at the workshop.",
                        "My first thought was what a relief that was. That's what I'm sorriest for.",
                    },
                },
            },
        },
        resonance = {
            name = "Seal socket",
            slot = "{archetype} seal socket",
            slot_state = "{slot} | {state}",
            tip = "{archetype} relic +{level} or higher lights the seal\nWear x{mult}",
            immortal = "A +10 Immortal relic ignores resonance wear",
            lit_state = "Lit",
            dark_state = "Dark",
            lit = "{archetype} seal lit! (array {lit}/{slots})",
            dimmed = "The {archetype} seal went dark (array {lit}/{slots})",
            complete = "Seal array 4/4 — silver-blue resonance gathers at the heart of the showcase",
            archetypes = { fire = "Flame", lightning = "Lightning", curse = "Curse", gold = "Gold" },
        },
        hover = {
            journal_title = "Master's journals and seal array",
            journal_body = "Reread the journals you found. Enter the Day 60 portal with all four seals lit and defeat the Rift Shade for the true ending.",
        },
    },
}
