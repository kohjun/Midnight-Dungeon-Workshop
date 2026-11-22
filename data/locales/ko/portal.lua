-- data/locales/ko/portal.lua
-- '스승의 흔적' 포탈 원정 결투 문구 (보스 · 낮 예고 띠 · 결투 HUD · 조작 · 결과). 수치는 data/portal_combat.lua.

return {
    portal = {
        boss = {
            warden = { name = "균열의 파수꾼", title = "포탈 정찰 원정" },
            master = { name = "균열의 잔영 — 스승 오르웬", title = "최종 결전" },
        },
        date = "{date} · {title}",
        button = "포탈 돌입",
        notice = {
            band = "오늘 밤 포탈로 직접 돌입합니다 (진열장 미적용 · 장착한 무기와 방어구만 사용)",
            title = "오늘 밤: {title}",
            body = "공방 수성 대신 주인공이 포탈 안으로 들어가 {boss}과(와) 1:1로 싸웁니다. 진열장 · 시너지 · 방벽은 쓰이지 않고, 주인공 HP 와 장착 4부위(강화 · 내구도 반영)만 적용됩니다.",
            gear = "지금 주인공: HP {hp} · 포탈 공격력 {attack} · 피해 감소 {reduction}%",
            final = "봉인진 {lit}/4 — 돌입하는 순간의 점화 수로 결말이 갈립니다 (4/4 면 진엔딩)",
            reward = "승리하면 스승의 수기 1편 · 연마석 · 골드",
            tip = "진열장 무기를 장비창 무기 칸에 장착해 들고 갈 수 있습니다. 영업 마감 전에 용광로로 장비를 다듬으세요.",
            defeat = "주인공 HP 가 0 이 되면 계약이 끝납니다.",
        },
        arrival = {
            warden = "균열의 파수꾼이 길을 막는다",
            master = "스승의 잔영이 망치를 든다",
        },
        hud = {
            hero = "주인공",
            hp = "HP {hp} / {max}",
            overdrive = "과부하 각성 {seconds}초",
            phase2 = "2페이즈",
            aegis = "균열 아이기스 — 파훼 {pct}%",
            groggy = "그로기!",
            erosion = "균열 침식",
            pause = "ESC 일시정지",
        },
        keys = { attack = "공격", block = "방어", roll = "구르기", q = "무기 스킬", e = "갑옷 스킬", r = "과부하 각성" },
        controls = {
            move = "WASD / 방향키 — 8방향 이동 (위아래로 장판 · 레인 피하기)",
            attack = "좌클릭 / J — 장착 무기로 공격 (근접 3타 콤보 · 원거리 무기는 단발 투사)",
            block = "우클릭 / Shift — 정면 피해 70% 경감. 맞기 직전 0.22초 안에 누르면 저스트 가드 (95% 경감 + 황금 충격파 반격)",
            roll = "Space — 이동 방향으로 구르기 (무적 {invuln}초 · 쿨타임 {cooldown}초)",
            ground = "붉은 원형 장판은 막을 수 없습니다 — 구르거나 걸어서 빠지세요.",
        },
        aegis_hint = "R 과부하 각성 또는 저스트 가드 / Q 로 보호막을 깨뜨려라!",
        aegis_broken = "아이기스 파훼! 그로기",
        just = "저스트 가드!",
        tooltip = {
            title = "{address} · 포탈 결투",
            vital = "HP {hp} / {max} · 포탈 공격력 {attack} · 피해 감소 {reduction}%",
            offense = "치명타 {crit}% (x{mult}) · 이동속도 {speed}% · 구르기 무적 {invuln}초 / 쿨 {roll}초",
            utility = "저주 · 침식 저항 {resist}% · 스킬 쿨타임 -{cooldown}%",
        },
        fx = {
            gear_warning = "{name} 마모 위험! ({slot})",
            gear_worn_out = "{name} 완전 마모 — {slot} 효과가 멈췄다",
            cooldown = "{key} 쿨타임 {seconds}초",
        },
        result = {
            won = "원정 승리",
            final_won = "균열의 잔영이 잠든다",
            lost = "포탈에서 쓰러졌다",
            lost_text = "주인공이 균열 속에서 쓰러져 계약이 끝납니다.",
            time = "결투 {seconds}초 · 남은 HP {hp}%",
            journal = "스승의 수기 {index}편을 얻었다",
            journal_none = "수기는 이미 모두 모았다",
            stones = "연마석 +{amount}",
            gold = "골드 +{amount} G",
            sealed = "봉인진 {lit}/4 점화 — 공명이 균열을 닫는다",
            unsealed = "봉인진 {lit}/4 — 균열은 닫히지 않는다",
            confirm = "클릭 또는 Space — 공방으로 돌아가기",
        },
    },
}
