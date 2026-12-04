-- 상하좌우 유물 조합. 반경은 레인 field_scale 적용 전, 보너스는 원래 수치에 대한 비율.
return {
    order = { "plasma", "shatter", "hellfire", "harvest", "twin" },
    plasma = { examples = { "flame_sword", "lightning_orb" }, bonus = 0.30, radius = 85, nearby = 2 },
    shatter = { examples = { "coin_golem", "frost_crossbow" }, bonus = 0.35 },
    hellfire = { examples = { "flame_sword", "bloodstone_idol" }, dps = 0.15, duration = 2, radius = 100, nearby = 3 },
    harvest = { examples = { "cursed_dagger", "golden_chalice" }, bonus = 0.25, minimum = 1 },
    twin = { examples = { "flame_sword", "flame_sword" }, star = 5, chance = 0.20, power = 0.75 },
}
