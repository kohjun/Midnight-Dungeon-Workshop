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
        result_line = "Master's Records +{count}: {names}",
        badge = "Master's Records +{count}",
        entries = {
            cold_tea = {
                title = "Evidence 1 · The Cold Cup",
                lines = {
                    "The day I took over the workshop, a cold cup of tea and a half-written appraisal tag still sat on the bench.",
                    "The door was barred from the inside. The master did not leave through it.",
                    "The overload lever was pulled all the way down, and not one relic was missing from the showcase.",
                    "Those who flee pack their things. The master took only his hammer.",
                },
            },
            torchless_survey = {
                title = "Evidence 2 · A Survey Without Torches",
                lines = {
                    "A guild receipt passed around among fences: survey crew dispatched, the cliff beside the workshop, ninety days before the storm.",
                    "Item measured: 'rift width'. In the margin: 'dungeon passes to be sold'.",
                    "One line in the master's hand at the corner — they measured without torches.",
                    "The guild was measuring where the door would open before it ever opened.",
                },
            },
            warm_sockets = {
                title = "Evidence 3 · Sockets That Never Cool",
                lines = {
                    "Under the showcase floorboard, beneath the four corner sockets, marks scratched with a hammer's tip.",
                    "A full turn of the seasons passed, and those four sockets never once went cold.",
                    "Around each socket, the print of a silver seal — the same sign I found under customers' relics.",
                    "Someone, very far away, is still holding this circuit together.",
                },
            },
            witness = {
                title = "Record 4 · The Shadow Tracker's Account",
                lines = {
                    "Kain paid for his drinks with a story. On the storm night he saw a man walk into the rift in the cliff.",
                    "A hammer in one hand, an iron plate etched with a silver seal on his chest. The rift closed behind his back.",
                    "\"That was no fleeing stride. That was a gatekeeper walking in to shut the door.\"",
                },
            },
            fee_ledger = {
                title = "Record 5 · Where the Ward Fee Went",
                lines = {
                    "A copy of the guild vault ledger. The 'ward fee' column paid for pass printing and surveyors' wages, never for wards.",
                    "The ward is only a fence. What held the door shut every night was this workshop's showcase.",
                    "The guild knew. The moment the master vanished, they rushed the inheritance and set the fee.",
                    "The price of keeping a new gatekeeper from knowing what they are — that is the ward fee.",
                },
            },
            beyond_gate = {
                title = "A Pulse Beyond the Gate",
                lines = {
                    "Every piece of evidence points one way. The master did not vanish. He blocked the rift with his own body to buy time for the seal.",
                    "The silver seals under customers' relics are letters he sends out from inside the portal. While a seal is warm, he still holds.",
                    "But the rift eats into him, bit by bit. Sixty days from now, he will no longer be himself.",
                    "Time to sign the contract's last page, 'The Master's Trace'. Follow the silver seals into the portal and find him.",
                },
            },
        },
    },
}
