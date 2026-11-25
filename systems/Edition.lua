-- systems/Edition.lua
-- 본편 / 무료 체험판 구분 (data/edition.lua). 체험판이면 demo_contracts 밖의 계약은 잠기고("본편"),
-- 심연 무한 모드 · 스팀 도전과제 전달이 꺼지며, 계약 승리 결과 화면이 체험판 완료 줄 + [본편 상점]이 된다.
--   Edition.is_demo() · allows(id) · full_only(id) · endless() · steam() · store_url() · full_features()
--   Edition.set_demo(on) — 개발 실행 --demo · 스모크 테스트 (배포 체험판은 data/edition.lua 자체가 demo = true)

local EDITION = require("data.edition")

local Edition = {}

function Edition.is_demo()
    return EDITION.demo == true
end

function Edition.set_demo(on)
    EDITION.demo = on and true or false
end

-- 이 판에서 그 계약을 할 수 있는지 (본편은 늘 true — 해금은 systems/Progress 가 따로 본다)
function Edition.allows(id)
    if not Edition.is_demo() then
        return true
    end
    for _, allowed in ipairs(EDITION.demo_contracts) do
        if allowed == id then
            return true
        end
    end
    return false
end

-- 체험판에서 본편 전용으로 잠긴 계약인지
function Edition.full_only(id)
    return not Edition.allows(id)
end

function Edition.endless()
    return not Edition.is_demo()
end

function Edition.steam()
    return not Edition.is_demo()
end

-- [본편 상점] 주소 (본편이거나 비어 있으면 nil)
function Edition.store_url()
    if not Edition.is_demo() or EDITION.store_url == nil or EDITION.store_url == "" then
        return nil
    end
    return EDITION.store_url
end

function Edition.full_features()
    return EDITION.full_features
end

return Edition
