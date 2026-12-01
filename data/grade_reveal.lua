-- data/grade_reveal.lua
-- 감정 등급 판명 연출 (ui/FeedbackGrades — appraisal:grade_revealed, 소리는 data/audio.lua 의 grade_reveal). 로직 없음.
--   일반 등급은 예전 연출 그대로(등급 색 고리 하나 + 떠오르는 등급 글자). 희귀 · 유니크 · 전설은 tiers 의 값만큼 더한다 —
--   색은 등급 색(data/items.lua 의 grades[].color). 위조가 드러난 손님 유물(진짜 등급 < 주장)은 축하하지 않는다(예전 연출).
--   rings = 겹 고리 수 · ring_to = 가장 큰 고리 반지름(px) · ring_life(초) · ring_width(px)
--   burst = 반짝 파편 수 · speed = 파편 최고 속도(px/초) · flash = 화면 섬광 알파(0 = 없음) · flash_time(초) · shake(0~1)
--   hop = 작업대 유물이 튀어 오른다 (ui/AmbientEffects) · text = 등급 글자 크기(px) · text_life(초) · text_style("crit" = 굵은 외곽선 바운스)
--   beam = 유물 위로 솟는 빛기둥 (w · h px · time 초 — ui/Effects:beam, 없으면 없음) · rise = 빛기둥을 따라 솟는 파편 수
-- --tune 손맛 탭 '감정 등급 판명' 그룹이 이 값을 바꾸고 [테스트]가 희귀 → 유니크 → 전설을 차례로 보여 준다.

return {
    tiers = {
        rare = { rings = 2, ring_to = 150, ring_life = 0.6, ring_width = 5, burst = 26, speed = 300, flash = 0, flash_time = 0.2,
            shake = 0, hop = false, text = 24, text_life = 1.2 },
        unique = { rings = 3, ring_to = 185, ring_life = 0.75, ring_width = 6, burst = 52, speed = 380, flash = 0.14, flash_time = 0.3,
            shake = 0.12, hop = true, text = 28, text_life = 1.4, text_style = "crit", rise = 10 },
        legendary = { rings = 4, ring_to = 240, ring_life = 0.95, ring_width = 7, burst = 96, speed = 480, flash = 0.3, flash_time = 0.45,
            shake = 0.32, hop = true, text = 34, text_life = 1.8, text_style = "crit", rise = 24,
            beam = { w = 110, h = 320, time = 0.85 } },
    },
    sparkle = { 1, 1, 1 },          -- 파편 두 번째 색 (등급 색과 섞는다)
}
