-- 일반 밤의 방벽 공격. 간격은 기본 공성 주기의 배수이며 각 목록의 평균은 1.
-- 동일한 원화를 쓴 우두머리에게 이 동작을 주지 않도록 type_id 로 찾는다.
return {
    goblin = {
        intervals = { 0.35, 1.65 }, windup = 0.20, lunge = 0.085, recover = 0.18,
        pull = 0.40, reach = 0.48, back = 0.16, lean = 0.19, arm = 1.25, color = { 1, 0.58, 0.16 },
    },
    ogre = {
        intervals = { 1.30, 0.70 }, windup = 0.64, lunge = 0.16, recover = 0.42,
        pull = 0.25, reach = 0.28, back = 0.26, lean = 0.25, arm = 1.8, color = { 1, 0.24, 0.1 },
    },
    slime = {
        intervals = { 1 }, windup = 0.34, lunge = 0.34, recover = 0.32,
        pull = 0.42, reach = 0.49, back = 0, lean = 0, arm = 1, color = { 0.82, 0.49, 1 },
    },
}
