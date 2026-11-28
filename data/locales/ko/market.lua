-- data/locales/ko/market.lua
-- 개편 패치 A 문구: 손님 거래 이력(history) · 무기 흡수 진화(evolution) · 길드 경매장(auction). 숫자 · 짧은 낱말만. 로직 없음.

return {
    history = {
        title = "{name} 거래 이력",
        priors = "전과 {count} / {size}",
        odds = "결함 확률 {pct}%",
        discount = "UV 할인 {min}~{max}%",
        day = "{day}일",
        before = "이전",
        verdicts = {
            clean = "정상", crack = "균열", curse = "저주", forged = "위조", declared = "저주 (신고)", unknown = "미확인",
        },
    },

    evolution = {
        star = "{star}성",
        gauge = "게이지 {gauge} / {need}",
        max = "궁극",
        locked = "특성 잠김\n2성 해금",
        offer_pending = "3성 분기 선택 대기",
        no_absorb = "흡수 불가",
        crack_rule = "이웃 마모 x{mult}\n흡수 {pct}%",
        neighbor_wear = "이웃 균열 마모 x{mult}",
        skill_line = "{name}\n{cooldown}초 | x{power}",
        kinds = { focus = "집중", spread = "확산" },
        branch_title = "{name} 3성 진화",
        branch_sub = "분기 2택1",
        branch_hint = "1, 2 또는 클릭",
        skills = { meteor = "유성", storm = "뇌우", reap = "수확", midas = "황금 폭발" },
        catalysts = { mid = "진화 촉매 +300", high = "상급 진화 촉매 +900" },
        branches = {
            fire = {
                focus = { name = "업화 집중", desc = "화상 대상 피해 +{pct}%" },
                spread = { name = "불길 번짐", desc = "주변 {radius}px 화상\n초당 {dps}" },
            },
            lightning = {
                focus = { name = "과전류", desc = "감전 대상 피해 +{pct}%" },
                spread = { name = "연쇄 폭풍", desc = "{chance}%\n연쇄 {count}\n피해 {pct}%" },
            },
            curse = {
                focus = { name = "처형 낙인", desc = "직격 피해 +{pct}%" },
                spread = { name = "저주 파동", desc = "주변 {radius}px\n피해 {pct}%" },
            },
            gold = {
                focus = { name = "황금 일격", desc = "직격 피해 +{pct}%\n처치 골드 x{mult}" },
                spread = { name = "동전 폭풍", desc = "주변 {radius}px\n피해 {pct}%\n넉백" },
            },
        },
    },

    auction = {
        start = "경매 시작",
        running = "경매 진행 중",
        used = "오늘 경매 끝",
        reset = "아침 초기화",
        title = "길드 경매장",
        left = "남은 개최 {left} / {max}",
        lots_title = "등장 매물",
        lot_star = "{min}성~{max}성 희귀 무기",
        lot_forge = "+{min}~+{max} 고강화 완제품",
        lot_buy = "정가 {min}~{max}% 고가 매입",
        lot_catalyst = "진화 촉매",
        limit = "제한 시간 {seconds}초",
        today = "오늘 {count} / {max}",
        gold = "보유 {gold} G",
        time = "남은 {seconds}초",
        kind_sell = "팝니다",
        kind_buy = "삽니다",
        buy = "구매 {price} G",
        sell = "판매 {price} G",
        price = "{price} G",
        offer = "제시 {price} G",
        offer_none = "맞는 유물 없음",
        ratio = "시세 x{ratio}",
        item_name = "+{level} {name} | {star}",
        item_name_plain = "{name} | {star}",
        want = "{name} | {star}성 이상",
        waiting = "매물 대기",
        no_match = "맞는 내 유물 없음",
    },
}
