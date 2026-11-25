-- data/locales/en/intel.lua
-- Patch B strings: day wave intel (intel) · night damage meter (meter) · surprise hero buyer (buyer). No logic.
-- Functional UI text is numbers and short keywords only (CLAUDE.md finishing rule 1).

return {
    intel = {
        prefix = "Tonight:",
        title = "Tonight's intel · {date}",
        traits = { heavy = "Heavy armor", swift = "Fast swarm", artillery = "Artillery", swarm = "Slime horde", mixed = "Mixed" },
        advice = {
            pierce = "Pierce/single", rapid = "Rapid/slow", intercept = "Hero intercept", area = "Area/chain",
            balanced = "Balanced", web = "Break webs", burst = "Burst down", mixed_damage = "Phys+elemental",
        },
        boss = "Boss {name}",
        midboss = "Mid-boss {name}",
        stats = "~{count} foes · {seconds}s night · Threat {threat}%",
        mix = "{name} {pct}%",
        groups = "Heavy {heavy}% · Fast {swift}% · Artillery {artillery}",
        advice_line = "Advice: {advice}",
    },
    meter = {
        button = "DMG",
        title = "Tonight's damage",
        detail_title = "Damage · {date}",
        total = "Total {damage} · Kills {kills}",
        hero = "Hero",
        empty = "—",
        graph = "Damage graph",
        back = "Back",
    },
    buyer = {
        title = "Surprise hero",
        heroes = { aldric = "Aldric the Silver Knight", seline = "Seline the Huntress", brenna = "Brenna the Mercenary",
            maren = "Maren the Pilgrim" },
        awaken = "Awaken {count}",
        value = "Base value {value} G",
        sale = "Sell {sale} G",
        offer = "Offer {price} G",
        ratio = "x{ratio}",
        accept = "Sell {price} G",
        decline = "Decline",
        hint = "Enter accept · Esc decline",
        arrived = "{name} · showcase offer",
        sold = "{item} sold +{price} G (x{ratio})",
        left = "{name} left",
    },
}
