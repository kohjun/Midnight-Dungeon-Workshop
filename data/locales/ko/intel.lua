-- data/locales/ko/intel.lua
-- 개편 패치 B 문구: 낮 웨이브 제보(intel) · 밤 딜미터기(meter) · 돌발 용사 매입(buyer). 로직 없음.
-- 기능 UI 문구는 숫자 · 짧은 키워드만 (CLAUDE.md 마감 원칙 1).

return {
    intel = {
        prefix = "오늘 밤 제보:",
        title = "오늘 밤 제보 · {date}",
        traits = { heavy = "중장갑 우세", swift = "빠른 소형 물량", artillery = "포격술사 출현", swarm = "슬라임 물량", mixed = "일반 혼성" },
        advice = {
            pierce = "관통/단일 권장", rapid = "연사/둔화 권장", intercept = "주인공 요격", area = "범위/연쇄 권장",
            balanced = "고른 배치", web = "거미줄 연타", burst = "빠른 처치", mixed_damage = "물리+원소 혼합",
        },
        boss = "대보스 {name}",
        midboss = "중간 보스 {name}",
        stats = "예상 {count}마리 · 밤 {seconds}초 · 위협도 {threat}%",
        mix = "{name} {pct}%",
        groups = "중장갑 {heavy}% · 고속 {swift}% · 포격 {artillery}",
        advice_line = "권장: {advice}",
    },
    meter = {
        button = "피해",
        title = "오늘 밤 피해",
        detail_title = "{date} 밤 피해",
        total = "합계 {damage} · 처치 {kills}",
        hero = "주인공",
        empty = "—",
        graph = "피해 그래프",
        back = "정산으로",
    },
    buyer = {
        title = "돌발 용사",
        heroes = { aldric = "은빛 기사 알드릭", seline = "숲의 사냥꾼 셀린", brenna = "용병 대장 브렌나", maren = "순례 성기사 마렌" },
        awaken = "각성 {count}",
        value = "기준 가치 {value} G",
        sale = "처분 {sale} G",
        offer = "제안 {price} G",
        ratio = "x{ratio}",
        accept = "판매 수락 {price} G",
        decline = "거절",
        hint = "Enter 수락 · Esc 거절",
        arrived = "{name} · 진열장 매입 제안",
        sold = "{item} 판매 +{price} G (x{ratio})",
        left = "{name} 떠남",
    },
}
