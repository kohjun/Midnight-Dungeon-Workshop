-- conf.lua
-- LÖVE 엔진 설정. 게임 로직 금지.

-- t.console 로 띄운 콘솔(또는 lovec)에 print 로그가 즉시 보이도록 stdout 버퍼링 해제
io.stdout:setvbuf("no")

function love.conf(t)
    -- 세이브 디렉토리 이름: 개발 실행(love .) = %APPDATA%\LOVE\midnight_workshop,
    -- 퓨즈 배포 빌드(MidnightDungeonWorkshop.exe) = %APPDATA%\midnight_workshop (LÖVE 가 LOVE 폴더를 빼고 쓴다)
    t.identity = "midnight_workshop"
    t.version = "11.5"
    -- Windows 표준 출력 로깅용 콘솔. 퓨즈 배포 빌드에서는 띄우지 않는다 (필요하면 실행 인자 --console 로 연다).
    -- love.filesystem 은 conf.lua 보다 먼저 초기화되고 퓨즈 여부도 그 전에 정해진다 (LÖVE 11.5 boot.lua)
    local fused = love.filesystem ~= nil and love.filesystem.isFused ~= nil and love.filesystem.isFused()
    t.console = not fused

    t.window.title = "Midnight Dungeon Workshop"
    t.window.width = 1280
    t.window.height = 720
    t.window.resizable = false
    t.window.vsync = 1
    -- 125%/150% 디스플레이 배율에서 운영체제가 1배 화면을 늘려 번지게 하지 않고 물리 픽셀로 그린다.
    -- 그리기·마우스 좌표는 DPI 배율 단위로 유지되고(core/Viewport), 글자는 ui/FontCache 가 물리 해상도로 래스터화한다
    t.window.highdpi = true
    t.window.usedpiscale = true
end
