-- data/locales/ko/endless.lua
-- 심연 무한 모드(endless.*) · 도전과제 화면과 스팀 연동(steam.*) 문구. 키 구조는 en/endless.lua 와 같다. 로직 없음.

return {
    endless = {
        button = "심연 무한 모드 이어하기",
        hud_day = "{day}일 (무한)",
        badge_line = "심연 무한 모드 — {start}일차부터, 무한 {days}일째. 밤마다 마물이 가파르게 강해집니다.",
        started = "심연 무한 모드 — {day}일차. 계약은 끝났지만 포탈은 닫히지 않는다",
        elite_offer = "포탈 정예 결전의 날 — 상단 보라 띠를 눌러 도전할 수 있습니다",
        elite_on = "오늘 밤 포탈 정예 결전에 도전합니다",
        elite_off = "정예 결전을 건너뜁니다 — 오늘 밤은 공방 방어",
        best_line = "심연 무한 모드 최고 기록: {day}일 ({contract})",
        best_none = "심연 무한 모드 기록 없음 — 계약을 이기면 결과 화면에서 이어 갈 수 있습니다",
        portal = {
            title = "포탈 정예 결전",
            band_offer = "포탈 정예 결전 #{index} ({boss} 강화판) — 띠를 눌러 도전",
            band_on = "오늘 밤 정예 결전 #{index} 돌입 ({boss}) — 다시 누르면 취소",
            scale = "정예 결전 #{index}\n보스 체력 x{hp}\n보스 피해 x{damage}",
            reward = "승리 보상: 연마석 {stones}\n{gold} G (스타일 등급 배율)",
            toggle_on = "띠를 누르면 오늘 밤 도전합니다 (기본은 공방 방어)",
            toggle_off = "도전 신청됨 — 띠를 다시 누르면 취소",
            defeat = "지면 심연 무한 모드가 끝납니다 (정산)",
        },
        result = {
            headline = "심연 무한 정산",
            reason = {
                defeat = "방벽이 무너졌다",
                bankrupt = "결계 유지비를 내지 못해 퇴거당했다",
                portal = "포탈 정예 결전에서 쓰러졌다",
                abandoned = "공방 문을 닫았다",
                victory = "안전 상한 일차에 닿았다",
            },
            reached = "{day}일 도달",
            record_badge = "신기록",
            record_new = "최고 기록 갱신! (이전 {previous}일)",
            record_keep = "최고 기록: {best}일",
            days = "무한 모드 {start}일차부터 {days}일 생존",
            kills = "처치 {kills}  |  정예 결전 승리 {elites}",
            gold = "무한 모드 수익 {earned} G  |  결계 유지비 {tributes}회",
            best = "최고 강화 장비: +{level} {name}",
            awakened = "  |  각성 {count}",
            best_none = "강화한 장비 없음",
        },
    },

    steam = {
        tab_relics = "유물",
        tab_achievements = "도전과제",
        progress = "{done} / {total} 달성",
        unlocked = "달성",
        locked = "미달성",
        unlocked_line = "도전과제 달성: {names}",
        relic_reward = "보상: 특수 유물 '{relic}'",
        connected = "스팀 도전과제와 연동됨",
        offline = "로컬 기록 — 스팀 버전에서는 스팀 도전과제로도 열립니다",
    },
}
