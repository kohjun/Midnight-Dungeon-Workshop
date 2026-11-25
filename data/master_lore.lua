-- data/master_lore.lua
-- 스승 실종 서사 아카이브 '스승의 기록' (systems/MasterLore · 도감 [스승의 기록] 탭 ui/CompendiumLore, 문구 data/locales/<언어>/lore.lua
-- 의 lore.entries.<id>). 공방을 이어받은 당신이 모은 증거 메모 — '스승의 흔적' 캠페인의 수기(스승의 1인칭)로 이어지는 앞이야기. 로직 없음.
--   order   : 표시 순서
--   entries : clear = 이 계약을 클리어하면 열린다 (progress.txt 의 cleared — 예전 프로필도 클리어 기록대로 열린다)
--             kind  = "clue"(기본 3계약의 초기 단서) · "record"(악몽 클리어 기록) · "core"(진실 — 5단계 '스승의 흔적'으로 이어진다)
--   full_unlock : 이 계약을 클리어하면 모든 기록이 열린다 (악몽)

return {
    order = { "cold_tea", "torchless_survey", "warm_sockets", "witness", "fee_ledger", "beyond_gate" },
    entries = {
        cold_tea = { clear = "apprentice", kind = "clue" },
        torchless_survey = { clear = "broker", kind = "clue" },
        warm_sockets = { clear = "veteran", kind = "clue" },
        witness = { clear = "abyss", kind = "record" },
        fee_ledger = { clear = "abyss", kind = "record" },
        beyond_gate = { clear = "abyss", kind = "core" },
    },
    full_unlock = "abyss",
    kind_colors = { clue = { 0.86, 0.78, 0.58 }, record = { 0.74, 0.62, 0.92 }, core = { 0.62, 0.84, 0.95 } },
}
