-- data/locales/en/lore.lua
-- Compendium [Master's Records] — the archive of the master's disappearance (ids, order and unlocks in data/master_lore.lua).
-- Narrative archive, written in sentences (not functional UI). 3-5 lines per card. No logic.

return {
    lore = {
        tab = "Master's Records",
        count = "{count} / {total}",
        kinds = { clue = "Clue", record = "Record", core = "Core record" },
        requires = "Clear {name}",
        new = "New",
        result_line = "Master's Records +{count} — {names}",
        badge = "Master's Records +{count}",
        entries = {
            cold_tea = {
                title = "Evidence 1: The Cold Cup",
                lines = {
                    "The day I took over, an appraisal tag lay beside a cup of cold tea. The price was half written.",
                    "The door was barred from inside. The overclock lever was all the way down.",
                    "His coat and money were still there. The showcase held every last relic.",
                    "Only the hammer he wore on his belt when he went out on a job was missing.",
                },
            },
            torchless_survey = {
                title = "Evidence 2: A Survey Without Torches",
                lines = {
                    "I unfolded the Guild survey receipt Elina brought me. The cost of torches was still zero.",
                    "The site was the cliff beside the shop. The date was ninety days before the first storm.",
                    "They measured the width of the rift. Beside it, someone had written the price of a dungeon pass.",
                    "In the corner, in my master's hand, “They measured it without so much as a torch.”",
                },
            },
            warm_sockets = {
                title = "Evidence 3: Sockets That Never Cool",
                lines = {
                    "I lifted the floor of the showcase. Hammer marks scored the four corners of the central nine cells.",
                    "Four seasons went by. Those four sockets never once went cold.",
                    "A ring of silver marked each rim. I couldn't rub it off.",
                    "I took a rubbing of each one. When I laid the sheets together, even the finest lines matched.",
                },
            },
            witness = {
                title = "Record 4: The Shadow Tracker's Account",
                lines = {
                    "Kain saw a man walk into the rift on the night of the second storm.",
                    "“Hammer in his left hand. An iron plate against his chest, with a silver mark on it.”",
                    "Kain drew two lines on the floor to show the width of the gate. After the man went in, it narrowed by a handspan.",
                    "“I still wonder if I should've stopped him.”",
                },
            },
            fee_ledger = {
                title = "Record 5: Where the Ward Fee Went",
                lines = {
                    "I found the number from my receipt in a copy of the Guild's accounts.",
                    "My ward fees paid for printing dungeon passes and for the survey crew's wages.",
                    "All those nights, the relics in our showcase were what kept the monsters at bay.",
                    "Now I know why the Guild came the very morning he disappeared, with my name already on the contract.",
                },
            },
            beyond_gate = {
                title = "A Pulse Beyond the Gate",
                lines = {
                    "The day I valued a copper brooch at eight hundred gold, my master tapped the bench twice. Look again.",
                    "I crossed out two zeros and tapped back once.",
                    "Lately I've been the one tapping twice. A single tap comes from inside the showcase.",
                    "Today the reply took three beats longer than it did yesterday.",
                },
                legacy_lines = {
                    "Every piece of evidence points one way. The master did not vanish. He blocked the rift with his own body to buy time for the seal.",
                    "The silver seals under customers' relics are letters he sends out from inside the portal. While a seal is warm, he still holds.",
                    "But the rift eats into him, bit by bit. Sixty days from now, he will no longer be himself.",
                    "Time to sign the contract's last page, 'The Master's Trace'. Follow the silver seals into the portal and find him.",
                },
            },
        },
    },
}
