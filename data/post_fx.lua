-- data/post_fx.lua
-- 화면 후처리 기본값 (systems/PostFx · ui/PostFx — 셰이더 라이브러리 lib/moonshine). 로직 없음.
-- --tune [후처리] 탭(ui/TunePanelPostFx)이 이 표를 실시간으로 바꾸고, 사람이 고른 값은 data/tune_overrides.lua 에 남는다
-- (경로 "post_fx.<효과>.<값>" — systems/TuneOverrides). 효과 이름은 moonshine 효과 이름 그대로, 체인 순서는 order.
--   enabled   : 마스터 ON/OFF — 꺼지면 원본 화면 그대로 (캔버스 · 셰이더 패스 0)
--   glow      : 밝은 부분만 은은하게 빛나게 — min_luma(밝기 문턱, 0~1) 이상인 픽셀만 번진다. 일반 UI 글자(밝기 약 0.92)는 번지지
--               않도록 높게, strength 는 블러 반경(가우스 시그마, 정수일수록 셰이더를 덜 다시 만든다)
--   chromasep : 패링 · 강타 순간 색수차 — 평소 0, 임펄스(peak_radius px)가 decay_sec 초 동안 제곱으로 줄어든다. 강타는
--               slam_scale 배 · slam_decay 초. 반경이 min_radius 이하면 패스를 끈다
--   colorgradesimple : 다크 판타지 색보정 — RGB 배율 factors (먹선 일러스트 · 9-슬라이스 UI · VFX 톤을 한데 묶는 미세한 웜톤)
--   vignette  : 외곽 먹색 눌림 — radius(밝은 원 바깥 끝) · softness(번지는 폭) · opacity(최대 농도) · color(0~255 먹색).
--               가장자리 HUD · 툴팁 글자가 묻히지 않게 옅게

return {
    enabled = true,
    order = { "glow", "chromasep", "colorgradesimple", "vignette" },
    glow = { enabled = true, strength = 3, min_luma = 0.95 },
    chromasep = { enabled = true, peak_radius = 3.5, angle = 0.35, decay_sec = 0.16, slam_scale = 0.55, slam_decay = 0.11,
        min_radius = 0.01 },
    colorgradesimple = { enabled = true, factors = { 1.0, 0.97, 0.92 } },
    vignette = { enabled = true, radius = 1.05, softness = 0.55, opacity = 0.18, color = { 14, 10, 12 } },
}
