-- data/ui_theme.lua
-- UI 디자인 토큰 (먹선 · 철제 · 양피지 장부 · 밀랍 — 원화 스킨 assets/ui/skin/ 과 같은 팔레트). 로직 없음.
-- data/ui.lua 의 color 가 이 값을 복사해 쓰고, ui/UiSkin 의 게이지 바닥 · 스킨이 없을 때(--missing-assets)의
-- 코드 그림(ui/Frame · ui/Button · ui/TooltipBox)도 이 색을 쓴다. 색을 바꿀 때는 여기만 고친다.
--   ink            #120E0B  먹 외곽선
--   bg_void        #121014  화면 바탕 · 게이지 바닥
--   surface_iron   #242126  조작부 패널 (panel_iron)
--   surface_iron_hover #322D34
--   surface_ledger #231C16  정보 · 툴팁 장부 (panel_ledger)
--   surface_parchment #D8C7A8
--   border_brass   #9C7A3C  /  border_brass_bright #D9A441
--   wax_crimson    #8E241E  주 실행 버튼 (한 화면에 하나)  /  wax_hover #B02E26
--   text_primary   #E9DEC9  /  text_muted #9D917E  /  text_ink #1D1510
--   holy_teal      #56B4B8  /  ember_orange #E86A17  /  danger #C84337

return {
    ink = { 0.071, 0.055, 0.043 },
    bg_void = { 0.071, 0.063, 0.078 },
    surface_iron = { 0.141, 0.129, 0.149 },
    surface_iron_hover = { 0.196, 0.176, 0.204 },
    surface_ledger = { 0.137, 0.110, 0.086 },
    surface_tab_active = { 0.290, 0.184, 0.086 },     -- #4A2F16 활성 탭 (tab_active)
    border_iron_rust = { 0.420, 0.357, 0.325 },       -- #6B5B53 비활성 탭 · 보조 버튼 철테
    surface_parchment = { 0.847, 0.780, 0.659 },
    border_brass = { 0.612, 0.478, 0.235 },
    border_brass_bright = { 0.851, 0.643, 0.255 },
    wax_crimson = { 0.557, 0.141, 0.118 },
    wax_hover = { 0.690, 0.180, 0.149 },
    text_primary = { 0.914, 0.871, 0.788 },
    text_muted = { 0.616, 0.569, 0.494 },
    text_ink = { 0.114, 0.082, 0.063 },
    holy_teal = { 0.337, 0.706, 0.722 },
    ember_orange = { 0.910, 0.416, 0.090 },
    danger = { 0.784, 0.263, 0.216 },
}
