-- data/locales/en/portal.lua
-- Text for the 'Master's Trace' portal expeditions (bosses, day notice band, duel HUD, controls, results). Numbers live in
-- data/portal_combat.lua.

return {
    portal = {
        boss = {
            warden = { name = "Rift Warden", title = "Portal Scouting" },
            master = { name = "Rift Echo — Master Orwen", title = "Final Duel" },
        },
        date = "{date} · {title}",
        button = "Enter the portal",
        notice = {
            band = "Tonight you enter the portal yourself (showcase off · only your equipped weapon and armor count)",
            title = "Tonight: {title}",
            body = "Instead of defending the workshop, the hero walks into the portal and duels {boss} one on one. The showcase, synergies and the ward wall do nothing; only the hero's HP and four equipped pieces (forge level and durability) count.",
            gear = "Hero now: HP {hp} · portal attack {attack} · damage reduction {reduction}%",
            final = "Seal array {lit}/4 — the number lit when you step in decides the ending (4/4 = true ending)",
            reward = "Win for one of the master's journals, tempering stones and gold",
            tip = "You can equip a showcase weapon in the gear panel's weapon slot and take it along. Forge your gear before closing up.",
            defeat = "If the hero's HP reaches 0, the contract ends.",
        },
        arrival = {
            warden = "The Rift Warden bars the way",
            master = "The master's echo raises his hammer",
        },
        hud = {
            hero = "Hero",
            hp = "HP {hp} / {max}",
            overdrive = "Overdrive {seconds}s",
            phase2 = "Phase 2",
            aegis = "Rift Aegis — broken {pct}%",
            groggy = "Groggy!",
            erosion = "Rift erosion",
            pause = "ESC pause",
        },
        keys = { attack = "Attack", block = "Block", roll = "Roll", q = "Weapon", e = "Armor", r = "Overdrive" },
        controls = {
            move = "WASD / arrows — move in 8 directions (step up and down out of zones and lanes)",
            attack = "Left click / J — attack with your weapon (3-hit melee combo, single shot for ranged weapons)",
            block = "Right click / Shift — cut frontal damage by 70%. Press within 0.22s of a hit for a Just Guard (95% + golden counter)",
            roll = "Space — roll where you are moving (invulnerable {invuln}s · cooldown {cooldown}s)",
            ground = "Red ground circles cannot be blocked — roll or walk out of them.",
        },
        aegis_hint = "Break the shield with R Overdrive, Just Guards or Q!",
        aegis_broken = "Aegis broken! Groggy",
        just = "Just Guard!",
        tooltip = {
            title = "{address} · portal duel",
            vital = "HP {hp} / {max} · portal attack {attack} · damage reduction {reduction}%",
            offense = "Crit {crit}% (x{mult}) · move speed {speed}% · roll invulnerable {invuln}s / cd {roll}s",
            utility = "Curse & erosion resist {resist}% · skill cooldown -{cooldown}%",
        },
        fx = {
            gear_warning = "{name} is wearing thin! ({slot})",
            gear_worn_out = "{name} is worn out — {slot} stopped working",
            cooldown = "{key} cooldown {seconds}s",
        },
        result = {
            won = "Expedition won",
            final_won = "The rift echo falls asleep",
            lost = "You fell in the portal",
            lost_text = "The hero collapsed inside the rift and the contract ends.",
            time = "Duel {seconds}s · HP left {hp}%",
            journal = "Found the master's journal #{index}",
            journal_none = "You already hold every journal",
            stones = "Tempering stones +{amount}",
            gold = "Gold +{amount} G",
            sealed = "Seal array {lit}/4 lit — the resonance closes the rift",
            unsealed = "Seal array {lit}/4 — the rift stays open",
            confirm = "Click or Space — back to the workshop",
        },
    },
}
