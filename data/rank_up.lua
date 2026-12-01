-- data/rank_up.lua
-- 무기 성급 상승 연출 (ui/StarRankUp — evolution:star_up). 로직 없음. 시각 · 타이밍 값은 사람이 --tune [손맛] '성급 상승 연출'에서 고른다.
--   흐름: 칸에서 화면 가운데로 떠오름(rise) → 터짐(빛살 · 충격 고리 · 불티 · 흔들림 · 섬광 · 소리) → 별이 하나씩 찍힘(stamp 간격,
--         마지막 = 새 별은 크게) → 머무름(hold) → 흐려짐(fade). 위 제목 "N성" · 아래 성급 키워드(evolution.rank_up.<N>).
--   tiers[N] = 도달한 성급의 세기 — 높을수록 화면이 어둡고 빛살 · 고리 · 불티 · 흔들림 · 크기가 커진다 (5성 = 궁극 색 + 역회전 빛살 겹)
return {
    center = { x = 640, y = 410 },      -- 연출 중심 (위쪽 알림 띠를 비켜 가운데보다 조금 아래)
    rise = 0.32,                        -- 칸 → 가운데로 떠오르는 시간 (초)
    stamp = 0.17,                       -- 별 하나가 찍히는 간격 (초)
    hold = 0.95,                        -- 다 찍힌 뒤 머무는 시간 (초)
    fade = 0.4,                         -- 흐려지는 시간 (초)
    icon = 108,                         -- 가운데 무기 그림 크기 (px, 단계 scale 배)
    medallion = 0.66,                   -- 무기 뒤 먹빛 메달 반지름 (그림 크기 배)
    pop = 0.22,                         -- 터지는 순간 무기 그림이 부푸는 몫
    star_r = 15,                        -- 별 반지름 (px)
    star_gap = 42,                      -- 별 사이 (px)
    star_y = 108,                       -- 별 줄 (중심 아래 px)
    star_pop = 1.6,                     -- 새 별이 찍힐 때 처음 크기 배 (1 + star_pop 에서 1 로)
    title_y = -132,                     -- 제목 "N성" (중심 위 px)
    label_y = 140,                      -- 성급 키워드 (중심 아래 px)
    ray_len = 300,                      -- 빛살 길이 (px, 단계 scale 배)
    ray_width = 0.07,                   -- 빛살 밑동 폭 (라디안 — 끝으로 갈수록 가늘고 흐려진다)
    ray_alpha = 0.32,
    ray_spin = 0.35,                    -- 빛살 회전 (라디안/초)
    stamp_sound = "forge_strike",
    tiers = {
        [2] = { dim = 0.45, rays = 8, rings = 1, burst = 36, shake = 0.2, scale = 1.0, flash = 0.12, orbit = 0, sound = "forge_success" },
        [3] = { dim = 0.55, rays = 12, rings = 2, burst = 60, shake = 0.35, scale = 1.08, flash = 0.18, orbit = 3, sound = "forge_overclock_ok" },
        [4] = { dim = 0.62, rays = 16, rings = 3, burst = 90, shake = 0.5, scale = 1.16, flash = 0.24, orbit = 5, sound = "forge_breakthrough" },
        [5] = { dim = 0.7, rays = 24, rings = 4, burst = 140, shake = 0.75, scale = 1.26, flash = 0.32, orbit = 8, sound = "forge_breakthrough",
            ultimate = true },
    },
}
