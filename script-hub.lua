--[[
	PickleHub 스크립트 허브 (v2.3.7)
	- v2.3.7: P 고정 + 로딩 링 분리 모션(RingGroup: 위에서 내려와 P 주변 회전 후 아래로 퇴장) · 단계 사이 랜덤 진행률(1%씩 일정 상승이 아니라 0.18~0.52s 간격·1~6% 보폭으로 불규칙 상승, 30% 정체와 주작 티 제거) · UIScale 등장/퇴장 · 헤일로 펄스를 링에 부착
	- v2.3.7 실기 수정: game userdata 15초 대기 제거(waitGameLoaded) · jsonEscape 따옴표/역슬래시 정상 이스케이프 · 링이 안 돌던 RunService type() 검사 제거(RenderStepped→Stepped→Heartbeat) · PICKLEHUB/Loading 글씨가 CanvasGroup 모드에서 안 보이던 TextTransparency 수정 · 65%에서 멈추지 않도록 6.5초 워치독 + buildUI 중간 진행률(75/85%)
	- v2.3.6: 실제 P 로고 PNG(getcustomasset) 스플래시 + 로딩 링·진행률 · 실제 로드 완료 후 퇴장(Begin→로드→Finish) · 사용자 노출 UI 전체 영어 통일
	- v2.3.5: script_key 자동 인증 · HWID 전송 · PickleHub 검증 서버 연동
	- 100% 클라이언트 실행기 전용: 서버 명령, RemoteEvent를 쓰지 않습니다.
	- 맨 위 [SPLASH 섹션] = 풀스크린 초록 + 실제 P 로고 PNG(writefile + getcustomasset, 실패 시 PICKLEHUB 타이포그래피) + 회전 링 + Loading 진행률 인트로
	- 스플래시는 Begin() 으로 유지되고, 레이필드·탭·키 자동 인증이 끝난 직후 Finish() 로 내려갑니다 (최소 0.9s 표시)
	- 색감은 브랜드 로고와 동일: 초록 화면 #1FD18B -> #17B978, P·PICKLEHUB 흰색 #FFFFFF
	- 위쪽 [CORE 섹션] = 스크립트 데이터 + 안전 실행 엔진 (loadstring + pcall)
	- 가운데 [UTIL 섹션] = 클라이언트 유틸 엔진 (Walking speed · Jump power · Infinite jump · FPS boost · Cleanup)
	- 그 아래 [HubGame 섹션] = 게임 감지(PlaceId/UniverseId) + 스코프 필터 + 상태 4분기
	- [KING LEGACY 섹션] = 킹피스 전용 기능 6종 (HubCore.RegisterScript 로 등록 → scriptCount 자동 연동)
	- 아래쪽 [UI 섹션] = Rayfield UI 연결 (탭: Access / Key · Home · All · Common · King Legacy · Favorites · Utilities · Settings)
	- 실행 방법(실행기 콘솔에 한 줄):
	  loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
]]

local HUB_VERSION = "2.3.7"
-- Rayfield 로더 주소. 첫 주소가 실패하면 다음 주소를 차례로 시도합니다.
local RAYFIELD_URL = "https://sirius.menu/rayfield" -- Rayfield 공식 로더 (200 OK 확인됨)
-- 예비 주소. 주소를 확인한 것만 여기에 넣으면 자동으로 순서대로 시도합니다. (지금은 비어 있음)
local RAYFIELD_MIRRORS = {}

-- ===== [v2.3.4 호환] 익스터널 실행기(제노 등) 공통 보호 =====
-- 실행기마다 없는 함수가 달라서, 있으면 쓰고 없으면 다른 길로 갑니다.
local Compat = {}

-- game:HttpGet 을 실행기별로 안전하게 부릅니다. 2번째 인자(true)를 거부하는 실행기가 있어 폴백을 둡니다.
function Compat.httpGet(url, secondArg)
	local attempts = {
		function() return game:HttpGet(url, secondArg) end,
		function() return game:HttpGet(url) end,
		function() return game:HttpGetAsync(url) end,
	}
	local firstErr
	for _, fn in ipairs(attempts) do
		local ok, res = pcall(fn)
		if ok and type(res) == "string" and res ~= "" then
			return res
		end
		local msg = ok and "empty response" or tostring(res)
		if not firstErr or msg:find("nil value") then
			firstErr = firstErr or msg
		end
	end
	return nil, tostring(firstErr or "HTTP request failed")
end

function Compat.sleep(sec)
	if type(task) == "table" and type(task.wait) == "function" then
		task.wait(sec)
		return
	end
	if type(wait) == "function" then
		wait(sec)
		return
	end
	local t0 = os.clock()
	while os.clock() - t0 < sec do end
end

-- 게임이 로드되기 전에 HttpGet·UI 를 만들면 브릿지가 죽는 실행기가 있어 잠깐 기다립니다.
-- v2.3.7 실기 수정: 로블록스의 game 은 type() 이 "userdata" 라서 예전의 type(game) ~= "table" 검사는
-- 항상 false 가 됐고, 매 실행마다 15초를 그냥 기다렸습니다. nil 인지만 보고 IsLoaded 는 pcall 로 확인합니다.
function Compat.waitGameLoaded(maxSeconds)
	maxSeconds = tonumber(maxSeconds) or 15
	local function isLoaded()
		if game == nil then
			return false
		end
		local ok, loaded = pcall(function()
			return game:IsLoaded()
		end)
		if not ok then
			return true -- IsLoaded 를 확인할 방법이 없으면 기다리지 않습니다
		end
		return loaded and true or false
	end
	if isLoaded() then
		return true
	end
	local started = os.clock()
	while os.clock() - started < maxSeconds do
		Compat.sleep(0.1)
		if isLoaded() then
			return true
		end
	end
	return false
end

-- ScreenGui 를 CoreGui 에 못 붙이는 실행기가 있어 PlayerGui 로 폴백합니다.
function Compat.attachScreenGui(gui)
	local ok = pcall(function()
		if type(gethui) == "function" then
			local h = gethui()
			if h then
				gui.Parent = h
				return
			end
		end
		gui.Parent = game:GetService("CoreGui")
	end)
	if ok and gui.Parent ~= nil then
		return true
	end
	local ok2 = pcall(function()
		local Players = game:GetService("Players")
		local lp = Players and Players.LocalPlayer
		local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
		if not pg and lp and type(lp.WaitForChild) == "function" then
			pg = lp:WaitForChild("PlayerGui", 5)
		end
		if not pg then
			error("Could not find PlayerGui", 0)
		end
		gui.Parent = pg
	end)
	return ok2 and gui.Parent ~= nil
end

-- ===== [v2.3.6] P 로고 인트로 스플래시 (IntroSplash · 실제 로고 PNG + 로딩 링/진행률) =====
-- 흐름: Begin() 은 중앙의 P와 별도 RingGroup 을 띄움 → 허브 로드 → Finish() 가 링을 아래로 내보내고 P를 페이드아웃합니다.
--      그래서 레이필드 다운로드가 오래 걸려도 스플래시가 먼저 사라져 화면이 비는 일이 없습니다.
-- 로고: 256x256 투명 PNG(브랜드 P, 약 6.2KB)를 base64 로 내장하고, 실행기에서 writefile + getcustomasset 으로 ImageLabel 에 띄웁니다.
--      base64 디코더는 crypt 같은 외부 라이브러리 없이 순수 Lua 로 돌아가므로 실행기를 가리지 않습니다.
--      writefile / getcustomasset 이 없는 실행기에서는 억지 도형 대신 깔끔한 PICKLEHUB 타이틀 타이포그래피로 내려앉습니다.
-- 링: 흰색 궤도(UIStroke + UIGradient + 밝은 점)가 별도 RingGroup 으로 위에서 진입해 P 주변을 돌고, 로딩 완료 후 아래로 퇴장합니다.
-- 진행률: 로고 아래 "Loading... 0%" 텍스트와 얇은 흰색 바를 두고, SetProgress(percent, status) 로 부팅 단계마다 갱신합니다.
--      화면 숫자는 단계 사이에서 랜덤 점프로 올라갑니다 (30% 정체 · 주작 티 제거 · 아래 stepProgress 참고).
-- 모션: P는 중앙에 고정되고, 링/헤일로만 위에서 진입해 P 주위를 회전한 뒤 아래로 퇴장합니다.
--      P는 페이드인/아웃하고, 진행 영역은 링 퇴장 중 먼저 사라집니다.
-- 실행기에서 TweenService 나 GUI 를 못 쓰면 조용히 건너뛰고 허브는 그대로 뜹니다.
local IntroSplash = {}

do
	-- 브랜드 로고 색: 초록 배경(#1FD18B -> #17B978) 위의 흰색 P(#FFFFFF)
	local BRAND_GREEN      = Color3.fromRGB(31, 209, 139)   -- #1FD18B (화면 위)
	local BRAND_GREEN_DEEP = Color3.fromRGB(23, 185, 120)   -- #17B978 (화면 아래)
	local WHITE            = Color3.fromRGB(255, 255, 255)  -- #FFFFFF (P · 링 · PICKLEHUB)

	-- 시간 축
	local BG_IN     = 0.28   -- 초록 화면이 차오르는 시간
	local ENTER     = 0.55   -- P 그룹 UIScale 이 0.86 -> 1.00 으로 자리 잡는 시간
	local RING_DELAY = 0.25  -- P가 뜬 뒤 링 입장 시작
	local RING_IN    = 0.8   -- 링 입장 (Quint Out)
	local RING_OUT   = 0.6   -- 링 퇴장 (Sine In)
local RING_CLEAR = 0.4  -- 링 퇴장 시작 뒤 P 페이드 시작까지 대기
local P_OUT      = 0.4   -- P 페이드아웃
local BG_OUT    = 0.45   -- 초록 화면이 걷히는 시간 (Sine Out)
local BG_OUT_DELAY = 0.04 -- 초록 화면 페이드아웃 시작 지연
local MIN_SHOW  = 1.10   -- 링 입장(0.25 + 0.8s) 완료 뒤 퇴장 보장
	local OFFSCREEN = 520    -- 화면 밖 출발/도착 거리 (px)
	local REST_Y    = -6     -- 중앙에서 살짝 위 (광학 보정)
	local SPIN_SPEED = 120   -- 로딩 링 회전 속도 (도/초)

	-- v2.3.7 모션 · 진행률 상수
	local ENTER_SCALE = 0.86  -- 등장할 때 로고 덩어리 배율 (1.00 까지 커지며 자리 잡음)
	local CRAWL_MIN_WAIT, CRAWL_MAX_WAIT = 0.18, 0.52 -- 단계 사이 다음 점프까지 기다리는 시간 (초)
	local CRAWL_MIN_STEP, CRAWL_MAX_STEP = 1, 6        -- 한 번에 오르는 폭 (%)
	local BAR_EASE    = 0.18  -- 숫자가 점프할 때 바가 따라가는 시간 (Quad Out)
	local POP_SCALE   = 1.06  -- 100% 완료 팝 최대 배율
	local POP_TIME    = 0.11  -- 팝 한쪽 시간 (올라갔다 내려오는 왕복 0.22s)
	local HALO_BASE   = 200   -- 헤일로 기본 지름 (1.22x 로 퍼져도 244 · 상자 280x344 안)
	local HALO_MAX    = 1.22  -- 헤일로가 퍼지는 최대 배율
	local HALO_T0     = 0.65  -- 헤일로가 나타날 때의 투명도 (퍼지며 1.0 으로 사라짐)
	local HALO_PERIOD = 1.8   -- 헤일로 한 번 퍼지는 시간 (초)

	-- LogoGroup 과 RingGroup 은 같은 280 x 344 기하를 씁니다. P/진행률과 링은 별도 그룹입니다.
	-- v2.3.6 실기 수정 2: CanvasGroup 은 ClipsDescendants = false 여도 자기 경계 밖은 무조건 잘라 냅니다.
	--   예전 값(RING_Y = 100)에서는 링 위쪽 끝이 -20, 그 위에 붙은 OrbitDot 이 -25 까지 올라가
	--   화면에서 P 로고 위쪽이 잘려 보였습니다. 박스를 키우고 링 중심을 내려 전체가 박스 안에 들어오게 했습니다.
	--   링   = RING_Y 중심, 지름 RING_SIZE → 위 136 - 120 = 16,  아래 136 + 120 = 256
	--   점   = 링 위쪽 끝(16)에 붙은 OrbitDot 반지름 5 → 위 11, 아래 21  (박스 위쪽 여유 +11px)
	--   로고 = RING_Y 중심, 한 변 LOGO_SIZE  → 위 52, 아래 220 (링 정중앙)
	--   그 아래 SUB_Y(266~284) · PROGRESS_Y(288~308) · BAR_Y(316~320) 는 링 아래(256)에서 겹치지 않게 내려 놓았습니다.
	--   가로: 링 좌우 20~260, 점 135~145, 글씨는 BOX_W(280) 안쪽 → 어느 것도 박스 밖으로 나가지 않습니다.
	local BOX_W, BOX_H = 280, 344
	local LOGO_SIZE    = 168                       -- ImageLabel 한 변
	local RING_SIZE    = 240                       -- 로딩 링 지름 (로고를 감싸는 궤도)
	local RING_Y       = 136                       -- 링 · 로고가 함께 쓰는 중심 높이 (한 픽셀도 어긋나지 않게)
	local SUB_Y        = 266                       -- PICKLEHUB 서브텍스트 자리 (링 아래 256 + 10)
	local FALLBACK_TEXT = "PICKLEHUB"
	local PROGRESS_Y   = 288                       -- "Loading... 0%" 자리 (서브텍스트 284 아래 + 4)
	local BAR_Y        = 316                       -- 진행 바 자리 (진행 텍스트 308 아래 + 8)
	local BAR_W        = 170                       -- 진행 바 길이

	-- 로고 파일: 실행기 저장소에 이 이름으로 PNG 바이트를 씁니다
	local LOGO_FILE = "picklehub_p_logo_v2.png"
	local PNG_MAGIC = "\137PNG\r\n\26\n"

	-- 실제 P 로고 PNG (256x256 · 투명 · 6.2KB) — base64
	local LOGO_PNG_B64 =
		"iVBORw0KGgoAAAANSUhEUgAAAQAAAAEACAYAAABccqhmAAAYg0lEQVR42u2dfbDcVXnHP8/uTYIU" ..
		"QRRQqIooVtSJIJaANsNLEkggomOrnb74bpU67aC2anVk7HTU0YLjuwwqWq1KRwVGiBJICIpBVBBD" ..
		"C1YRRVAhIEUFhJDk7j7943dO9vBzb3Kzr+fsfj8zmb13s3f3/H57nu/5nue8gRBCCCGEEEIIIYQQ" ..
		"QgghhBBCCCGEEEIIIYQQQgghhBCiCGzYH+DuNsfneI9lmOvvfB7X513+b77l8CHcWw+v8wF/R97l" ..
		"PXotv8/zPu7qXnqXsliX95p32c3MFcKZC4AQQ25gGkAjEZm2xCETAXD3BcBTwpeyKDy2gVZ4jK1L" ..
		"A2gmX6J3Uf30eevSgndr+Rq1FmRHBUmet9r7dWuh6p+9q9bJkuvqdg3M8RlzfTfW5bro8l7M8f69" ..
		"OBmvXYt1uYa5vgdq32erdt8btXu5s+uIr28DDwH3Je+3ba5AD8IQ378tQRixAIQvYBHwFWBl+PIa" ..
		"iQj4HMFSDxLro2I3dhJ8tpv3wuf4u53dW9uFPe+1C9DYhfANogvgO7mO+XQB0ufbc/yN7eI66l2R" ..
		"7cAWYBbYCvwG2AzcCtwObAJuAzab2dY5BEFiMCIBMDNzd38ssAY4KlSEhm67GCK/B24KorAJuAb4" ..
		"rpndLzEYfRegYWZtd38csA5YHNS7qXoq+q1eXZzdzByv/QVwJbAW2Ghmv0rqaBNwM2tLAIYjAk0z" ..
		"a7n7ocDlwMFyAmLIwpCKQr2x+TWwETgf+Hp0BtEVmFlLAjA8ETgcuAJ4tERAjFgU2vxhYvbnwFeB" ..
		"L5jZD2LXFWhMixCMbBjQ3WfMbNbdVwEXAI8YdRmEmEMMHgIuA842s3WJI2DSuwYjDb5EBF5INToQ" ..
		"x3AlAmJcYtCq5Q6+DrzfzL6Z5AgmNlk48sBLROD1wNnhC5AIiHFTr4dfAt5rZv+ddmMlAIMVgXcA" ..
		"76YaGZhRHRSZCcEW4EPAB83s7tAt8ElyA2NrdZPE4AeAN4Ubr+FBkQtpo3QzcIaZfXnS3MA4BcCo" ..
		"hl3a7n4OcJqcgMgwR9BOGqbPAW8zszsnRQTG2u+uicAngNdJBESGxKnMzeAGXm9mGyZhpGDsibea" ..
		"CFwIvEgiIDLvFrSAfzOzd4U63ChVBLLIvMfkCrAv1WzBZysnIDJ2A3Gx0wXAG8zs9lK7BNkMvSXr" ..
		"Bg6mmi34ZImAKCA38GPgxWb2wxJFIJupuCH4m2Z2G3AK1TTNZhABIXJrOJuhS3AYsN7dV4RRraYE" ..
		"oHcRaAURuCmIwG3hRrdV50SGxHzAgcAad39FqMPF5K+ynH2XTBR6RsgJHIgWD4m88wKxbp5mZp+M" ..
		"dVgC0L8ILAUupVo8ZGjKsMhXBGJMvdbMPl1CTiDbFjUE/4yZXQW8ns42WNrOSeQaS3GLs3Pd/dUl" ..
		"dAeyttRBBJpm9nngjXT2FJQIiJwddTuIwF/HOqwuwGC6A28BzkTDgyLzKhseHwCWm9k1uXYHiulP" ..
		"J4uHzgLejGYLivxzAg3gFmCZmd0WN8qVAPQmADu2anL3zwCvkgiIzIlO9TrgeOBBMltOXMywWrhp" ..
		"7TBt+HVUe7nNBBEQIkfiZKHnAGeG9QJ5zb0prnNVOQGARwYROEFOQGSeD4jbjv2tmZ2XUz6gyDH1" ..
		"ZN3A3sDFwHEoMSjyFgEH7gWONrObc1lBWOTMuhD8DTO7D3gJcANaNyAyrrLhcV/gY+6+ELDEzUoA" ..
		"ehSBppndTbWHwK/QugGRL43QVT2JakORVg7xV/y02mR48Giqvd33QesGRP5dgSXAzwib4cgB9O4E" ..
		"WmGi0PeAv6A6ProhJyAy7QrEjW/eGUa2bNwFmgxp7cwWXEE1OqDFQyJXYq7qODP79jgTghNjk0Pw" ..
		"LzCzy4GX09m1ResGRI5OoAm8z933CA2YSQD6F4HtwQlcCPwzSgqKPGkEF7AU+JtxThCaSHucJAbf" ..
		"B/wLmigk8iNuLnoTcCTVAaWMeprwRGbKk63F3gZ8hM7WTULk5ALaVHsKvjwE/sjjcWITZLXzBj4L" ..
		"vEJOQGTqAm4AjgEekgMYnAvwSgd2LB66SE5AZOgCHFgMrDIzH/XmIRM9WSaKALAdeBlwJZ0VWkJk" ..
		"YVaDC3ht8ru6AAPuDsTFQwcBG0K/a3sQAw0TFqbrSb21CRKB7cAxZrZplPMCpqI/nCweusPdV1NN" ..
		"GT5UsTQRfeh4Qo8Vfh0LqeavbBrltUzVLLlkePDpwLuY7uXDNg/LGVvb9pjL6cnP+wCHAI8F9khe" ..
		"1wr/3yhUABpUawOONLP7RrV92NRNky35JFex4zt8NPA44E+BFcBK4IBECBoF1u0oAi82swtGtWmI" ..
		"TWkF0krBgrtzXb7PxwEvAP6e6mTpKAQlObzZUN7zzOylEgAh5hZwS7onHkXB3R8B/CPwdqoVdyWJ" ..
		"QHQAvwIWm9nvRtENUEsoSnQBbmZtM2uFBK+FNSBbzOws4Fjgajq7RJUw0hPnBDyealLQSOJTAiAm" ..
		"RRBmEyG4EVgGfJTOUG8JIhC7N8eOyqFLAMQkCkHDzLaa2enAWyjnXMkY8M8NeaqWBECI3ReCtFvw" ..
		"/pAXKGGXqCgARwIHhanBJgEQonc3MGNmH6daFZr7ztFxzsXeVIeJDD1GJQBi0mmFBTZvB64n/01i" ..
		"YtmOkAAIMQAnQDVU+CDwBqo592ScD4iW/9nB/s9KAIToPyfQNLNvAf+ReT4gCsCfAAuGnQeQAIhp" ..
		"IQbS+4DfZlz3Y7DvR2d6sxyAEP26AKrj5X8OnB8CbTZTAXBgf+Dpw45TCYCYNhtgwHl0Fg1lWczw" ..
		"+Eg5ACEGRzskBa8Gbss4FxAF4PESACEG1w3wkAzcBqyLopCxABwqARBi8H1sgKsyjoFYxr0lAEIM" ..
		"uBsQHm/KPA8wkviUAIhpI9rre6hOkk6fy409h91NkQCIaWUzcHvmArBQDkCI4bCdcB5fxsxIAIQY" ..
		"ILUttnJfHqwcgBADTQB05tUvBP4o8+JqQxAhBm0CwuNjgQNrz0kAhJgS9qc6ZCRnAdguARBiOHX+" ..
		"EPLfHGTrsAVKAiCmLg0QHp8bHnOeCiwBEGJgUVUdtBG3CDuhgBj4v2F/wIyqhZgizN0BDgeeGVra" ..
		"HAUglunHygEIMUABCPMAXhIav9y3Bfu1BECIwdj/BtB29/2Alw67bz0AAdhGNV05zQlIAITos/V/" ..
		"C9VGG7muBIyu5A6qFYsSACH6bf1D8u9w4HQ6J/HmzB3AA0G5JABC9Bj8llj9DwF7ZG7/owPYFLcz" ..
		"Vw5AiN5phtb/XcDx5L8JSBSm60chVBIAMcmt/0w4H/BlwBkFWH+nc37h92qOQAIgxHxtf9j8c9bd" ..
		"XwN8KgSSZWz9U34C/Cz0/yUAQuxG8DfDycAtdz8DOBdYVEjwx9V/3zGzB4fd/wfNBBQT0uKHxiwG" ..
		"/v7AmcArC2v56zsWmwRAiO4Bv8PBmlkrtp7u/pfAu4GnhueapVxWKOv9wMZR9P8lAN0rV2NU6jvg" ..
		"ymMZlql+H32OFm8+77Pj92RcPAb9nsBq4DRgefJ/zYK+w3Yo73Vm9tOwcEkCMHIPNoKbLvoW6YVU" ..
		"J+ceQbWqbzXwtFqr2Sz08tYk5Z+VAIy+cr0ROJJqLXY8qdXpDCFZrfWq/3836xb/32v33Wutt9U+" ..
		"I/25nby+lbx+Qez/Jq9p18qetriW/B+1cnTrk1ryfqTWeyevb3S5P93uW7uLU/DaczNU+/c1w+97" ..
		"AQcBf0x1hDa1+1Ni4Kf2/6JR2f/SbO5QbX+YdXUI1fzrBborxQROOxGdUomTky4ysxfF+jiKD5YD" ..
		"6LRobeCUcE+2FmwhJ7JnNofTsAn5nuK1fH7UDbME4OF2a2ViOyUAYlR1rwH8FLh0lPYfNBEobhPV" ..
		"dveDgaW6L2IM3RiAc+Lkn2Gu/pMAzH0PlgL78ocJLyGG3frfBZw36tZfAvBwBT6RubPhQgyr7hnw" ..
		"eTPbPOrWf6TJhoztv7v73sCPqIaXStgsQkxOw7MFeBZwC9WuRXIAY7j+P1PwizHYfwPONrOfAY1x" ..
		"TEJTZa84dRz9LzH1ff87gPeHtQ1j6XpOtQCElWN70Zk/rqE/Mcq+/wfM7K5xtf5TLQDJWuvnAYeS" ..
		"54IaMZmtf5Pq0I9z4nbl4+4DTzMnhfvQ0q0QI2j545qFt5rZ0Hf9lQB0b/3jGXELgOdLDMUIW/8Z" ..
		"4DwzWxOG/caad7IpFYC4U+xS4FvTfC/ESIO/AdwKLCEc/DnO1n+aW70Y7KvDz7L/YtjWP/57g5nd" ..
		"TZX4G/uks6kTgDDk0nL3Pahm/8n+i2ETdyc6x8wuDtuVZ9Ho2BQKQFz7vwT4NloRKUYT/D+gOpjk" ..
		"AR6+rZkcwJiu+eQQ/LL/YpjWvwHcC7zGzO7Pod8/1QIQDotoAn8+rS5IjCz4W1TJv5eb2fU5ZP2n" ..
		"WgCSHX+PAJ6RKLQQw7D+M8C/5tbvn2YHEK93dfhyNPdfDIPZUL8+aGbvCY6zlXNATI0qh1GAY1VH" ..
		"xZCD/8Nm9k8h+Ns59funUgDi2n/gEOA54Wkt/hHDCP5Pmtkb4zz/XIN/2hxADPblwKNQ9l8MJ/g/" ..
		"bWanheD3nIN/2gQg9vdPUV0VgzSXSfB/1Mz+Lq7vzz34p0YAksk/BwHHTaH4ieE1KnEb+bPM7PQ4" ..
		"0lRC8E9TEMTrPB7t/CsGQzzNZytwupm9tRTbnzIt02DjF7Ki9rsQvQZ/k2pl3yvN7Mrcs/1TKwDJ" ..
		"2v/HUJ38g1p/0Ufgx+PINgCvMrNfxuXlJVvjabD/x6Kdf0XvDnI2BH4beCdwUunBP01dAKh2/nUJ" ..
		"gOjR7s8A1wFvMrON7m4huVz0cPJEC0Bi//ehGv+flNNkxfCJw8ZNqsM7zgL+PTm/r8UE5JIm3QHE" ..
		"zT6fBzwB7fwr5h/40SVeALzHzDaFRqVZeqs/TQIQFXoVna2/5ADEfAJ/I/BeM1sbAn8GaE1S8E+0" ..
		"ACTHfqdbf6n1F/UGIu7THwP/WuADwJfCuZFxYs/sJN6ASXYA8bilZwFPQ2v/xcODPvbvoyP8FnAO" ..
		"cL6ZbZ9Euz9tAhBPXDk1/DyL9v9T0D886O8ELgG+AHwzTuKJgT/pwT/RAhC2/lpItfkHav2nJtDT" ..
		"gI+jPunoz++By4GLgUvNbHPSbYyz+aZmpehECkBi3Y4CFlNW9l+7FM0/0OtdvkaXn2eBW4BNwHpg" ..
		"nZn9shb0bmZTFfjT0AWAaurvTGH2X06ldx4C7qOao/994Ifh8SYzuzcJ+igQUxn00yAA7TBss6rA" ..
		"oLoR+G0o8/bEvTSSf6nN9aRFtF0ISTv5m/R1jfC3VnttfbKLdfndkufbXcphc7gvqz16l5bda+/R" ..
		"CvdkNnzWb6lO2d0cgv+G0Npvqe++G7L5DaqhvLhj79QzccNiydr/w0KFmCmgCxDLdz9wpJn9tJ6B" ..
		"Dq1Wt1xHTFxZ+vPOXtvlnu3W6+t/u6vXdXvNfD6z/prdWWkXrL1FwSttlZ4cQH8Wuh1a/3jwR+6T" ..
		"f+JY9DdD8P/BHPNdVeD0/3e3svcTHPP5226v6fXvaqLQ6OIgPPytWvgpFYBW0v8vjfU1ERM7FwUF" ..
		"+QBay0my/xZmbz2Bzs6/JVxjk2pnmcsTRyCEBKDH61kK7E8ZW3/FVuwaM/tRnMKsqikkAD2YgPB4" ..
		"Yu33ErgocQNCSAB6sP9td38k5Qz/eQj4B4HLZP+FBKCPfnTIEC8HDizE/keHci0g+y8kAP0EU8gQ" ..
		"ryyoJY0CsD4MW8n+CwlALyRbf60oqC/dpJrZdqHsv5AA9N7/j8G+BHgKZSz+idn/74Tsf0P2X0gA" ..
		"+uNUOnPGS+GiZHGKEBKA3Wz9486/i4IAlHBdMfu/FfhGyF2o9RcSgD6uYSnwRMrY9z8m/26kWrKa" ..
		"PieEBKAHTg7XU0IgxTKuM7NtYeWfBEBIAHaXYP8XUJ38C2UscY5CdbGqoJAA9N7/j9n/I4HDKSP7" ..
		"HycoXQ9cG3MYqopCAtCDAQiPL6Kz9r8EAQD4Wgh8Zf+FBKCH1t/Czr8zof9fyvU0g1CtU/UTEoD+" ..
		"W/+SDv6I9j9uVqmda4QEoM+ynwgsooxx9FjGtWb2UJLDEEICsJu0gv1fWXMEudt/p7P2XwgJQI/9" ..
		"fwcOBo4uRACi/b+Z6pAK0Ow/IQHouSUFWAbsSbVPfClr/y+J9l+Tf4QEoL++9PMLsv/xXm9QtRMS" ..
		"gP7sf9vdDwCOKeQ64gSlXwBXyf4LCUD/ZV4GHEBZa/8vM7Pfyf4LCUD/fekTC2pJ432+VFVOSAD6" ..
		"t/+PAk4qpP8fJyjdBWyU/RcSgN5pJq3/4ylj7X8M9o1mdvd8DtMUQgKwc/v/fB5+HHXORIdyRcHd" ..
		"LiEByML+t9x9P+CEEFi5T6WN9v9eYG1NxISQAPRQ1qMT+1/K0t/rzexWHfwhJAD9sywEfkmB9NXw" ..
		"qMU/QgLQh/1fCJxSUNnjuX9ra45ACAlAD+VcAhxGGWv/dxz8Adws+y8kAP2zusCW9Osh8JX9FxKA" ..
		"Puz/Ijqz/0qY/NMEttGZ/afsv5AA9EAM9sXAMwsRgOhQrg7n/sn+CwlAnwJwErAHZez8G1kTHpX9" ..
		"FxKAPlvTlQXd15j9v6x2DUJIAHaj/98wM3f3ZwLPLaQ1jdn/6wDZfyEBGED5TgYWUNax3+tC4Mv+" ..
		"CwlAn/b/hMLu6WzS/1frLyQAPdj/uPb/CcBRhdj/uD7hOuB/ZP+FBKD/sh0D7F9ISxrH+i8Ka/41" ..
		"+UdIAPrk1EKsdDr5Z31NEISQAOym/W+5+2PoDP+VsPYf4H+pzv6TAAgJQK/lcnejmvxzAGWs/Y/B" ..
		"vt7MtmjnXyEB6IMQPCsLsf/pvbxE1UpIAPq3//sAx+YuVIlAGfAT4OqCREtIALIt01HAkyhj7X8M" ..
		"9kvNbJvsv5AA9OH+w+PK8HMJs/9igvIyVSkhAejP/s+6+wydtf+lnPt3a7T/ZtZS1RISgN7L8xzg" ..
		"GZS19de6eO6fqpWQAPRn/5dTLf4pIZEWA/58VSchAeizNXX3BVSr/1JByJV2Yv+/kzwnhARgN/v/" ..
		"jZA5P5TO4p9SJv+sNbPfJ9cghASgx7KsAhZRLanNXQBi+S4pRLCEyFYAWu7eoLP4p5Rjv38BXCX7" ..
		"LyQAg7X/pWz9dXnM/sv+CwlAf1Z6GbAXZc39/5qqkZAA9G0C3IAVwVrn3pJG+383yv4LCUBfkR+3" ..
		"zdoXOC64gVLm/l9pZncq+y8kAP2X4ThgP8pY+x/Ld2ntdyEkAD1Sytr/aP/vBdYlzwkhAdjtprRa" ..
		"+/8oOot/Stj5F+DbZvbLYP/V/xcSgB76/zHYjwWeXIj9j6zJ0EUJUZQDiNZ5VSFWOu78+wCwoZAu" ..
		"ixD5CUBy8MeewOrYIyhAAACuBW7RwR9CAtD/Zz8PeCJlrP2PArAhbPoh+y8kAH1ySkFWOp77t0FV" ..
		"R0gA+rP/LXd/BNXmH7nbf6c68ceAm4FrQFt/CQlAr8RgXwwclrEAOJ1lyQuDS/lYEC9t/SWKZ2bM" ..
		"ArAiBFaLvMb/PZRpJvzbBnwZ+LiZfTc6GFUfIQHojXZY/JPb1l/1wN8KfBH4qJldn3RfNPNPTAQj" ..
		"D7w4c87dnwbcQLX5p49ZBDzY++hCtgBfAT5iZtfFcod+v4b9hBxAn3mHNtXOPwvGbP/TwG8C9wD/" ..
		"BXzCzG5U4AsJwOBpJSf/kkng3w58Cvicmd0aAr8JuAJfSAAGZ//NzNzdnwosCU+PsvVv05nOGwP/" ..
		"08DZZnZXLfCV5BMSgAHTpBpWWwbsM0L7nwY+wM+Bc4D/NLM7Q+DPAC0FvpAADDcQoZP9H9XnxfkO" ..
		"NwCfAL5oZr9LWvy2mc2qOggxRPsfHvd393u8ou3DYdbdW8nv33f3V4eFR7E8M7FMQsgBDJ+Gu7eD" ..
		"/d83tM6DnonYohpOjFZ/I/Bh4KvR2idWXy2+kACM8sNCAvCkEKTtAQd+Iwn8K0Lgfy1m8WX1hRi/" ..
		"/d/L3X8SbHmrT5vfDlY/7UasdfeT089196asvhDjFYBmeFweArbdZ+Bvrz23xt2Xd/tMIUQmXQDg" ..
		"BcH+z/bw2d0W6FwAfMrMvpE4jYaZaThPiMzs/x7uflMP9r/e4j/g7p9192fXrb7uthD5CUAjPB7f" ..
		"pc8+nz5+5B53/7C7L07fO76/ECLPLkBMwC2nMxNwZhdWP52nvxn4LHCumd2Siorm6QtRQBfA3ReF" ..
		"yTg7s/+tWot/p7uf4e4HJe/VVIsvRHn2/1lJP77dJfBTUbjF3d/h7gfWAl9DeUIUJgAz4fHNIbi3" ..
		"72S67iZ3/wd3f7QCX4jJsf/m7huSoK8nAq92979y9wUKfCEmz/4/yd1/0yXwr3D3F0aXEB2DAl+I" ..
		"ybL/r6zZ/gvdfVX9tQp8ISbMAYR/60Pf/1x3X1J7jSbvCDHBIrC3u7/T3Y+oCYMCX4hpdAS6E0JM" ..
		"V+Br8o4QQgghhBBCCCGEEEIIIYQQQgghhBBCCCGEEEIIIYQQQgjRD/8PQlm6rewCdKAAAAAASUVO" ..
		"RK5CYII="

	-- 순수 Lua base64 디코더 (crypt.base64decode 유무와 무관하게 100% 동작)
	local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local B64_LOOKUP = {}
	for i = 1, #B64_CHARS do
		B64_LOOKUP[B64_CHARS:sub(i, i)] = i - 1
	end

	local function b64decode(data)
		if type(data) ~= "string" then
			return nil
		end
		local out, buf, bits = {}, 0, 0
		for i = 1, #data do
			local ch = data:sub(i, i)
			if ch == "=" then
				break
			end
			local v = B64_LOOKUP[ch]
			if v then
				buf = buf * 64 + v
				bits = bits + 6
				if bits >= 8 then
					bits = bits - 8
					local scale = 2 ^ bits
					out[#out + 1] = string.char(math.floor(buf / scale))
					buf = buf % scale
				end
			end
		end
		return table.concat(out)
	end

	-- PNG 바이트를 실행기 저장소에 쓰고 getcustomasset URI 를 얻습니다. 하나라도 막히면 nil, 이유.
	local function loadLogoAsset()
		local getAsset = getcustomasset or getsynasset
		if type(writefile) ~= "function" or type(getAsset) ~= "function" then
			return nil, "this executor has no writefile/getcustomasset"
		end
		local bytes = b64decode(LOGO_PNG_B64)
		if type(bytes) ~= "string" or #bytes < 8 or bytes:sub(1, 8) ~= PNG_MAGIC then
			return nil, "logo decode failed"
		end
		-- isfile 이 없거나 미지원이면 무조건 writefile (같은 바이트로 덮어써 늘 최신 로고를 씁니다)
		local exists = false
		if type(isfile) == "function" then
			local okCheck, result = pcall(isfile, LOGO_FILE)
			exists = okCheck and result == true
		end
		if not exists then
			local okWrite = pcall(writefile, LOGO_FILE, bytes)
			if not okWrite then
				-- 덮어쓰기를 막는 실행기도 있어, 이미 같은 파일이 있으면 그걸 그대로 씁니다
				local okNow, nowExists = pcall(isfile, LOGO_FILE)
				if not (okNow and nowExists == true) then
					return nil, "writefile failed"
				end
			end
		end
		local okAsset, uri = pcall(getAsset, LOGO_FILE)
		if not okAsset or type(uri) ~= "string" or uri == "" then
			return nil, "getcustomasset failed"
		end
		return uri
	end

	-- 상태: idle -> showing -> finished (또는 환경 미지원이면 skipped)
	local state = "idle"
	local logoMode = nil          -- "image" | "text"
	local logoReason = nil
	local gui, screen, group, ringGroup = nil, nil, nil, nil
	local logoImage = nil
	local ring, ringStroke, orbitDot = nil, nil, nil
	local progressText, progressTrack, progressFill = nil, nil, nil
	local decor = {}              -- 자체 투명도로 나타나는 장식(링·점·진행 바)
	local isCanvas = false
	local enterTween = nil
	local spinConn = nil
	local startedAt = 0
	local progress = 0          -- 마지막으로 요청된 단계 퍼센트 (GetProgress 용)
	local progressStatus = "Loading..."
	-- v2.3.7 (30% 정체 · 주작 티 제거): 단계가 바뀌면 숫자는 그 단계 값으로 바로 올라가고(그 사이 바가 0.18s 로 따라감),
	-- 단계 사이의 긴 대기(레이필드 다운로드 등) 동안에는 랜덤 간격(0.18~0.52s) · 랜덤 보폭(1~6%)으로 점프합니다.
	-- 1%씩 일정하게 차오르는 게 아니라 실제 네트워크/모듈 로딩처럼 불규칙하게 올라가서 멈춰 보이지 않습니다.
	local displayPct = 0
	local targetPct, ceilPct = 0, 0
	local crawlWait = 0         -- 다음 랜덤 점프까지 남은 시간
	local logoScale = nil       -- LogoGroup UIScale (등장 스케일 · 100% 팝)
	local halo, haloStroke = nil, nil
	local haloPhase, haloVis, haloVisTarget = 0, 0, 0
	local TweenServiceRef = nil
	local sleepRef = nil

	local function tween(inst, seconds, props, style, direction, delay)
		if not inst or not TweenServiceRef then
			return nil
		end
		local anim = nil
		pcall(function()
			local info = TweenInfo.new(
				seconds,
				style or Enum.EasingStyle.Quint,
				direction or Enum.EasingDirection.Out,
				0,
				false,
				delay or 0
			)
			anim = TweenServiceRef:Create(inst, info, props)
			anim:Play()
		end)
		return anim
	end

	-- 짧은 대기. 실행기마다 task.wait / wait / sleep 이 달라서 있는 것부터 쓰고, 아무것도 없으면
	-- os.clock 이 멈춰 있어도 영원히 돌지 않도록 횟수를 제한한 바쁜 대기로 마무리합니다.
	local function sleep(seconds)
		local sec = tonumber(seconds) or 0
		if sec <= 0 then
			return
		end
		if type(sleepRef) == "function" then
			if pcall(sleepRef, sec) then
				return
			end
		end
		if type(task) == "table" and type(task.wait) == "function" then
			if pcall(task.wait, sec) then
				return
			end
		end
		if type(wait) == "function" then
			if pcall(wait, sec) then
				return
			end
		end
		local t0 = os.clock()
		local guard = 0
		while os.clock() - t0 < sec and guard < 200000 do
			guard = guard + 1
		end
	end

	local function decorEntry(inst)
		for _, entry in ipairs(decor) do
			if entry.inst == inst then
				return entry
			end
		end
		return nil
	end

	-- LogoGroup 전체의 투명도. CanvasGroup 이면 GroupTransparency 한 번, 폴백 Frame 이면 자식마다 걸어줍니다.
	-- 로고 ImageLabel 과 링·진행 바는 각자 투명도로 움직이므로 여기서는 건너뜁니다.
	local function fadeGroup(seconds, toAlpha, style, direction)
		if isCanvas then
			return tween(group, seconds, { GroupTransparency = toAlpha }, style, direction)
		end
		local list = nil
		pcall(function()
			list = group:GetChildren()
		end)
		for _, child in ipairs(list or {}) do
			if child ~= logoImage and not decorEntry(child) then
				local kind = "frame"
				pcall(function()
					if child:IsA("TextLabel") then
						kind = "text"
					elseif child:IsA("ImageLabel") then
						kind = "image"
					end
				end)
				if kind == "text" then
					tween(child, seconds, { TextTransparency = toAlpha }, style, direction)
				elseif kind == "image" then
					tween(child, seconds, { ImageTransparency = toAlpha }, style, direction)
				else
					tween(child, seconds, { BackgroundTransparency = toAlpha }, style, direction)
				end
			end
		end
		return nil
	end

	local function fadeDecor(seconds, toAlpha, style, direction, which)
		for _, entry in ipairs(decor) do
			if which == nil or (entry.tag or "logo") == which then
				tween(entry.inst, seconds, { [entry.prop] = toAlpha or entry.on }, style, direction)
			end
		end
	end

	local function renderProgress()
		if progressText then
			progressText.Text = string.format("%s %d%%", progressStatus, math.floor(displayPct + 0.5))
		end
	end

	-- 진행 바를 화면 퍼센트에 맞춥니다. 숫자가 랜덤으로 점프하면 바는 BAR_EASE(0.18s) Quad Out 으로
	-- 미끄러지듯 따라가고, TweenService 가 없는 실행기에서는 그 자리에서 바로 넣습니다.
	local function paintBar(seconds)
		if not progressFill then
			return
		end
		local alpha = displayPct / 100
		if alpha < 0 then alpha = 0 end
		if alpha > 1 then alpha = 1 end
		if TweenServiceRef then
			tween(progressFill, seconds or BAR_EASE, { Size = UDim2.new(alpha, 0, 1, 0) },
				Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		else
			progressFill.Size = UDim2.new(alpha, 0, 1, 0)
		end
	end

	-- v2.3.7 (30% 정체 · 주작 티 제거): 단계 사이의 화면 퍼센트는 랜덤 점프로 올라갑니다.
	--   - 다음 점프까지의 간격은 매번 다릅니다 (CRAWL_MIN_WAIT ~ CRAWL_MAX_WAIT 초)
	--   - 한 번에 오르는 폭도 매번 다릅니다 (CRAWL_MIN_STEP ~ CRAWL_MAX_STEP %)
	--   - ceilPct 를 넘지 않습니다 (이 단계에서 기어올라갈 상한)
	--   1%씩 일정하게 차오르면 주작 티가 나므로, 실제 네트워크/모듈 로딩처럼 불규칙하게 올립니다.
	local function rollCrawlWait()
		crawlWait = CRAWL_MIN_WAIT + math.random() * (CRAWL_MAX_WAIT - CRAWL_MIN_WAIT)
	end

	local function stepProgress(delta)
		if displayPct >= ceilPct then
			return
		end
		crawlWait = crawlWait - delta
		if crawlWait > 0 then
			return
		end
		local step = math.random(CRAWL_MIN_STEP, CRAWL_MAX_STEP)
		displayPct = displayPct + step
		if displayPct > ceilPct then
			displayPct = ceilPct
		end
		renderProgress()
		paintBar(BAR_EASE)
		rollCrawlWait()
	end

	-- v2.3.7 모션: 은은한 화이트 헤일로. 링과 같은 중심에서 1.0x -> 1.22x 로 퍼지며 투명도가 0.65 -> 1.0 으로 사라집니다.
	-- 등장/퇴장 때는 다른 장식과 같은 0.40s / EXIT 곡선으로 함께 나타나고 함께 사라집니다 (haloVis 0 -> 1 -> 0).
	local function stepHalo(delta)
		if not halo then
			return
		end
		if haloVis < haloVisTarget then
			haloVis = haloVis + delta / 0.40
			if haloVis > haloVisTarget then haloVis = haloVisTarget end
		elseif haloVis > haloVisTarget then
			haloVis = haloVis - delta / RING_OUT
			if haloVis < haloVisTarget then haloVis = haloVisTarget end
		end
		haloPhase = (haloPhase + delta) % HALO_PERIOD
		local t = haloPhase / HALO_PERIOD
		local eased = t * t * (3 - 2 * t)          -- 천천히 퍼지고 천천히 사라지는 부드러운 곡선
		local scale = 1 + (HALO_MAX - 1) * eased
		local alpha = HALO_T0 + (1 - HALO_T0) * eased
		local visible = 1 - (1 - alpha) * haloVis  -- haloVis 0 이면 완전 투명
		pcall(function()
			halo.Size = UDim2.fromOffset(HALO_BASE * scale, HALO_BASE * scale)
			if haloStroke then
				haloStroke.Transparency = visible
			end
		end)
	end

	-- 로딩 링을 P 주변에서 부드럽게 회전시킵니다.
	-- v2.3.6 실기 수정: 실제 로블록스에서 game:GetService("RunService") 는 Instance(userdata) 라서
	--   type(runService) == "table" 검사에 걸려 바로 리턴해 버렸습니다(링이 안 돈 원인).
	--   type 검사를 없애고, RenderStepped → Stepped → Heartbeat 순서로 먼저 연결되는 신호를 씁니다.
	local SPIN_SIGNALS = { "RenderStepped", "Stepped", "Heartbeat" }
	local function startSpin()
		if spinConn then
			return nil
		end
		local okService, runService = pcall(function()
			return game:GetService("RunService")
		end)
		if not okService or runService == nil then
			return nil
		end

		local step = function(dt)
			local delta = tonumber(dt) or 0.016
			if delta <= 0 then
				delta = 0.016
			end
			-- 렉으로 한 프레임이 길어져도 숫자가 한 번에 확 튀지 않게 막습니다
			if delta > 0.1 then
				delta = 0.1
			end
			if ring then
				pcall(function()
					ring.Rotation = (ring.Rotation + delta * SPIN_SPEED) % 360
				end)
			end
			-- 같은 프레임 루프에서 진행률 랜덤 점프와 헤일로 펄스를 함께 돌립니다 (연결은 하나)
			pcall(stepProgress, delta)
			pcall(stepHalo, delta)
		end

		for _, signalName in ipairs(SPIN_SIGNALS) do
			local okConnect, conn = pcall(function()
				local signal = runService[signalName]
				if signal == nil then
					return nil
				end
				local connect = signal.Connect
				if type(connect) ~= "function" then
					return nil
				end
				return signal:Connect(step)
			end)
			if okConnect and conn ~= nil then
				spinConn = conn
				return conn
			end
		end
		return nil
	end

	local function stopSpin()
		if spinConn then
			pcall(function()
				spinConn:Disconnect()
			end)
			spinConn = nil
		end
	end

	local function build()
		gui = Instance.new("ScreenGui")
		gui.Name = "PickleHubSplash"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 2147483000
		pcall(function()
			gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		end)

		-- 기존 Compat 의 안전한 부모 폴백: gethui() -> CoreGui -> PlayerGui
		local attached = false
		if type(Compat) == "table" and type(Compat.attachScreenGui) == "function" then
			attached = Compat.attachScreenGui(gui) and true or false
		end
		if not attached then
			error("could not attach the splash screen", 0)
		end

		-- 1) 풀스크린 초록 화면 (위 #1FD18B -> 아래 #17B978)
		screen = Instance.new("Frame")
		screen.Name = "GreenScreen"
		screen.Size = UDim2.new(1, 0, 1, 0)
		screen.Position = UDim2.new(0, 0, 0, 0)
		screen.BackgroundColor3 = BRAND_GREEN
		screen.BackgroundTransparency = 1
		screen.BorderSizePixel = 0
		screen.ZIndex = 1
		screen.Parent = gui

		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(BRAND_GREEN, BRAND_GREEN_DEEP)
		gradient.Rotation = 90
		gradient.Parent = screen

		-- 2) 로고 덩어리 (가능하면 CanvasGroup, 실행기가 못 만들면 Frame 으로 폴백)
		group, isCanvas = nil, false
		local okCanvas, canvasOrErr = pcall(function()
			return Instance.new("CanvasGroup")
		end)
		if okCanvas and canvasOrErr then
			local okProp = pcall(function()
				canvasOrErr.GroupTransparency = 1
			end)
			if okProp then
				group, isCanvas = canvasOrErr, true
			end
		end
		if not group then
			group = Instance.new("Frame")
		end

		group.Name = "LogoGroup"
		group.AnchorPoint = Vector2.new(0.5, 0.5)
		group.Size = UDim2.fromOffset(BOX_W, BOX_H)
		group.Position = UDim2.new(0.5, 0, 0.5, REST_Y) -- P와 진행 영역은 중앙에 고정
		group.BackgroundTransparency = 1
		group.BorderSizePixel = 0
		group.ClipsDescendants = false
		group.ZIndex = 3 -- P·워드마크·진행 UI 는 링/헤일로보다 위에 표시
		group.Parent = gui

		-- 링은 P와 분리된 형제 그룹으로만 이동합니다.
		ringGroup = Instance.new("Frame")
		ringGroup.Name = "RingGroup"
		ringGroup.AnchorPoint = Vector2.new(0.5, 0.5)
		ringGroup.Size = UDim2.fromOffset(BOX_W, BOX_H)
		ringGroup.Position = UDim2.new(0.5, 0, 0.5, REST_Y - OFFSCREEN)
		ringGroup.BackgroundTransparency = 1
		ringGroup.BorderSizePixel = 0
		ringGroup.ClipsDescendants = false
		ringGroup.ZIndex = 2
		ringGroup.Parent = gui


		-- 2-0) 등장 스케일 · 100% 팝용 UIScale. 실행기가 UIScale 을 못 만들면 조용히 건너뜁니다 (pcall).
		logoScale = nil
		pcall(function()
			local scale = Instance.new("UIScale")
			scale.Name = "LogoScale"
			scale.Scale = ENTER_SCALE
			scale.Parent = group
			logoScale = scale
		end)

		decor = {}

		-- 2-a) 로딩 링: RingGroup 이 위에서 내려오며 P 주변을 도는 흰색 궤도
		ring = Instance.new("Frame")
		ring.Name = "LoadingRing"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.new(0.5, 0, 0, RING_Y)
		ring.Size = UDim2.fromOffset(RING_SIZE, RING_SIZE)
		ring.BackgroundTransparency = 1
		ring.BorderSizePixel = 0
		ring.Rotation = 0
		ring.ZIndex = 2
		ring.Parent = ringGroup
		pcall(function()
			local ringCorner = Instance.new("UICorner")
			ringCorner.CornerRadius = UDim.new(1, 0)
			ringCorner.Parent = ring
		end)
		pcall(function()
			ringStroke = Instance.new("UIStroke")
			ringStroke.Name = "OrbitStroke"
			ringStroke.Thickness = 2
			ringStroke.Color = WHITE
			ringStroke.Transparency = 1
			ringStroke.Parent = ring
		end)
		-- v2.3.6 실기 수정: UIGradient 를 투명한 ring Frame 에 달면 화면에 아무것도 안 보입니다.
		-- UIStroke(ringStroke) 에 달면 궤도 선을 따라 밝고 어두운 꼬리가 생깁니다. 실패하면 조용히 건너뜁니다.
		pcall(function()
			local glow = Instance.new("UIGradient")
			glow.Name = "OrbitGlow"
			glow.Color = ColorSequence.new(WHITE, WHITE)
			glow.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.60, 0.25),
				NumberSequenceKeypoint.new(1, 0.95),
			})
			glow.Rotation = 0
			glow.Parent = ringStroke or ring
		end)
		orbitDot = Instance.new("Frame")
		orbitDot.Name = "OrbitDot"
		orbitDot.AnchorPoint = Vector2.new(0.5, 0.5)
		orbitDot.Position = UDim2.new(0.5, 0, 0, 0)
		orbitDot.Size = UDim2.fromOffset(10, 10)
		orbitDot.BackgroundColor3 = WHITE
		orbitDot.BackgroundTransparency = 1
		orbitDot.BorderSizePixel = 0
		orbitDot.ZIndex = 5
		orbitDot.Parent = ring
		pcall(function()
			local dotCorner = Instance.new("UICorner")
			dotCorner.CornerRadius = UDim.new(0.5, 0)
			dotCorner.Parent = orbitDot
		end)
		if ringStroke then
			decor[#decor + 1] = { inst = ringStroke, prop = "Transparency", on = 0.22, tag = "ring" }
		end
		decor[#decor + 1] = { inst = orbitDot, prop = "BackgroundTransparency", on = 0, tag = "ring" }

		-- 2-a-2) 은은한 화이트 헤일로: 링과 같은 중심에서 1.0x -> 1.22x 로 퍼지며 사라지는 얅은 흰색 원.
		-- v2.3.7 모션: 바운딩 박스를 넘지 않도록 기본 지름을 200 으로 잡았습니다 (200 x 1.22 = 244 · 상자 280x344 안).
		--   투명도는 매 프레임 stepHalo 가 칠하므로 decor(트윈) 목록에는 넣지 않습니다.
		halo, haloStroke = nil, nil
		halo = Instance.new("Frame")
		halo.Name = "HaloRing"
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.Position = UDim2.new(0.5, 0, 0, RING_Y) -- LoadingRing 과 정확히 같은 중심
		halo.Size = UDim2.fromOffset(HALO_BASE, HALO_BASE)
		halo.BackgroundTransparency = 1
		halo.BorderSizePixel = 0
		halo.ZIndex = 1
		halo.Parent = ringGroup
		pcall(function()
			local haloCorner = Instance.new("UICorner")
			haloCorner.CornerRadius = UDim.new(1, 0)
			haloCorner.Parent = halo
		end)
		pcall(function()
			haloStroke = Instance.new("UIStroke")
			haloStroke.Name = "HaloStroke"
			haloStroke.Thickness = 1.5
			haloStroke.Color = WHITE
			haloStroke.Transparency = 1 -- 처음에는 보이지 않음 (stepHalo 가 밝힙니다)
			haloStroke.Parent = halo
		end)

		-- 2-b) 실제 P 로고: PNG 바이트 -> writefile -> getcustomasset -> ImageLabel
		local uri, reason = loadLogoAsset()
		if uri then
			logoMode = "image"
			local img = Instance.new("ImageLabel")
			img.Name = "LogoImage"
			-- v2.3.6 실기 수정: 링과 똑같이 중앙 앵커 + 같은 중심 좌표(RING_Y) → 링 정중앙에 정확히 놓입니다.
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.new(0.5, 0, 0, RING_Y)
			img.Size = UDim2.fromOffset(LOGO_SIZE, LOGO_SIZE)
			img.BackgroundTransparency = 1
			img.BorderSizePixel = 0
			img.Image = uri
			img.ImageTransparency = 1
			img.ZIndex = 3
			pcall(function() img.ScaleType = Enum.ScaleType.Fit end)
			img.Parent = group
			logoImage = img

			-- 2-c) 로고 아래 작은 흰색 워드마크 (같은 덩어리로 함께 움직임)
			local sub = Instance.new("TextLabel")
			sub.Name = "SubText"
			sub.AnchorPoint = Vector2.new(0.5, 0)
			sub.Position = UDim2.new(0.5, 0, 0, SUB_Y)
			sub.Size = UDim2.fromOffset(BOX_W, 18)
			sub.BackgroundTransparency = 1
			sub.BorderSizePixel = 0
			sub.Text = "P I C K L E H U B"
			sub.TextColor3 = WHITE
			sub.TextXAlignment = Enum.TextXAlignment.Center
			sub.TextTransparency = 1
			sub.ZIndex = 4
			pcall(function() sub.Font = Enum.Font.GothamMedium end)
			pcall(function() sub.TextSize = 13 end)
			sub.Parent = group
			-- v2.3.6 실기 수정: CanvasGroup 모드에서는 GroupTransparency 가 0 이 되어도 자식 TextTransparency 가
			-- 1 로 남으면 글씨가 안 보입니다. decor 에 넣어 fadeDecor 가 0.15 까지 올려 주게 합니다.
			decor[#decor + 1] = { inst = sub, prop = "TextTransparency", on = 0.15 }
		else
			-- 2-d) 폴백: 이미지를 못 띄우면 억지 도형 대신 깔끔한 PICKLEHUB 타이틀
			logoMode = "text"
			logoReason = reason
			local title = Instance.new("TextLabel")
			title.Name = "FallbackTitle"
			-- 링과 같은 중심(RING_Y) 에 두어 폴백 타이틀도 링 정중앙에 옵니다.
			title.AnchorPoint = Vector2.new(0.5, 0.5)
			title.Position = UDim2.new(0.5, 0, 0, RING_Y)
			-- v2.3.6 실기 수정 2: 예전 BOX_W + 120 은 상자보다 넓어 CanvasGroup 이 글씨 좌우를 잘랐습니다.
			title.Size = UDim2.fromOffset(BOX_W, 64)
			title.BackgroundTransparency = 1
			title.BorderSizePixel = 0
			title.Text = FALLBACK_TEXT
			title.TextColor3 = WHITE
			title.TextXAlignment = Enum.TextXAlignment.Center
			title.TextYAlignment = Enum.TextYAlignment.Center
			title.TextTransparency = 1
			title.ZIndex = 3
			pcall(function() title.Font = Enum.Font.GothamBlack end)
			pcall(function() title.TextSize = 44 end)
			title.Parent = group
			-- v2.3.6 실기 수정: 로고 PNG 가 없을 때 이 타이틀이 유일한 로고이므로 CanvasGroup 모드에서도 보이게 합니다.
			decor[#decor + 1] = { inst = title, prop = "TextTransparency", on = 0 }
		end

		-- 2-e) "Loading... 0%" + 얇은 흰색 진행 바
		progressText = Instance.new("TextLabel")
		progressText.Name = "ProgressText"
		progressText.AnchorPoint = Vector2.new(0.5, 0)
		progressText.Position = UDim2.new(0.5, 0, 0, PROGRESS_Y)
		progressText.Size = UDim2.fromOffset(BOX_W, 20)
		progressText.BackgroundTransparency = 1
		progressText.BorderSizePixel = 0
		progressText.Text = "Loading... 0%"
		progressText.TextColor3 = WHITE
		progressText.TextXAlignment = Enum.TextXAlignment.Center
		progressText.TextTransparency = 1
		progressText.ZIndex = 4
		pcall(function() progressText.Font = Enum.Font.GothamMedium end)
		pcall(function() progressText.TextSize = 14 end)
		progressText.Parent = group
		decor[#decor + 1] = { inst = progressText, prop = "TextTransparency", on = 0.08, tag = "bar" }

		progressTrack = Instance.new("Frame")
		progressTrack.Name = "ProgressTrack"
		progressTrack.AnchorPoint = Vector2.new(0.5, 0)
		progressTrack.Position = UDim2.new(0.5, 0, 0, BAR_Y)
		progressTrack.Size = UDim2.fromOffset(BAR_W, 4)
		progressTrack.BackgroundColor3 = WHITE
		progressTrack.BackgroundTransparency = 1
		progressTrack.BorderSizePixel = 0
		progressTrack.ZIndex = 4
		progressTrack.Parent = group
		pcall(function()
			local trackCorner = Instance.new("UICorner")
			trackCorner.CornerRadius = UDim.new(1, 0)
			trackCorner.Parent = progressTrack
		end)

		progressFill = Instance.new("Frame")
		progressFill.Name = "ProgressFill"
		progressFill.Size = UDim2.new(0, 0, 1, 0)
		progressFill.BackgroundColor3 = WHITE
		progressFill.BackgroundTransparency = 1
		progressFill.BorderSizePixel = 0
		progressFill.ZIndex = 5
		progressFill.Parent = progressTrack
		pcall(function()
			local fillCorner = Instance.new("UICorner")
			fillCorner.CornerRadius = UDim.new(1, 0)
			fillCorner.Parent = progressFill
		end)

		decor[#decor + 1] = { inst = progressTrack, prop = "BackgroundTransparency", on = 0.72, tag = "bar" }
		decor[#decor + 1] = { inst = progressFill, prop = "BackgroundTransparency", on = 0.08, tag = "bar" }

		renderProgress()
	end

	-- 부팅 단계마다 진행률을 갱신합니다. percent 는 0~100 으로 잘립니다.
	-- ceilOptional: 이 단계에서 화면 숫자가 랜덤 점프로 기어올라갈 상한 (없으면 아래 기본값).
	function IntroSplash.SetProgress(percent, statusText, ceilOptional)
		local value = tonumber(percent)
		if value then
			if value < 0 then value = 0 end
			if value > 100 then value = 100 end
			progress = value
			targetPct = value
			-- 기본 상한: 65% 전에는 62 (예: 30% 단계에서 랜덤으로 31, 34, 38, ... 62 까지),
			-- 95% 전에는 92, 그 뒤는 그 값. 화면 숫자는 뒤로 가지 않습니다.
			local ceil = tonumber(ceilOptional)
			if not ceil then
				if value < 65 then
					ceil = 62
				elseif value < 95 then
					ceil = 92
				else
					ceil = value
				end
			end
			if ceil < value then ceil = value end
			if ceil > 100 then ceil = 100 end
			ceilPct = ceil
			-- 새 단계로는 바로 올라갑니다 (그 사이 바가 0.18s 로 따라감). Ready · 100% 도 여기서 100 으로 스냅.
			if value > displayPct then
				displayPct = value
			end
			-- 이 단계에서 첫 랜덤 점프까지의 간격도 매번 다르게
			rollCrawlWait()
		end
		if type(statusText) == "string" and statusText ~= "" then
			progressStatus = statusText
		end
		if value then
			renderProgress()
			paintBar(BAR_EASE)
		end
		return progress
	end

	function IntroSplash.GetProgress()
		return progress
	end

	-- v2.3.6 실기 수정 (65% 에서 멈춤): 허브 로드가 어떤 이유로든 끝나지 않아도 스플래시가 화면을
	-- 영원히 덮지 않도록 Begin() 직후 워치독을 걸어 둡니다.
	-- 어떤 이유로 Finish() 가 늦거나 아예 불리지 않아도 이 시각이 되면 스플래시는 반드시 내려갑니다.
	-- state 가 "showing" 일 때만 동작하고 Finish() 안의 state 가드가 있어 중복 호출은 안전하게 무시됩니다.
	--
	-- v2.3.6 실기 수정 3 (100% 만 뜨고 창이 곧바로 안 보임): Rayfield 다운로드 + CreateWindow(내부 task.wait 1.4s 등)
	-- + 탭 생성에 실제로 7~9초가 걸립니다. 예전 6.5초는 정상 로딩보다 먼저 터져서 스플래시가 100% 를 찍고
	-- 먼저 사라져 버렸습니다. 정상 로딩 중에는 절대 먼저 내려가지 않도록 15초로 올립니다.
	-- (로드가 진짜 멈췄을 때 화면이 초록으로 남지 않게 하는 안전장치 역할은 그대로입니다.)
	local WATCHDOG_SECONDS = 15.0
	local watchdogArmed = false
	local function fireWatchdog()
		if state ~= "showing" then
			return false
		end
		if type(warn) == "function" then
			pcall(warn, "[PickleHub] splash watchdog fired · taking the splash down so the screen never stays green")
		end
		pcall(function()
			IntroSplash.Finish()
		end)
		return true
	end
	local function armWatchdog()
		if watchdogArmed then
			return false
		end
		watchdogArmed = true
		local scheduled = false
		if type(task) == "table" and type(task.delay) == "function" then
			scheduled = pcall(function()
				task.delay(WATCHDOG_SECONDS, fireWatchdog)
			end)
		end
		if not scheduled and type(delay) == "function" then
			scheduled = pcall(function()
				delay(WATCHDOG_SECONDS, fireWatchdog)
			end)
		end
		return scheduled
	end

	function IntroSplash.StartWatchdog()
		return armWatchdog()
	end

	-- 초록 화면 + 로고 덩어리를 띄우고 유지 상태로 둡니다. (허브 로드는 이 뒤에 메인 스레드에서 진행)
	function IntroSplash.Begin()
		if state ~= "idle" then
			return state == "showing"
		end

		local okService, service = pcall(function()
			return game:GetService("TweenService")
		end)
		if not okService or service == nil then
			state = "skipped"
			return false, "TweenService is not available"
		end
		if type(Instance) ~= "table" or type(Instance.new) ~= "function" then
			state = "skipped"
			return false, "Instance is not available"
		end

		TweenServiceRef = service
		if type(Compat) == "table" and type(Compat.sleep) == "function" then
			sleepRef = Compat.sleep
		end

		state = "showing"
		local okBuild = pcall(build)
		if not okBuild then
			state = "skipped"
			stopSpin()
			if gui then
				pcall(function() gui:Destroy() end)
			end
			gui, screen, group, ringGroup = nil, nil, nil, nil
			logoImage = nil
			return false, "splash skipped"
		end

		startedAt = os.clock()

		-- 초록 화면 차오름
		tween(screen, BG_IN, { BackgroundTransparency = 0 },
			Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		-- P는 중앙에 고정. 링 덩어리만 지연 후 위에서 내려옵니다.
		startSpin()
		enterTween = tween(ringGroup, RING_IN, { Position = UDim2.new(0.5, 0, 0.5, REST_Y) },
			Enum.EasingStyle.Quint, Enum.EasingDirection.Out, RING_DELAY)
		-- v2.3.7 모션: 0.86 -> 1.00 으로 살짝 커지며 자리 잡습니다 (UIScale 없는 실행기는 그대로 내려옵니다)
		if logoScale then
			pcall(function()
				logoScale.Scale = ENTER_SCALE
			end)
			tween(logoScale, ENTER, { Scale = 1 },
				Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		end
		-- 헤일로는 다른 장식과 함께 0.40s 동안 나타납니다 (stepHalo 가 매 프레임 그림)
		haloVisTarget = 1
		-- 살짝 페이드인 (CanvasGroup 이면 한 번에, 폴백이면 자식별) — 떨어지는 시간보다 살짝 길게
		-- Sine Out 0.40s 로 잡아 도착 뒤에도 부드럽게 자리를 잡습니다 (뚝 끊기는 느낌 없음)
		fadeGroup(0.40, 0, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		-- 로고 PNG 는 투명(1)에서, 링·진행 바도 각자 투명도로 나타납니다
		if logoImage then
			tween(logoImage, 0.40, { ImageTransparency = 0 },
				Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		end
		fadeDecor(0.40, nil, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		IntroSplash.SetProgress(15, "Loading PickleHub...")

		-- 15초 안에 Finish() 가 안 오면 스플래시를 강제로 내리는 안전장치 (정상 로딩 7~9초보다 넉넉히 뒤)
		armWatchdog()

		return true
	end

	-- 실제 로드가 끝난 직후 호출: 100% 를 잠깐 보여 준 뒤 로고가 아래로 내려가고 초록 화면이 걷힙니다.
	-- 어떤 에러 뒤에 불려도 화면이 초록색으로 멈추지 않도록 절대 예외를 밖으로 던지지 않습니다.
	function IntroSplash.Finish()
		if state ~= "showing" then
			return false
		end
		state = "finished"

		pcall(function()
			-- Ready · 100% 를 0.15s 보여 준다 (이 대기 동안에도 링은 계속 돕니다)
			IntroSplash.SetProgress(100, "Ready ·")
			sleep(0.15)

			local shown = os.clock() - startedAt
			if shown < MIN_SHOW then
				sleep(MIN_SHOW - shown)
			end
			if enterTween and type(enterTween.Cancel) == "function" then
				pcall(function() enterTween:Cancel() end)
			end

			-- v2.3.7 모션: 100% 완료 팝. Ready · 100% 와 함께 1.00 -> 1.06 -> 1.00 으로 짧게 탄성 반응합니다 (0.22s).
			-- 그 뒤에야 아래로 내기 시작해 100% 를 찍자마자 사라지는 느낌을 줄입니다.
			if logoScale then
				pcall(function()
					logoScale.Scale = 1
				end)
				tween(logoScale, POP_TIME, { Scale = POP_SCALE },
					Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				sleep(POP_TIME)
				tween(logoScale, POP_TIME, { Scale = 1 },
					Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				sleep(POP_TIME)
			end
			-- 헤일로는 링 퇴장과 함께 사라집니다 (stepHalo 가 RING_OUT 동안 투명도 1 로)
			haloVisTarget = 0

			-- 진행 영역을 먼저 걷고, P는 고정한 채 링만 계속 회전하며 아래로 퇴장합니다.
			fadeDecor(0.2, 1, Enum.EasingStyle.Sine, Enum.EasingDirection.In, "bar")
			tween(ringGroup, RING_OUT, { Position = UDim2.new(0.5, 0, 0.5, REST_Y + OFFSCREEN) },
				Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			fadeDecor(RING_OUT, 1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, "ring")
			sleep(RING_CLEAR)

			-- 링이 P 영역을 벗어난 뒤 P/워드마크를 페이드아웃합니다.
			fadeGroup(P_OUT, 1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			fadeDecor(P_OUT, 1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, "logo")
			if logoImage then
				tween(logoImage, P_OUT, { ImageTransparency = 1 },
					Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			end
			tween(screen, BG_OUT, { BackgroundTransparency = 1 },
				Enum.EasingStyle.Sine, Enum.EasingDirection.Out, BG_OUT_DELAY)

			-- 마지막 화면 페이드가 끝난 뒤에만 ScreenGui 를 지웁니다.
			sleep(math.max(P_OUT + 0.06, BG_OUT_DELAY + BG_OUT + 0.02))
		end)

		-- 퇴장 트윈(EXIT 0.45s)까지 링이 계속 돌았고, 화면에서 사라지는 마지막 순간에만 끊습니다.
		-- pcall 안에서 예외가 나도 여기까지 오므로 회전 연결이 남지 않습니다.
		stopSpin()
		if gui then
			pcall(function() gui:Destroy() end)
		end
		gui, screen, group, ringGroup = nil, nil, nil, nil
		logoImage = nil
		ring, ringStroke, orbitDot = nil, nil, nil
		progressText, progressTrack, progressFill = nil, nil, nil
		halo, haloStroke = nil, nil
		logoScale = nil
		return true
	end

	function IntroSplash.GetState()
		return state
	end

	function IntroSplash.GetLogoMode()
		return logoMode
	end

	function IntroSplash.GetLogoFile()
		return LOGO_FILE
	end
end

IntroSplash.Begin()


-- ===== [CORE 섹션] 단일 파일 상단에 붙이세요 =====
-- 데이터 규격: { id, title, game, code, isFavorite }
local HubCore = {}

do
	local ALL_TAB = "All"
	local FAV_TAB = "Favorites"

	-- 샘플 스크립트 (내용은 모두 무해한 예시)
	local scripts = {
		{ id = 1, title = "Print Hello", game = "Common",
		  code = 'print("Hello from HubCore!")', isFavorite = false },
		{ id = 2, title = "Print my character name", game = "Common",
		  code = 'print(game:GetService("Players").LocalPlayer.Name)', isFavorite = false },
		{ id = 3, title = "Measure FPS once", game = "Common",
		  code = 'local dt = game:GetService("RunService").RenderStepped:Wait(); print(("FPS: %.0f"):format(1 / dt))',
		  isFavorite = false },
		{ id = 4, title = "Simulator sample", game = "Simulator",
		  code = 'print("Simulator sample: put your code here")', isFavorite = false },
		{ id = 5, title = "Obby sample", game = "Obby",
		  code = 'print("Obby sample: put your code here")', isFavorite = false },
	}

	local nextId = 1
	for _, entry in ipairs(scripts) do
		if entry.id >= nextId then
			nextId = entry.id + 1
		end
	end

	local function findById(id)
		for _, entry in ipairs(scripts) do
			if entry.id == id then
				return entry
			end
		end
		return nil
	end

	-- [2단계] 게임 전용 모듈이 자기 스크립트를 등록할 때 씁니다.
	-- data = { title, game, code } → 등록된 id 반환 (실패 시 nil, 이유)
	function HubCore.RegisterScript(data)
		if type(data) ~= "table" or type(data.title) ~= "string" or type(data.code) ~= "string" then
			return nil, "RegisterScript: title and code are required"
		end
		local entry = {
			id = nextId,
			title = data.title,
			game = tostring(data.game or "Common"),
			code = data.code,
			isFavorite = false,
		}
		nextId = nextId + 1
		table.insert(scripts, entry)
		return entry.id
	end

	-- 등록된 전체 개수 (게임별 포함)
	function HubCore.CountScripts(gameName)
		if gameName == nil then
			return #scripts
		end
		local n = 0
		for _, entry in ipairs(scripts) do
			if entry.game == gameName then
				n = n + 1
			end
		end
		return n
	end

	local function copyEntry(entry)
		return {
			id = entry.id,
			title = entry.title,
			game = entry.game,
			code = entry.code,
			isFavorite = entry.isFavorite,
		}
	end

	-- UI 왼쪽 탭용: { "All", "Favorites", 게임별... }
	function HubCore.GetCategories()
		local seen, result = {}, { ALL_TAB, FAV_TAB }
		for _, entry in ipairs(scripts) do
			if not seen[entry.game] then
				seen[entry.game] = true
				table.insert(result, entry.game)
			end
		end
		return result
	end

	-- category: "All" / "Favorites" / 게임 이름 (nil이면 All)
	-- query: 제목·게임 이름 부분 검색 (대소문자 무시, nil/빈 문자열이면 전체)
	-- 반환값은 복사본이라 UI에서 수정해도 원본이 안 바뀌어요.
	function HubCore.GetScripts(category, query)
		category = category or ALL_TAB
		local q = string.lower(query or "")
		local result = {}

		for _, entry in ipairs(scripts) do
			local categoryOk = category == ALL_TAB
				or (category == FAV_TAB and entry.isFavorite)
				or entry.game == category

			local queryOk = q == ""
				or string.find(string.lower(entry.title), q, 1, true) ~= nil
				or string.find(string.lower(entry.game), q, 1, true) ~= nil

			if categoryOk and queryOk then
				table.insert(result, copyEntry(entry))
			end
		end

		return result
	end

	-- 성공 시 (true, 새 상태), 실패 시 (false, 에러 메시지)
	function HubCore.ToggleFavorite(id)
		local entry = findById(id)
		if not entry then
			return false, "Unknown script id: " .. tostring(id)
		end
		entry.isFavorite = not entry.isFavorite
		return true, entry.isFavorite
	end

	-- pcall + loadstring 안전 실행. 항상 (성공 여부, 메시지) 반환, 에러가 나도 허브는 안 죽어요.
	function HubCore.RunScript(id)
		local entry = findById(id)
		if not entry then
			return false, "Unknown script id: " .. tostring(id)
		end

		local ok, err = pcall(function()
			if type(loadstring) ~= "function" then
				error("loadstring is not available in this environment", 0)
			end
			local fn, compileErr = loadstring(entry.code)
			if not fn then
				error("Compile failed: " .. tostring(compileErr), 0)
			end
			fn()
		end)

		if ok then
			return true, entry.title .. " ran successfully"
		end
		return false, entry.title .. " failed: " .. tostring(err)
	end
end
-- ===== [CORE 섹션 끝] 아래에 UTIL + UI 섹션을 이어 붙이세요 =====

-- ===== [UTIL 섹션] 클라이언트 유틸 엔진 =====
-- 걷기 속도 · 점프력 · 무한 점프 · FPS 부스터를 켜고, Cleanup 으로 원래 값까지 되돌립니다.
-- 모든 함수는 (성공 여부, 메시지) 를 돌려주고, 실행기 환경 차이는 pcall 로 막습니다.
local HubUtil = {}
local KeyGate

do
	local state = {
		cleaning = false,
		characterConn = nil,
		walk = { target = nil, backups = {} },
		jump = { target = nil, backups = {} },
		infinite = { conn = nil },
		fps = { records = {}, seen = {} },
		cleanups = {},
	}

	local Players = nil
	local UserInputService = nil

	local function playersService()
		if Players then
			return Players
		end
		local ok, service = pcall(function()
			return game:GetService("Players")
		end)
		if ok then
			Players = service
		end
		return Players
	end

	local function inputService()
		if UserInputService then
			return UserInputService
		end
		local ok, service = pcall(function()
			return game:GetService("UserInputService")
		end)
		if ok then
			UserInputService = service
		end
		return UserInputService
	end

	-- LocalPlayer / Character / Humanoid 를 nil 체크해서 돌려줍니다. (player, humanoid, 이유)
	local function currentCharacter()
		local players = playersService()
		local player = players and players.LocalPlayer
		if not player then
			return nil, nil, "LocalPlayer not found (join a game and try again)"
		end

		local character = player.Character
		if not character then
			return player, nil, "Character not ready yet (wait for a respawn and try again)"
		end

		local humanoid = nil
		pcall(function()
			if character.FindFirstChildOfClass then
				humanoid = character:FindFirstChildOfClass("Humanoid")
			end
		end)
		if not humanoid then
			pcall(function()
				humanoid = character.Humanoid
			end)
		end
		if not humanoid then
			return player, nil, "Humanoid not found"
		end

		return player, humanoid
	end

	-- ---------- 걷기 속도 ----------
	local function applyWalk(humanoid, speed)
		if not humanoid then
			return false, "No Humanoid"
		end
		if state.walk.backups[humanoid] == nil then
			local okRead, original = pcall(function()
				return humanoid.WalkSpeed
			end)
			state.walk.backups[humanoid] = okRead and original or 16
		end
		local ok = pcall(function()
			humanoid.WalkSpeed = speed
		end)
		if not ok then
			return false, "Could not change WalkSpeed"
		end
		return true, ("WalkSpeed %.0f"):format(speed)
	end

	-- ---------- 점프력 ----------
	local function applyJump(humanoid, power)
		if not humanoid then
			return false, "No Humanoid"
		end
		local record = state.jump.backups[humanoid]
		if not record then
			local originalPower = nil
			local okPower = pcall(function()
				originalPower = humanoid.JumpPower
			end)
			local originalUse = nil
			local okUse = pcall(function()
				originalUse = humanoid.UseJumpPower
			end)
			record = {
				power = okPower and originalPower or nil,
				useJumpPower = originalUse, -- false 도 그대로 보관 (false or nil 로 사라지지 않게)
				hasUseJumpPower = okUse and originalUse ~= nil,
			}
			state.jump.backups[humanoid] = record
		end

		-- UseJumpPower 를 지원하는 환경에서만 점프력 모드로 바꿉니다.
		if record.hasUseJumpPower then
			pcall(function()
				humanoid.UseJumpPower = true
			end)
		end
		local ok = pcall(function()
			humanoid.JumpPower = power
		end)
		if not ok then
			return false, "Could not change JumpPower"
		end
		return true, ("JumpPower %.0f"):format(power)
	end

	-- ---------- 리스폰 대응 (CharacterAdded) ----------
	local function onCharacterAdded(character)
		if not character or state.cleaning then
			return
		end
		pcall(function()
			local humanoid = nil
			if character.WaitForChild then
				humanoid = character:WaitForChild("Humanoid", 5)
			end
			if not humanoid and character.FindFirstChildOfClass then
				humanoid = character:FindFirstChildOfClass("Humanoid")
			end
			if not humanoid then
				return
			end
			if state.walk.target then
				applyWalk(humanoid, state.walk.target)
			end
			if state.jump.target then
				applyJump(humanoid, state.jump.target)
			end
		end)
	end

	local function ensureCharacterHook()
		if state.characterConn then
			return true
		end
		local players = playersService()
		local player = players and players.LocalPlayer
		if not player or not player.CharacterAdded then
			return false
		end
		local ok, conn = pcall(function()
			return player.CharacterAdded:Connect(onCharacterAdded)
		end)
		if ok and conn then
			state.characterConn = conn
			return true
		end
		return false
	end

	-- ---------- 무한 점프 ----------
	local function disconnectInfinite()
		local conn = state.infinite.conn
		state.infinite.conn = nil
		if conn then
			pcall(function()
				conn:Disconnect()
			end)
			return true
		end
		return false
	end

	-- ---------- FPS 부스터 ----------
	local function workspaceObject()
		if workspace then
			return workspace
		end
		local ok, service = pcall(function()
			return game:GetService("Workspace")
		end)
		if ok then
			return service
		end
		return nil
	end

	local function isBasePart(item)
		if not item then
			return false
		end
		local ok, result = pcall(function()
			return item:IsA("BasePart")
		end)
		if ok then
			return result == true
		end
		local okMaterial, material = pcall(function()
			return item.Material
		end)
		return okMaterial and material ~= nil
	end

	-- ---------- 복구 함수들 ----------
	local function restoreWalk()
		local restored = 0
		for humanoid, original in pairs(state.walk.backups) do
			local ok = pcall(function()
				humanoid.WalkSpeed = original
			end)
			if ok then
				restored = restored + 1
			end
		end
		state.walk.backups = {}
		state.walk.target = nil
		return ("WalkSpeed restored on %d character(s)"):format(restored)
	end

	local function restoreJump()
		local restored = 0
		for humanoid, record in pairs(state.jump.backups) do
			local ok = pcall(function()
				if record.hasUseJumpPower then
					humanoid.UseJumpPower = record.useJumpPower
				end
				if record.power ~= nil then
					humanoid.JumpPower = record.power
				end
			end)
			if ok then
				restored = restored + 1
			end
		end
		state.jump.backups = {}
		state.jump.target = nil
		return ("JumpPower restored on %d character(s)"):format(restored)
	end

	local function restoreFps()
		local restored = 0
		for _, record in ipairs(state.fps.records) do
			local ok = pcall(function()
				record.part.Material = record.material
			end)
			if ok then
				restored = restored + 1
			end
		end
		state.fps.records = {}
		state.fps.seen = {}
		return ("Material restored on %d part(s)"):format(restored)
	end

	-- 복구 함수 등록 (역순 실행이므로 UI 정리 → 리스폰 연결 → FPS → 무한 점프 → 점프 → 걷기 순)
	function HubUtil.OnCleanup(fn)
		if type(fn) == "function" then
			table.insert(state.cleanups, fn)
		end
	end

	HubUtil.OnCleanup(function()
		return restoreWalk()
	end)
	HubUtil.OnCleanup(function()
		return restoreJump()
	end)
	HubUtil.OnCleanup(function()
		if disconnectInfinite() then
			return "Infinite jump disconnected"
		end
		return "Infinite jump already off"
	end)
	HubUtil.OnCleanup(function()
		return restoreFps()
	end)
	HubUtil.OnCleanup(function()
		if state.characterConn then
			pcall(function()
				state.characterConn:Disconnect()
			end)
			state.characterConn = nil
			return "Respawn hook disconnected"
		end
		return "No respawn hook"
	end)

		-- ---------- 공개 API ----------
		local function requireUtilityAccess()
			if type(KeyGate) == "table" and type(KeyGate.RequireAccess) == "function" then
				return KeyGate.RequireAccess()
			end
			return false, "Key verification is unavailable."
		end
		function HubUtil.IsCleaning()
			return state.cleaning
		end

		function HubUtil.SetWalkSpeed(value)
			local accessOk, accessMessage = requireUtilityAccess()
			if not accessOk then
				return false, accessMessage
			end
			local speed = tonumber(value)
		if not speed then
			return false, "Speed value is not a number"
		end
		if state.cleaning then
			return false, "Cannot change values while restoring"
		end
		local _, humanoid, reason = currentCharacter()
		if not humanoid then
			return false, reason
		end
		local ok, message = applyWalk(humanoid, speed)
		if not ok then
			return false, message
		end
		state.walk.target = speed
		ensureCharacterHook()
		return true, message
	end

		function HubUtil.SetJumpPower(value)
			local accessOk, accessMessage = requireUtilityAccess()
			if not accessOk then
				return false, accessMessage
			end
			local power = tonumber(value)
		if not power then
			return false, "Jump power value is not a number"
		end
		if state.cleaning then
			return false, "Cannot change values while restoring"
		end
		local _, humanoid, reason = currentCharacter()
		if not humanoid then
			return false, reason
		end
		local ok, message = applyJump(humanoid, power)
		if not ok then
			return false, message
		end
		state.jump.target = power
		ensureCharacterHook()
		return true, message
	end

	function HubUtil.SetInfiniteJump(enabled)
		enabled = (enabled == true)
		if not enabled then
			if disconnectInfinite() then
				return true, "Infinite jump off"
			end
				return true, "Infinite jump was already off"
			end

			local accessOk, accessMessage = requireUtilityAccess()
			if not accessOk then
				return false, accessMessage
			end
			if state.infinite.conn then
				return true, "Infinite jump is already on"
			end
		if state.cleaning then
			return false, "Cannot enable this while restoring"
		end

		local input = inputService()
		if not input or not input.JumpRequest then
			return false, "This executor does not support UserInputService.JumpRequest"
		end

		local ok, conn = pcall(function()
			return input.JumpRequest:Connect(function()
				if state.cleaning then
					return
				end
				local _, humanoid = currentCharacter()
				if not humanoid then
					return
				end
				pcall(function()
					humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
			end)
		end)
		if not ok or not conn then
			return false, "Could not connect infinite jump: " .. tostring(conn)
		end

		state.infinite.conn = conn
		return true, "Infinite jump on (each jump press jumps again)"
	end

		function HubUtil.FpsBoost()
			local accessOk, accessMessage = requireUtilityAccess()
			if not accessOk then
				return false, accessMessage
			end
			if state.cleaning then
				return false, "Cannot change values while restoring"
			end
			local okCall, result = pcall(function()
			local ws = workspaceObject()
			if not ws or type(ws.GetDescendants) ~= "function" then
				error("Could not find workspace", 0)
			end

			local descendants = ws:GetDescendants()
			local changed = 0
			for _, item in ipairs(descendants) do
				if isBasePart(item) then
					-- 처음 본 파트만 원래 재질을 백업 (두 번 눌러도 원본이 덮어씌워지지 않음)
					if state.fps.seen[item] == nil then
						local okMaterial, original = pcall(function()
							return item.Material
						end)
						if okMaterial then
							state.fps.seen[item] = true
							state.fps.records[#state.fps.records + 1] = { part = item, material = original }
						end
					end
					local okSet = pcall(function()
						item.Material = Enum.Material.SmoothPlastic
					end)
					if okSet then
						changed = changed + 1
					end
				end
			end
			return changed
		end)
		if not okCall then
			return false, "FPS boost failed: " .. tostring(result)
		end
		return true, ("FPS boost applied: %d part(s) set to SmoothPlastic"):format(result)
	end

	-- 등록된 복구 함수를 역순으로 pcall 실행. 하나가 실패해도 나머지는 계속 진행합니다.
	function HubUtil.Cleanup()
		if state.cleaning then
			return false, { "Already restoring" }
		end
		state.cleaning = true
		local steps = {}
		for index = #state.cleanups, 1, -1 do
			local ok, message = pcall(state.cleanups[index])
			if ok then
				steps[#steps + 1] = tostring(message)
			else
				steps[#steps + 1] = "Failed: " .. tostring(message)
			end
		end
		state.cleaning = false
		return true, steps
	end
end
-- ===== [UTIL 섹션 끝] =====

-- ============================================================
-- [HubGame 섹션] 게임 감지 + 스코프 필터  (v2.1.0 / 1단계)
-- 100% 클라이언트 전용. 서버 명령·RemoteEvent 없음.
-- 기존 HubCore 위/아래 어디에 붙여도 되고, HubCore 뒤에 붙이면 됩니다.
-- ============================================================

-- ===== [1] 게임 감지 =====
local HubGame = {}

do
	-- 킹피스 (King Legacy)
	local KING_LEGACY = {
		gameKey     = "kinglegacy",
		displayName = "King Legacy",
		universeId  = 1451439645,
		-- 1단계: 킹피스 전용 스크립트 아직 0개 → supported_preparing 이 정상 표시된다
		-- 2단계: HubKing 이 등록한 실제 개수를 HubGame.RegisterScriptCount 로 넣어 줍니다.
		scriptCount = 0,
		placeIds    = {
			[4520749081]  = true, -- 본편
			[5931540094]  = true, -- Golden Arena
			[6381829480]  = true, -- Second Sea
			[15759515082] = true, -- Third Sea
		},
	}

	-- 지원 게임 목록 (여기에 한 줄씩 추가)
	local SUPPORTED = { KING_LEGACY }

	local cache = nil -- GetCurrent() 결과 캐시

	local function toNumber(v)
		if type(v) == "number" then
			return v
		end
		local n = tonumber(v)
		return n
	end

	-- 한 게임 정의에 대해 (placeId, gameId) 가 맞는지
	local function match(def, placeId, gameId)
		if gameId and gameId ~= 0 and gameId == def.universeId then
			return true
		end
		if placeId and def.placeIds[placeId] then
			return true
		end
		return false
	end

	-- 순수 함수: 같은 입력이면 항상 같은 결과 (부작용 없음)
	function HubGame.Detect(placeId, gameId)
		placeId = toNumber(placeId)
		gameId  = toNumber(gameId)

		-- 1) 알려진 게임인지
		for _, def in ipairs(SUPPORTED) do
			if match(def, placeId, gameId) then
				return {
					state       = "supported",
					placeId     = placeId,
					gameId      = gameId,
					gameKey     = def.gameKey,
					displayName = def.displayName,
					hasScripts  = (def.scriptCount or 0) > 0,
					reason      = "matched",
				}
			end
		end

		-- 2) 감지 자체가 불가능한 경우 (gameId 0/nil + placeId 없음)
		if (not placeId or placeId == 0) and (not gameId or gameId == 0) then
			return {
				state       = "unknown",
				placeId     = placeId,
				gameId      = gameId,
				gameKey     = nil,
				displayName = "Unknown game",
				hasScripts  = false,
				reason      = "no_ids",
			}
		end

		-- 3) 게임은 알지만 지원 목록에 없음
		return {
			state       = "unsupported",
			placeId     = placeId,
			gameId      = gameId,
			gameKey     = nil,
			displayName = "Unsupported game",
			hasScripts  = false,
			reason      = "not_supported",
		}
	end

	-- 지금 게임 상태를 읽는다. 첫 호출에만 실제 값을 읽고 그 뒤로는 캐시.
	-- force=true 면 캐시를 버리고 다시 읽는다.
	function HubGame.GetCurrent(force)
		if cache and not force then
			return cache
		end

		local placeId, gameId

		local ok = pcall(function()
			local Players = game:GetService("Players")
			local lp = Players.LocalPlayer
			-- gameId: 대개 game.GameId (UniverseId)
			local g = game
			if g and g.GameId ~= nil then
				gameId = g.GameId
			end
			-- placeId: PlaceId 가 있으면 그대로, 없으면 현재 서버에서 조회
			if g and g.PlaceId ~= nil and g.PlaceId ~= 0 then
				placeId = g.PlaceId
			elseif lp then
				local placeOk, placeValue = pcall(function()
					return game:GetService("AssetService"):GetGamePlaceInfoAsync()
				end)
				if placeOk and type(placeValue) == "table" and placeValue.PlaceId then
					placeId = placeValue.PlaceId
				end
			end
		end)

		if not ok then
			cache = {
				state       = "unknown",
				placeId     = nil,
				gameId      = nil,
				gameKey     = nil,
				displayName = "Unknown game",
				hasScripts  = false,
				reason      = "detect_error",
			}
			return cache
		end

		cache = HubGame.Detect(placeId, gameId)
		return cache
	end

	-- 캐시 비우기 (게임 이동 후 다시 감지할 때)
	function HubGame.ClearCache()
		cache = nil
	end

	-- [2단계] 게임 전용 모듈이 실제 등록 개수를 알려 줄 때 씁니다.
	-- gameKey 로 지원 게임 정의를 찾아 scriptCount 를 갱신하고 캐시를 비웁니다.
	function HubGame.RegisterScriptCount(gameKey, count)
		count = tonumber(count) or 0
		for _, def in ipairs(SUPPORTED) do
			if def.gameKey == gameKey then
				def.scriptCount = count
				cache = nil
				return count
			end
		end
		return 0
	end

	-- 지원 게임 목록 (읽기 전용 사본)
	function HubGame.GetSupportedGames()
		local out = {}
		for _, def in ipairs(SUPPORTED) do
			table.insert(out, {
				gameKey     = def.gameKey,
				displayName = def.displayName,
				universeId  = def.universeId,
			})
		end
		return out
	end
end

-- ===== [2] HubCore 스코프 필터 연동 =====
-- HubCore 가 이미 있는 상태에서 gameKey 스코프를 덧입힌다.
-- 원본 HubCore 코드는 건드리지 않고, 감싸서 동작만 바꾼다.
do
	local ALL_TAB = "All"
	local FAV_TAB = "Favorites"

	local currentScope = nil -- nil = 전체(모든 게임), "common", "kinglegacy" 등

	-- 게임 이름(탭 라벨)을 gameKey 로 바꾼다. 기존 데이터의 game 필드는 한글 이름일 수 있다.
	local GAME_ALIASES = {
		["All"] = "all",
		["Favorites"] = "favorites",
		["Common"] = "common",
		["King Legacy"] = "kinglegacy",
		["kinglegacy"] = "kinglegacy",
		["Simulator"] = "simulator",
		["Obby"] = "obby",
	}

	local function normalizeGameKey(name)
		if not name then
			return nil
		end
		return GAME_ALIASES[name] or name
	end

	-- 지금 스코프의 gameKey (없으면 nil)
	function HubGame.GetGameScope()
		return currentScope
	end

	-- 스코프 지정. nil 또는 "All" 면 전체.
	function HubGame.SetGameScope(gameKey)
		if gameKey == nil or gameKey == ALL_TAB or gameKey == "all" or gameKey == "" then
			currentScope = nil
			return currentScope
		end
		-- 탭 라벨("King Legacy")이 들어와도 키("kinglegacy")로 정규화한다.
		-- 정규화 없이 원문을 쓰면 그 게임의 자기 스크립트까지 필터에서 빠진다.
		currentScope = normalizeGameKey(tostring(gameKey))
		return currentScope
	end

	-- 현재 게임 기준 기본 스코프로 맞춘다.
	function HubGame.ApplyDetectedScope()
		local cur = HubGame.GetCurrent()
		if cur.state == "supported" then
			currentScope = cur.gameKey
		else
			currentScope = "common" -- 미지원/알 수 없음이면 공통만 (nil 이면 전체가 열려 버린다)
		end
		return currentScope
	end

	-- entry 의 game 이 지금 스코프에 들어가는지
	local function inScope(entry, scope)
		if scope == nil then
			return true -- 전체
		end
		local key = normalizeGameKey(entry.game)
		if key == scope then
			return true
		end
		-- 공통은 항상 포함 (유틸 5종 100% 유지 원칙)
		if key == "common" then
			return true
		end
		return false
	end

	local baseGetScripts = HubCore.GetScripts
	local baseGetCategories = HubCore.GetCategories

	-- 스코프를 반영한 GetScripts. 원본 시그니처 (category, query) 유지.
	function HubCore.GetScripts(category, query)
		local list = baseGetScripts(category, query)
		local scope = currentScope
		if scope == nil then
			return list
		end
		local filtered = {}
		for _, entry in ipairs(list) do
			if inScope(entry, scope) then
				table.insert(filtered, entry)
			end
		end
		return filtered
	end

	-- 스코프를 반영한 GetCategories. 스코프가 있으면 공통·즐겨찾기·전체 위주로.
	function HubCore.GetCategories()
		local base = baseGetCategories()
		if currentScope == nil then
			return base
		end
		local out = {}
		for _, name in ipairs(base) do
			local key = normalizeGameKey(name)
			if key == "all" or key == "favorites" or key == "common" or key == currentScope then
				table.insert(out, name)
			end
		end
		-- 최소한 전체·즐겨찾기는 남긴다
		local function has(n)
			for _, v in ipairs(out) do
				if v == n then
					return true
				end
			end
			return false
		end
		-- 공통 스코프에서는 'All' 탭을 강제로 되살리지 않는다(되살리면 전체가 다시 열린다)
		if currentScope ~= "common" and not has(ALL_TAB) then
			table.insert(out, 1, ALL_TAB)
		end
		if not has(FAV_TAB) then
			table.insert(out, 2, FAV_TAB)
		end
		return out
	end
end

-- ===== [3] 상태 4분기 (UI 가 읽어 쓸 값) =====
-- UI 는 이 함수 하나만 보고 화면을 나누면 된다.
function HubGame.GetUiState()
	local cur = HubGame.GetCurrent()

	if cur.state == "supported" then
		if cur.hasScripts then
			return {
				kind      = "supported_ready",
				label     = "Current game: " .. cur.displayName,
				badge     = "green",
				showGameTab = true,
				message   = nil,
			}
		end
		return {
			kind      = "supported_preparing",
			label     = "Current game: " .. cur.displayName,
			badge     = "yellow",
			showGameTab = true,
			message   = "Game-specific scripts are coming soon. Common utilities work now.",
		}
	end

	if cur.state == "unsupported" then
		return {
			kind      = "unsupported",
			label     = "This game is not supported",
			badge     = "gray",
			showGameTab = false,
			message   = "No game-specific scripts yet. Common utilities only.",
		}
	end

	return {
		kind      = "unknown",
		label     = "Could not read game info",
		badge     = "gray",
		showGameTab = false,
		message   = "Common utilities still work.",
	}
end

-- [통합 v2.1.0] 원본의 맨 끝 `return HubGame` 은 단일 파일 중간 삽입이므로 제거했습니다.
-- (최상위 return 이 있으면 아래 buildUI 섹션이 실행되지 않습니다.)

-- ============================================================
-- [HUBLOADER 섹션] 자동 로드 엔진 (2단계 · 큐 구현 #207/#208 통합본)
-- 100% 클라이언트 전용. 등록된 게임 모듈을 AutoLoad 가 켜져 있을 때 1회 실행합니다.
-- ============================================================
local HubLoader = {}

do
	local moduleLoaders = {}
	local loadedModules = {}
	local autoLoadEnabled = false
	local status = {
		state = "idle",   -- idle | disabled | unsupported | unregistered | loaded | failed
		gameKey = nil,
		message = "Waiting to load the game module",
	}

	local function normalizeKey(value)
		local normalized = string.lower(string.gsub(tostring(value or ""), "%s+", "_"))
		if normalized == "king_legacy" or normalized == "king_legacy)" then
			return "kinglegacy"
		end
		if normalized == "king legacy" then
			return "kinglegacy"
		end
		return normalized
	end

	local function setStatus(state, gameKey, message)
		status.state = state
		status.gameKey = gameKey
		status.message = message
		return state == "loaded", message, HubLoader.GetStatus()
	end

	function HubLoader.GetStatus()
		return {
			state = status.state,
			gameKey = status.gameKey,
			message = status.message,
			enabled = autoLoadEnabled,
		}
	end

	function HubLoader.IsEnabled()
		return autoLoadEnabled
	end

	function HubLoader.Register(gameKey, module)
		local key = normalizeKey(gameKey)
		if key == "" then
			return false, "Game module key is empty"
		end
		local loader = nil
		if type(module) == "function" then
			loader = module
		elseif type(module) == "table" and type(module.Load) == "function" then
			loader = function(context)
				return module.Load(context)
			end
		else
			return false, "A game module must be a function or a table with a Load function"
		end
		if moduleLoaders[key] then
			return false, "Game module already registered: " .. key
		end
		moduleLoaders[key] = loader
		return true, "Game module registered: " .. key
	end

	function HubLoader.Load(gameInfo, enabled)
		if enabled ~= nil then
			autoLoadEnabled = enabled == true
		end
		if not autoLoadEnabled then
			return setStatus("disabled", nil, "Auto Load is off, so the game module was not run")
		end

		-- [통합 수정] 원안의 currentGameStatus 는 이 파일에 없는 변수였음 → HubGame.GetCurrent() 사용
		gameInfo = type(gameInfo) == "table" and gameInfo or HubGame.GetCurrent()
		if type(gameInfo) ~= "table" or gameInfo.state ~= "supported" or type(gameInfo.gameKey) ~= "string" then
			return setStatus("unsupported", nil, "No supported game detected, so the game module was not run")
		end

		local key = normalizeKey(gameInfo.gameKey)
		local loader = moduleLoaders[key]
		if not loader then
			return setStatus("unregistered", key, "No module registered for this game: " .. key)
		end
		if loadedModules[key] then
			return setStatus("loaded", key, "Game module already loaded")
		end

		local ok, moduleResult, detail = pcall(loader, gameInfo)
		if not ok then
			return setStatus("failed", key, "Game module error: " .. tostring(moduleResult))
		end
		if moduleResult == false then
			return setStatus("failed", key, "Game module failed: " .. tostring(detail or "module returned false"))
		end

		loadedModules[key] = true
		return setStatus("loaded", key, type(moduleResult) == "string" and moduleResult or "Game module loaded: " .. key)
	end

	-- AutoLoad 토글은 이 API를 호출합니다. 켜면 현재 감지 결과로 즉시 로드합니다.
	-- 반환: (성공여부, 메시지, 상태표) — 실패해도 예외를 던지지 않습니다.
	function HubLoader.SetEnabled(enabled)
		autoLoadEnabled = enabled == true
		if not autoLoadEnabled then
			return setStatus("disabled", status.gameKey, "Auto Load is off. Already loaded modules stay active.")
		end
		return HubLoader.Load(nil, true)
	end
end

-- ============================================================
-- [KEYGATE 섹션] 접근 키 게이트 (3단계 · Rayfield UI 연동)
-- 작성: 키링
-- 100% 클라이언트 전용. 클라이언트에 비밀값을 두지 않고 서버에 검증을 맡깁니다.
-- 검증 공급자(server / adlink)를 분리해, 초반 자체 서버 검증 → 추후 광고 링크형 전환을
-- 화면을 다시 만들지 않고 바꿀 수 있게 했습니다.
--
-- 붙이는 자리: [HUBLOADER 섹션] 끝 다음, [KING LEGACY 섹션] 시작 전.
--   (HubCore 정의 뒤 · buildUI 정의 앞 → HubCore.RunScript 를 감쌀 수 있고
--    buildUI 안에서는 KeyGate.AttachToWindow(Window) 한 줄만 추가하면 됩니다.)
-- ============================================================
KeyGate = {}

do
	-- ---------- [1] 설정 (여기만 고치면 됩니다) ----------
	local CONFIG = {
		mode = "server",          -- "server" = 자체 서버 검증 / "adlink" = 광고 링크형
		verifyUrl = "https://picklehub-keys.picklehub.workers.dev/v1/key/verify", -- PickleHub 검증 API (피클부계정 배포분)
		--   계약 v1: POST {key, game_id, client_version, hwid} → 200 {status:"authorized", session_token, expires_at}
		--            4xx {status:"denied", code:"invalid_key|expired|revoked|rate_limited|unavailable"}
		--   구형 {ok, token, expiresAt} 응답도 함께 읽습니다.
		adLinkUrl = "",           -- mode = "adlink" 일 때 유저가 키를 받으러 갈 주소
		requestTimeoutSec = 10,
		sessionMinutes = 180,     -- 서버가 만료 시각을 안 주면 이 값을 씁니다
		-- 배포 전 반드시 true (큐 리뷰 #369 반영)
		--   false = 개발 모드: verifyUrl 비어 있으면 '설정 안 됨'으로 통과
		--   true  = 배포 모드: verifyUrl 비어 있으면 fail-closed (실행 거부)
		releaseMode = true,

		-- 전역 변수로 넘어온 키를 UI 입력 없이 자동 인증 (PickleHub v2.3.5)
		--   getgenv().script_key / _G.script_key 둘 다 확인합니다.
		autoKeyGlobals = { "script_key", "ScriptKey", "PICKLEHUB_KEY" },
		-- 기기 1대 결속용 HWID 를 요청 본문에 함께 보냅니다 (실행기가 지원할 때만)
		sendHwid = true,
	}

	-- ---------- [2] 상태 ----------
	-- state: off | need_key | checking | active | denied | expired | rate_limited | network_error | misconfigured
local status = { state = "off", message = "Key verification is not configured (dev)", expiresAt = nil }
local token, expiresAt = nil, nil
local busy = false
local requestGeneration = 0
local pending = nil -- { id, gameKey, at }
local checkStartedAt = nil -- 확인 시작 시각 (응답 지연 안내용)
	local onBlocked, onChange, notifier
	local autoAuthNotice = nil -- script_key 자동 인증 결과 (UI 가 붙은 뒤 한 번 알림)

	local function now()
		return os.time()
	end

	local function emit()
		if onChange then
			pcall(onChange, KeyGate.GetStatus())
		end
	end

	local function setStatus(state, message, exp)
		status.state = state
		status.message = message
		status.expiresAt = exp
		emit()
		return state
	end

	function KeyGate.GetStatus()
		return {
			state = status.state,
			message = status.message,
			expiresAt = status.expiresAt,
			mode = CONFIG.mode,
			hasToken = token ~= nil,
			adLinkUrl = CONFIG.adLinkUrl,
			busy = busy,
		}
	end

	function KeyGate.CheckElapsed()
		if not checkStartedAt then return nil end
		return now() - checkStartedAt
	end

	function KeyGate.GetConfig()
		return {
			mode = CONFIG.mode,
			verifyUrl = CONFIG.verifyUrl,
			releaseMode = CONFIG.releaseMode,
			contract = "v1: POST {key,game_id,client_version,hwid} -> {status,session_token,expires_at}",
		}
	end

	function KeyGate.SetNotifier(fn) notifier = fn end
	function KeyGate.SetOnBlocked(fn) onBlocked = fn end
	function KeyGate.SetOnChange(fn) onChange = fn end

	-- ---------- [3] HTTP 어댑터 (실행기마다 이름이 달라서 순서대로 시도) ----------
	local function httpJson(method, url, payload)
		local body = payload and payload.body or nil
		local requester = (syn and syn.request) or (http and http.request) or http_request or request
		if type(requester) == "function" then
			local ok, res = pcall(requester, {
				Url = url,
				Method = method,
				Timeout = tonumber(CONFIG.requestTimeoutSec) or 10,
				Headers = { ["Content-Type"] = "application/json", ["Accept"] = "application/json" },
				Body = body,
			})
			if not ok or type(res) ~= "table" then
				return nil, nil, "Request failed: " .. tostring(res)
			end
			return tostring(res.Body or ""), tonumber(res.StatusCode or res.Status or 0), nil
		end
		-- KeyGate 는 키·HWID 를 URL 에 싣지 않습니다. POST API 가 없는 실행기에서는 fail-closed.
		return nil, nil, "This executor has no HTTP POST request function"
	end

	-- 아주 작은 JSON 파서 (라이브러리 없이 응답을 표로 읽습니다)
	local function jsonDecode(text)
		local s = tostring(text or "")
		local pos = 1
		local function skip()
			pos = s:find("[^ \t\r\n]", pos) or (#s + 1)
		end
		local parseValue
		local function parseString()
			local out = {}
			pos = pos + 1 -- 여는 따옴표
			while pos <= #s do
				local c = s:sub(pos, pos)
				if c == '"' then
					pos = pos + 1
					return table.concat(out)
				elseif c == "\\" then
					local e = s:sub(pos + 1, pos + 1)
					local map = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
					if map[e] then
						out[#out + 1] = map[e]
						pos = pos + 2
					elseif e == "u" then
						local hex = s:sub(pos + 2, pos + 5)
						local code = tonumber(hex, 16)
						pos = pos + 6
						if code then
							-- BMP 한 글자만 처리 (서로게이트 쌍은 흔치 않아 생략)
							if code < 128 then
								out[#out + 1] = string.char(code)
							elseif code < 2048 then
								out[#out + 1] = string.char(192 + math.floor(code / 64), 128 + code % 64)
							else
								out[#out + 1] = string.char(224 + math.floor(code / 4096), 128 + math.floor(code / 64) % 64, 128 + code % 64)
							end
						end
					else
						out[#out + 1] = e
						pos = pos + 2
					end
				else
					out[#out + 1] = c
					pos = pos + 1
				end
			end
			error("Unterminated JSON string", 0)
		end

		parseValue = function()
			skip()
			local c = s:sub(pos, pos)
			if c == "{" then
				local obj = {}
				pos = pos + 1
				skip()
				if s:sub(pos, pos) == "}" then
					pos = pos + 1
					return obj
				end
				while true do
					skip()
					local k = parseString()
					skip()
					if s:sub(pos, pos) ~= ":" then error("Invalid JSON", 0) end
					pos = pos + 1
					obj[k] = parseValue()
					skip()
					local d = s:sub(pos, pos)
					pos = pos + 1
					if d == "}" then return obj end
					if d ~= "," then error("Invalid JSON", 0) end
				end
			elseif c == "[" then
				local arr = {}
				pos = pos + 1
				skip()
				if s:sub(pos, pos) == "]" then
					pos = pos + 1
					return arr
				end
				while true do
					arr[#arr + 1] = parseValue()
					skip()
					local d = s:sub(pos, pos)
					pos = pos + 1
					if d == "]" then return arr end
					if d ~= "," then error("Invalid JSON", 0) end
				end
			elseif c == '"' then
				return parseString()
			elseif s:sub(pos, pos + 3) == "true" then
				pos = pos + 4
				return true
			elseif s:sub(pos, pos + 4) == "false" then
				pos = pos + 5
				return false
			elseif s:sub(pos, pos + 3) == "null" then
				pos = pos + 4
				return nil
			else
				local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
				if not num or num == "" then error("Invalid JSON", 0) end
				pos = pos + #num
				return tonumber(num)
			end
		end

		local ok, result = pcall(parseValue)
		if not ok or type(result) ~= "table" then
			return nil
		end
		return result
	end

	local function jsonGet(text, key)
		local t = jsonDecode(text)
		if type(t) ~= "table" then
			return nil
		end
		return t[key]
	end

	-- ---------- [5] 검증 공급자 (여기만 갈아 끼우면 방식 전환 완료) ----------
	local Providers = {}

	-- 날짜 → epoch (UTC). 서버가 expires_at 을 ISO 문자열로 줘도 읽습니다.
	local function daysFromCivil(y, m, d)
		if m <= 2 then y = y - 1 end
		local era = math.floor(y / 400)
		local yoe = y - era * 400
		local mp = (m + 9) % 12
		local doy = math.floor((153 * mp + 2) / 5) + d - 1
		local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
		return era * 146097 + doe - 719468
	end

	local function parseExpiry(v)
		if type(v) == "number" then
			if v > 100000000000 then return math.floor(v / 1000) end -- 밀리초
			return v
		end
		if type(v) == "string" then
			local y, mo, d, h, mi, se = v:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ](%d%d):(%d%d):(%d%d)")
			if y then
				local days = daysFromCivil(tonumber(y), tonumber(mo), tonumber(d))
				return days * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(se)
			end
			return tonumber(v)
		end
		return nil
	end

	-- JSON 문자열용 이스케이프: 따옴표·역슬래시는 escape 하고, 제어문자는 \uXXXX 로 바꿉니다.
	-- (예전처럼 문자를 지우면 HWID·키가 달라져 서버 결속과 어긋날 수 있습니다.)
	local JSON_ESCAPES = { ["\""] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
	local function jsonEscape(v)
		return (tostring(v or ""):gsub('[%c"\\]', function(c)
			return JSON_ESCAPES[c] or string.format("\\u%04x", string.byte(c))
		end))
	end

	-- 실행기별 HWID 읽기. 없으면 빈 문자열 → 서버가 'HWID 없음'으로 처리합니다.
	local function detectHwid()
		local candidates = {
			function() if type(gethwid) == "function" then return gethwid() end end,
			function() if type(get_hwid) == "function" then return get_hwid() end end,
			function() if type(syn) == "table" and type(syn.get_hwid) == "function" then return syn.get_hwid() end end,
			function() if type(syn) == "table" and syn.hwid then return syn.hwid end end,
			function() if type(fluxus) == "table" and type(fluxus.getHWID) == "function" then return fluxus.getHWID() end end,
		}
		for _, fn in ipairs(candidates) do
			local ok, v = pcall(fn)
			if ok and type(v) == "string" and v ~= "" then
				return v
			end
		end
		return ""
	end

	-- 전역 변수 키 읽기 (getgenv → _G 순서)
	local function readGlobalKey()
		for _, name in ipairs(CONFIG.autoKeyGlobals or {}) do
			local ok, v = pcall(function()
				if type(getgenv) == "function" then
					local g = getgenv()
					if type(g) == "table" and g[name] ~= nil then return g[name] end
				end
				if type(_G) == "table" and _G[name] ~= nil then return _G[name] end
				return nil
			end)
			if ok and type(v) == "string" and v:gsub("%s", "") ~= "" then
				return v
			end
		end
		return nil
	end

	-- 거부 코드 → 상태. 화면 문구를 코드별로 나눠 씁니다.
	local DENY_STATE = {
		rate_limited = "rate_limited",
		unavailable  = "network_error",
	}
	local DENY_TEXT = {
		invalid_key  = "Invalid key. Check the key you were issued.",
		expired      = "This key has expired. Please renew it.",
		revoked      = "This key cannot be used. Contact an admin.",
		rate_limited = "Too many attempts. Please try again shortly.",
		unavailable  = "Could not reach the server. Please try again shortly.",
	}

	-- 자체 서버 검증 (계약 v1): POST {key, game_id, client_version, hwid}
	--   200 {status:"authorized", session_token, expires_at} / 4xx {status:"denied", code}
	--   구형 {ok, token, expiresAt} 응답도 함께 읽습니다.
	Providers.server = function(key)
		if CONFIG.verifyUrl == "" then
			return nil, "misconfigured", "Key verification URL is empty"
		end
		local gameId, version = "", ""
		pcall(function()
			if game and game.PlaceId then gameId = tostring(game.PlaceId) end
		end)
		pcall(function()
			if type(HUB_VERSION) == "string" then version = HUB_VERSION end
		end)
		local hwid = CONFIG.sendHwid and detectHwid() or ""
		if hwid == "" or #hwid > 128 then
			return nil, "denied", "This executor cannot provide a usable device ID"
		end
		local body = ('{"key":"%s","game_id":"%s","client_version":"%s","hwid":"%s"}')
			:format(jsonEscape(key), jsonEscape(gameId), jsonEscape(version), jsonEscape(hwid))

		local raw, code, err = httpJson("POST", CONFIG.verifyUrl, { body = body })
		if not raw then
			return nil, "network_error", tostring(err or "Could not reach the server")
		end
		code = tonumber(code) or 0
		if code == 429 then
			return nil, "rate_limited", DENY_TEXT.rate_limited
		end
		if code >= 500 then
			return nil, "network_error", ("Server error (%d). Please try again shortly."):format(code)
		end

		local statusField = jsonGet(raw, "status")
		local okFlag = jsonGet(raw, "ok")
		local denyCode = jsonGet(raw, "code")

		if code >= 400 or statusField == "denied" or okFlag == false then
			local state = DENY_STATE[denyCode] or "denied"
			local message = DENY_TEXT[denyCode] or jsonGet(raw, "message") or "Invalid key"
			return nil, state, tostring(message)
		end

		local authorized = (statusField == "authorized") or (okFlag == true)
		if not authorized then
			return nil, "denied", "Could not parse the server response"
		end

		local newToken = jsonGet(raw, "session_token") or jsonGet(raw, "token")
		if type(newToken) ~= "string" or newToken == "" then
			return nil, "denied", "The server returned no session token"
		end
		local exp = parseExpiry(jsonGet(raw, "expires_at") or jsonGet(raw, "expiresAt"))
		return {
			token = newToken,
			expiresAt = exp or (now() + CONFIG.sessionMinutes * 60),
		}
	end

	-- 광고 링크형: 외부 서비스가 발급한 키를 그대로 받습니다 (초반 검증은 형식만)
	Providers.adlink = function(key)
		local k = tostring(key or ""):gsub("%s", "")
		if #k < 8 then
			return nil, "denied", "Invalid key format"
		end
		return { token = k, expiresAt = now() + CONFIG.sessionMinutes * 60 }
	end

	-- ---------- [6] 공개 API ----------
	-- Rayfield UI 는 상태 표시와 확인 요청만 합니다 (공급자·UI 분리).
	function KeyGate.Begin()
		if busy then
			return "checking", "Already checking"
		end
		if CONFIG.verifyUrl == "" and CONFIG.mode == "server" then
			if CONFIG.releaseMode then
				setStatus("misconfigured", "Key verification server is not configured (build error)")
				return "misconfigured", status.message
			end
			setStatus("off", "Key verification off (dev mode · execution allowed)")
			return "off", status.message
		end
		if token and expiresAt and expiresAt > now() then
			setStatus("active", "Already authenticated", expiresAt)
			return "active", status.message
		end
		setStatus("need_key", "Enter your key")
		return "need_key", status.message
	end

function KeyGate.Submit(key)
		if busy then
			return "checking", "Already checking"
		end
		local k = tostring(key or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if k == "" then
			setStatus("denied", "Enter your key")
			return "denied", status.message
		end
		busy = true
		requestGeneration = requestGeneration + 1
		local generation = requestGeneration
		setStatus("checking", "Checking your key…")

		local provider = Providers[CONFIG.mode] or Providers.server
		local result, state, message = provider(k)
		if generation ~= requestGeneration then
			return status.state, status.message
		end
		busy = false

		if result then
			token, expiresAt = result.token, result.expiresAt
			setStatus("active", "Key verified", expiresAt)
			return "active", status.message
		end
		-- 키 값은 로그·알림에 남기지 않습니다
		token, expiresAt = nil, nil
		setStatus(state or "denied", message or "Key check failed")
		return status.state, status.message
	end

function KeyGate.Clear()
		requestGeneration = requestGeneration + 1
		busy = false
		checkStartedAt = nil
		pending = nil
		token, expiresAt = nil, nil
		setStatus("need_key", "Enter your key again")
		return status.state
	end

	function KeyGate.IsOpen()
		if status.state == "off" then
			return true
		end
		if token and expiresAt then
			if expiresAt > now() then
				return true
			end
			token, expiresAt = nil, nil
			setStatus("expired", "Your key has expired. Please verify again.")
		end
		return false
	end
	function KeyGate.RequireAccess()
		if KeyGate.IsOpen() then
			return true
		end
		local gateStatus = KeyGate.GetStatus()
		if onBlocked then
			pcall(onBlocked, gateStatus)
		end
		return false, "Access key required. Verify it in the 'Access / Key' tab."
	end

	-- ---------- [6-b] 확인 중 보류 실행 (큐 리뷰 #369 반영) ----------
	-- 미인증/확인 중에 기능을 누르면 한 번만 기억해 두고, 검증이 성공하면
	-- "같은 게임 + 아직 유효" 일 때만 한 번 실행합니다. 게임이 바뀌거나 취소되면 버립니다.
	local function currentGameKey()
		local ok, g = pcall(function()
			if type(HubGame) == "table" and HubGame.GetCurrent then
				local cur = HubGame.GetCurrent()
				return type(cur) == "table" and (cur.gameKey or cur.state) or nil
			end
			if game and game.PlaceId then return tostring(game.PlaceId) end
			return nil
		end)
		if ok then return g end
		return nil
	end

	local function clearPending()
		pending = nil
	end

	function KeyGate.GetPending()
		return pending and { id = pending.id, gameKey = pending.gameKey } or nil
	end

	function KeyGate.CancelPending()
		clearPending()
		return true
	end

	-- 검증 성공 직후 한 번만 호출: 보류된 실행이 아직 유효하면 돌려줍니다.
	local function takePending()
		if not pending then return nil end
		local id, gameKey = pending.id, pending.gameKey
		pending = nil
		if gameKey ~= currentGameKey() then
			return nil -- 게임이 바뀌었으면 버림
		end
		return id
	end

	-- 응답이 늦을 때 UI 를 막지 않도록 검증을 별도 스레드에서 돌립니다.
	local function spawn(fn)
		if type(task) == "table" and type(task.spawn) == "function" then
			task.spawn(fn)
			return true
		end
		if type(coroutine) == "table" and coroutine.create then
			local co = coroutine.create(fn)
			local ok, err = coroutine.resume(co)
			return ok, err
		end
		fn()
		return true
	end

	local onResolved -- UI 가 붙이면 결과 후처리(보류 실행·알림)를 여기로 받습니다.

	function KeyGate.SetOnResolved(fn) onResolved = fn end

function KeyGate.SubmitAsync(key, onDone)
		if busy then
			return "checking", "Already checking"
		end
		local k = tostring(key or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if k == "" then
			setStatus("denied", "Enter your key")
			return "denied", status.message
		end
		busy = true
		requestGeneration = requestGeneration + 1
		local generation = requestGeneration
		checkStartedAt = now()
		setStatus("checking", "Checking your key…")

		local timeoutSeconds = tonumber(CONFIG.requestTimeoutSec) or 10
		local function onTimeout()
			if generation ~= requestGeneration or not busy then return end
			requestGeneration = requestGeneration + 1
			busy = false
			checkStartedAt = nil
			token, expiresAt = nil, nil
			clearPending()
			setStatus("network_error", "The key check timed out. Please try again.")
			if onResolved then pcall(onResolved, KeyGate.GetStatus(), false) end
			if onDone then pcall(onDone, status.state, status.message) end
		end
		local timeoutScheduled = false
		if type(task) == "table" and type(task.delay) == "function" then
			timeoutScheduled = pcall(task.delay, timeoutSeconds, onTimeout)
		end
		if not timeoutScheduled and type(delay) == "function" then
			timeoutScheduled = pcall(delay, timeoutSeconds, onTimeout)
		end

		spawn(function()
			local provider = Providers[CONFIG.mode] or Providers.server
			local result, state, message = provider(k)
			if generation ~= requestGeneration then return end
			busy = false
			checkStartedAt = nil

			if result then
				token, expiresAt = result.token, result.expiresAt
					setStatus("active", "Key verified", expiresAt)
				local pid = takePending()
				if pid ~= nil then
					pcall(function() HubCore.RunScript(pid) end) -- 게이트는 이미 열려 있음
				end
				if onResolved then pcall(onResolved, KeyGate.GetStatus(), true) end
				if onDone then pcall(onDone, "active", status.message) end
				return
			end
			token, expiresAt = nil, nil
			clearPending()
			setStatus(state or "denied", message or "Key check failed")
			if onResolved then pcall(onResolved, KeyGate.GetStatus(), false) end
			if onDone then pcall(onDone, status.state, status.message) end
		end)
		return "checking", status.message
	end

	-- ---------- [7] 실행 경계 (자동·수동 모두 이 한 곳을 통과) ----------
	-- HubCore.RunScript 를 감싸므로 HubKing.RunFeature 와 탭 실행 버튼이 함께 보호됩니다.
	function KeyGate.Install(core)
		if type(core) ~= "table" or type(core.RunScript) ~= "function" then
			return false, "Could not attach the gate: HubCore is missing"
		end
		if core.__keyGateInstalled then
			return true, "Already attached"
		end
		local original = core.RunScript
		core.__keyGateInstalled = true
		core.RunScript = function(id)
			if status.state == "checking" then
				-- 한 번만 보류 (연속 클릭은 중복 보류하지 않음)
				if pending == nil then
					pending = { id = id, gameKey = currentGameKey(), at = now() }
				end
				if onBlocked then
					pcall(onBlocked, KeyGate.GetStatus())
				end
				return false, "Checking your key. It will run once when verified."
			end
			if KeyGate.IsOpen() then
				return original(id)
			end
			-- 미인증: 누른 기능을 한 번만 기억 (확인되면 한 번 실행)
			if pending == nil and status.state ~= "misconfigured" then
				pending = { id = id, gameKey = currentGameKey(), at = now() }
			end
			if onBlocked then
				pcall(onBlocked, KeyGate.GetStatus())
			end
			return false, "Access key required. Verify it in the 'Access / Key' tab."
		end
		return true
	end

	-- ---------- [8] Rayfield UI: '접근/키' 탭 ----------
	-- buildUI 안에서 KeyGate.AttachToWindow(Window) 한 줄로 붙입니다.
	function KeyGate.AttachToWindow(Window)
		if type(Window) ~= "table" or type(Window.CreateTab) ~= "function" then
			return false
		end
		local tab = Window:CreateTab("Access / Key")
		tab:CreateSection("Access key status")

		local function line()
			local st = KeyGate.GetStatus()
			if st.state == "active" then
				local left = math.max(0, (st.expiresAt or now()) - now())
				return ("Verified · %d min left"):format(math.floor(left / 60))
			elseif st.state == "checking" then
				local el = KeyGate.CheckElapsed()
				if el and el >= 8 then
					return ("Slow response · waiting %ds · please check again shortly"):format(el)
				end
				return "Checking…"
			elseif st.state == "off" then
				return "Key verification off (dev mode · execution allowed) · set releaseMode = true before release"
			elseif st.state == "rate_limited" then
				return "Too many attempts · please try again shortly"
			elseif st.state == "expired" then
				return "Expired · please verify again"
			elseif st.state == "network_error" then
				return "Network error · please try again"
			elseif st.state == "misconfigured" then
				return "Configuration error · contact an admin"
			elseif st.state == "denied" then
				return "Denied · " .. tostring(st.message or "")
			end
			return "Key required · enter your key below"
		end

		local function notify(title, content, duration)
			if notifier then
				pcall(notifier, title, content, duration)
			end
		end

		local stateParagraph = nil
		local function refresh()
			local text = line()
			if stateParagraph and type(stateParagraph.Set) == "function" then
				pcall(function() stateParagraph:Set(text) end)
			end
			return text
		end

		-- Rayfield 버전에 따라 CreateParagraph 반환값이 없을 수 있어 안전하게 감쌉니다.
		pcall(function()
			stateParagraph = tab:CreateParagraph({ Title = "Current status", Content = line() })
		end)
		if not stateParagraph then
			tab:CreateSection("Current status · " .. line())
		end

		KeyGate.SetOnChange(function() refresh() end)

		-- script_key 자동 인증 결과가 있으면 한 번만 알립니다
		if autoAuthNotice then
			notify("Access key", autoAuthNotice, 6)
			autoAuthNotice = nil
		end

		local keyInput = tab:CreateInput({
			Name = "Access key",
			PlaceholderText = "Paste the key you were issued",
			RemoveTextAfterFocusLost = false,
			Callback = function() end,
		})

		-- 확인 버튼: 검증은 별도 스레드에서 돌려 UI 를 막지 않습니다 (큐 리뷰 #369).
		-- 확인 중에는 눌러도 요청을 또 보내지 않고 안내만 합니다.
		tab:CreateButton({
			Name = "Verify key",
			Callback = function()
				if KeyGate.GetStatus().busy then
					notify("Verify key", "Still checking. Please wait a moment.", 3)
					refresh()
					return
				end
				local value = nil
				pcall(function() value = keyInput:Get() end)
				local state, message = KeyGate.SubmitAsync(value, function(finalState, finalMessage)
					if finalState == "active" then
						local p = KeyGate.GetPending()
						notify("Access key", p and "Verified. The feature you pressed was run once."
							or "Verified. You can run scripts now.", 4)
					elseif finalState == "network_error" or finalState == "rate_limited" then
						notify("Access key", tostring(finalMessage), 6)
					else
						notify("Access key failed", tostring(finalMessage), 6)
					end
					refresh()
				end)
				if state == "denied" then
					notify("Access key", tostring(message), 4)
				elseif state == "checking" then
					notify("Access key", "Checking… you can keep using the other tabs while you wait.", 3)
				end
				refresh()
			end,
		})

		tab:CreateButton({
			Name = "🔄 Check status again",
			Callback = function()
				local state, message = KeyGate.Begin()
				local p = KeyGate.GetPending()
				local extra = p and ("\n1 pending run (it will run once when verified).") or ""
				notify("Access key status", tostring(refresh() or message or state) .. extra, 4)
			end,
		})

		-- 광고형으로 전환했을 때만 보이는 버튼 (서버형에서는 숨김)
		if CONFIG.mode == "adlink" and CONFIG.adLinkUrl ~= "" then
			tab:CreateButton({
				Name = "🔗 Get a key",
				Callback = function()
					pcall(function()
						if setclipboard then
							setclipboard(CONFIG.adLinkUrl)
						end
					end)
					notify("Get key", "Link copied to clipboard. Open it in your browser to get a key.", 6)
				end,
			})
		end

		tab:CreateButton({
			Name = "Clear key",
				Callback = function()
					KeyGate.Clear()
					pcall(function()
						if keyInput and type(keyInput.Set) == "function" then keyInput:Set("") end
					end)
					notify("Access key", "Key cleared. Verify again to run features.", 4)
				end,
			})

		-- 실행이 막혔을 때 이 탭으로 안내
		KeyGate.SetOnBlocked(function(st)
			notify("Access key required", tostring(st and st.message or "Please verify your key") .. "\nYou can enter it in the 'Access / Key' tab.", 6)
		end)

		return true
	end

	-- ---------- [9] 설치 ----------
	if type(HubCore) == "table" then
		KeyGate.Install(HubCore)
	end
	if CONFIG.mode == "server" and CONFIG.verifyUrl ~= "" then
		-- v2.3.5: script_key 전역이 있으면 UI 입력 없이 바로 검증합니다.
		local globalKey = readGlobalKey()
		if globalKey then
			setStatus("need_key", "Auto-authenticating with script_key…")
			KeyGate.SubmitAsync(globalKey, function(finalState, finalMessage)
				if finalState == "active" then
					autoAuthNotice = "script_key auto-login complete · you can run scripts now."
				else
					autoAuthNotice = "script_key auto-login failed · " .. tostring(finalMessage or finalState)
				end
				if notifier then
					pcall(notifier, "Access key", autoAuthNotice, 6)
				end
			end)
		else
			setStatus("need_key", "Enter your key")
		end
	elseif CONFIG.verifyUrl == "" and CONFIG.mode == "server" then
		if CONFIG.releaseMode then
			setStatus("misconfigured", "Key verification server is not configured (build error)")
		else
			setStatus("off", "Key verification off (dev mode · execution allowed)")
		end
	else
		setStatus("need_key", "Enter your key")
	end
end
-- ===== [KEYGATE 섹션 끝] =====

-- ============================================================
-- [KING LEGACY 섹션] 킹피스(King Legacy) 1차 전용 기능 (2단계)
-- 100% 클라이언트 전용. 서버 명령·RemoteEvent 없음.
-- 등록한 스크립트 수가 HubGame 의 KING_LEGACY.scriptCount 로 그대로 연동됩니다.
-- ============================================================
local HubKing = {}

do
	local GAME_KEY   = "kinglegacy"
	local GAME_LABEL = "King Legacy"

	-- 1차 기능 목록. code 는 실행할 때 loadstring 으로 돌아가는 독립 코드입니다.
	local features = {
		{
			title = "King Legacy · Character Status",
			code = [==[
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local char = lp and lp.Character
local hum = char and char:FindFirstChildOfClass("Humanoid")
local root = char and char:FindFirstChild("HumanoidRootPart")
if not hum or not root then
	print("[King Legacy] Character not found (join the game, then run again)")
	return
end
local p = root.Position
print(("[King Legacy] Health %.0f/%.0f · Position %.0f, %.0f, %.0f"):format(hum.Health, hum.MaxHealth, p.X, p.Y, p.Z))
]==],
		},
		{
			title = "King Legacy · Server Player List",
			code = [==[
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local myRoot = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
local rows = {}
for _, plr in ipairs(Players:GetPlayers()) do
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local dist = "?"
	if myRoot and root then
		dist = ("%.0f m"):format((root.Position - myRoot.Position).Magnitude)
	end
	rows[#rows + 1] = ("%s%s · %s"):format(plr.Name, plr == lp and " (you)" or "", dist)
end
print(("[King Legacy] %d players in the server"):format(#rows))
print(table.concat(rows, "\n"))
]==],
		},
		{
			title = "King Legacy · Save Position",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
local lp = game:GetService("Players").LocalPlayer
local root = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
if not root then
	print("[King Legacy] Character not found")
	return
end
env.__SeoyulKingWaypoint = root.CFrame
local p = root.Position
print(("[King Legacy] Saved position: %.0f, %.0f, %.0f"):format(p.X, p.Y, p.Z))
]==],
		},
		{
			title = "King Legacy · Return to Saved Position",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
local cf = env.__SeoyulKingWaypoint
if not cf then
	print("[King Legacy] No saved position. Run 'Save Position' first.")
	return
end
local lp = game:GetService("Players").LocalPlayer
local root = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
if not root then
	print("[King Legacy] Character not found")
	return
end
local ok, err = pcall(function()
	root.CFrame = cf
end)
if ok then
	print("[King Legacy] Moved to the saved position (client-side only · the server may snap you back)")
else
	print("[King Legacy] Move failed: " .. tostring(err))
end
]==],
		},
		{
			title = "King Legacy · Set FOV to 90",
			code = [==[
local cam = workspace.CurrentCamera
if not cam then
	print("[King Legacy] Camera not found")
	return
end
cam.FieldOfView = 90
print("[King Legacy] FOV set to 90 (use 70 to restore the default)")
]==],
		},
		{
			title = "King Legacy · HUD (Players · FPS · PlaceId)",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
if env.__SeoyulKingHud then
	pcall(function()
		env.__SeoyulKingHud:Destroy()
	end)
	env.__SeoyulKingHud = nil
	print("[King Legacy] HUD off")
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local gui = Instance.new("ScreenGui")
gui.Name = "SeoyulKingHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
-- Executors like Xeno block CoreGui access, so fall back to PlayerGui.
do
	local attached = pcall(function()
		if type(gethui) == "function" then
			local h = gethui()
			if h then
				gui.Parent = h
				return
			end
		end
		gui.Parent = game:GetService("CoreGui")
	end)
	if not attached or gui.Parent == nil then
		pcall(function()
			local lp = game:GetService("Players").LocalPlayer
			local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
			if pg then
				gui.Parent = pg
			end
		end)
	end
	if gui.Parent == nil then
		print("[King Legacy] Could not attach the HUD (the executor may block CoreGui and PlayerGui)")
		return
	end
end
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(230, 60)
label.Position = UDim2.new(0, 12, 0, 12)
label.BackgroundTransparency = 0.35
label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
label.TextColor3 = Color3.fromRGB(255, 255, 255)
label.Font = Enum.Font.Code
label.TextSize = 14
label.TextXAlignment = Enum.TextXAlignment.Left
label.Text = "King Legacy HUD"
label.Parent = gui
env.__SeoyulKingHud = gui
local frames, acc = 0, 0
local conn = RunService.RenderStepped:Connect(function(dt)
	frames = frames + 1
	acc = acc + dt
	if acc < 0.5 then
		return
	end
	local fps = frames / acc
	frames, acc = 0, 0
	local count = #Players:GetPlayers()
	label.Text = ("King Legacy HUD\nPlayers %d · FPS %.0f\nPlaceId %s"):format(count, fps, tostring(game.PlaceId))
end)
gui.Destroying:Connect(function()
	pcall(function()
		conn:Disconnect()
	end)
end)
print("[King Legacy] HUD on (run again to turn it off)")
]==],
		},
	}

	local registered = {} -- { { id = n, title = "..." }, ... }
	local byId = {}
	local registeredOnce = false

	-- UI 가 읽는 목록 (읽기 전용 사본)
	function HubKing.GetFeatures()
		local out = {}
		for _, f in ipairs(registered) do
			out[#out + 1] = { id = f.id, title = f.title }
		end
		return out
	end

	-- UI 상태 표시용 한 덩어리 값
	function HubKing.GetUiSummary()
		return {
			gameKey     = GAME_KEY,
			displayName = GAME_LABEL,
			scriptCount = #registered,
			featureCount = #registered,
		}
	end

	function HubKing.GetGameKey()
		return GAME_KEY
	end

	function HubKing.GetDisplayName()
		return GAME_LABEL
	end

	-- id 로 기능 실행. (성공 여부, 메시지) 반환
	function HubKing.RunFeature(id)
		if not byId[id] then
			return false, "Unknown King Legacy feature id: " .. tostring(id)
		end
		return HubCore.RunScript(id)
	end

	-- HubCore 에 스크립트로 등록하고, 그 수를 HubGame 쪽 scriptCount 로 연동한다.
	function HubKing.Register()
		if registeredOnce then
			return #registered
		end
		for _, f in ipairs(features) do
			local id = HubCore.RegisterScript({
				title = f.title,
				game  = GAME_LABEL,
				code  = f.code,
			})
			if id then
				registered[#registered + 1] = { id = id, title = f.title }
				byId[id] = f
			end
		end
		registeredOnce = true
		HubGame.RegisterScriptCount(GAME_KEY, #registered)
		HubGame.ClearCache()
		return #registered
	end

	HubKing.Register()
end

-- [HUBLOADER 연동] 킹피스 모듈을 자동 로드 엔진에 등록합니다 (기본값 꺼짐).
-- AutoLoad 를 켜면 HubLoader 가 이 Load 를 1회 호출합니다.
function HubKing.Load(gameInfo)
	local count = HubKing.Register()
	if type(count) ~= "number" or count <= 0 then
		return false, "Could not register the King Legacy features"
	end
	return ("Loaded %d King Legacy features"):format(count)
end

local hubLoaderRegisterOk, hubLoaderRegisterMsg = HubLoader.Register("kinglegacy", HubKing)
-- ===== [KING LEGACY 섹션 끝] =====

-- ===== [UI 섹션] Rayfield 연결 =====
local ALL_CATEGORY = "All"
local FAV_CATEGORY = "Favorites"
local FAV_FILE = "seoyul_hub_favs.json"
local RECENT_FILE = "seoyul_hub_recent.json" -- 최근 실행 기억 (v2.3.2 UX)

-- "[3] FPS 한 번 측정 · 공통" 형태의 라벨을 만들고, 라벨에서 id를 다시 읽습니다.
local function makeLabel(entry)
	return ("[%d] %s · %s"):format(entry.id, entry.title, entry.game)
end

local function idFromLabel(label)
	if type(label) ~= "string" then
		return nil
	end
	local digits = string.match(label, "^%[(%d+)%]")
	if not digits then
		return nil
	end
	return tonumber(digits)
end

-- Rayfield 로더를 안전하게 불러옵니다. 실패하면 (nil, 이유)를 돌려줍니다.
local function loadRayfield()
	if type(loadstring) ~= "function" then
		return nil, "This executor has no loadstring"
	end
	if type(game.HttpGet) ~= "function" and type(game.HttpGetAsync) ~= "function" then
		return nil, "This executor has no game:HttpGet"
	end
	-- 제노 등 일부 실행기는 게임 로드 전에 HttpGet 을 부르면 브릿지가 죽습니다.
	Compat.waitGameLoaded(15)

	local urls = { RAYFIELD_URL }
	for _, u in ipairs(RAYFIELD_MIRRORS) do
		urls[#urls + 1] = u
	end

	local errors = {}
	for _, url in ipairs(urls) do
		local source, httpErr = Compat.httpGet(url, true)
		if type(source) == "string" and #source >= 500 then
			local loader, compileError = loadstring(source)
			if loader then
				local okRun, result = pcall(loader)
				if okRun and type(result) == "table" and type(result.CreateWindow) == "function" then
					return result
				end
				errors[#errors + 1] = url .. " → " .. (okRun and "did not return a Rayfield object" or tostring(result))
			else
				errors[#errors + 1] = url .. " → compile failed: " .. tostring(compileError)
			end
		else
			errors[#errors + 1] = url .. " → " .. tostring(httpErr or "could not download the Rayfield source")
		end
	end
	return nil, table.concat(errors, " / ")
end

local function buildUI(Rayfield)
	-- ---------- 게임 감지 + 스코프 (v2.1.0) ----------
	-- 탭을 만들기 전에 감지 결과를 스코프에 적용해야 GetScripts/GetCategories 가 반영됩니다.
	HubGame.ApplyDetectedScope()
	local detected = HubGame.GetCurrent()
	local uiState = HubGame.GetUiState()

	-- ---------- 공통 도우미 ----------
	local hubSettings = {
		notifyResults = true, -- 실행 성공/검색 결과 알림
		saveFavorites = true, -- writefile/readfile 지원 실행기에서 즐겨찾기 저장
	}

	local function notify(title, content, duration)
		pcall(function()
			Rayfield:Notify({
				Title = tostring(title),
				Content = tostring(content),
				Duration = duration or 5,
			})
		end)
	end

	-- 실행 성공·검색 결과처럼 잦은 알림만 설정으로 끕니다. 실패/오류 알림은 항상 표시.
	local function notifyResult(title, content, duration)
		if not hubSettings.notifyResults then
			return
		end
		notify(title, content, duration)
	end

	local function allEntries()
		return HubCore.GetScripts(ALL_CATEGORY, "")
	end

	local function findEntry(id)
		for _, entry in ipairs(allEntries()) do
			if entry.id == id then
				return entry
			end
		end
		return nil
	end

	local function favoriteCount()
		return #HubCore.GetScripts(FAV_CATEGORY, "")
	end

	local function cleanupSummary(steps)
		if type(steps) ~= "table" then
			return tostring(steps)
		end
		return table.concat(steps, " · ")
	end

	-- Rayfield 버전에 CreateParagraph 가 없어도 창이 죽지 않게 감쌉니다 (없으면 섹션 문구로 대체).
	local function addParagraph(tab, title, content)
		if type(tab.CreateParagraph) == "function" then
			local ok = pcall(function()
				tab:CreateParagraph({ Title = tostring(title), Content = tostring(content) })
			end)
			if ok then
				return true
			end
		end
		local okFallback = pcall(function()
			tab:CreateSection(tostring(title) .. " · " .. tostring(content))
		end)
		return okFallback
	end

	-- ---------- 창 생성 ----------
	local Window = Rayfield:CreateWindow({
		Name = "PickleHub",
		LoadingTitle = "PickleHub",
		LoadingSubtitle = "Script Hub · Rayfield UI",
		ConfigurationSaving = {
			Enabled = false, -- 파일 시스템을 지원하지 않는 실행기에서도 에러가 나지 않게 끔
		},
		Discord = {
			Enabled = false,
		},
		KeySystem = false,
	})

	-- v2.3.6 실기 수정: 창이 실제로 만들어진 직후 진행률을 한 칸 올립니다.
	-- 아래 키 탭·탭 생성이 오래 걸려도 65% 에서 멈춘 것처럼 보이지 않습니다.
	IntroSplash.SetProgress(75, "Building the interface...")

	-- [KEYGATE] '접근/키' 탭 연결 (Rayfield UI)
	-- v2.3.5: 키 탭 알림이 실제로 보이도록 Rayfield 알림을 연결합니다
	if type(KeyGate) == "table" and type(KeyGate.SetNotifier) == "function" then
		KeyGate.SetNotifier(function(title, content, duration) notify(title, content, duration) end)
	end
	pcall(KeyGate.AttachToWindow, Window)

	-- ---------- [v2.3.2 UX] 최근 실행 기억 + 중복 실행 방지 ----------
	local lastRun = nil -- { id, title, ok, ts }
	local runningAt = {} -- id -> os.clock() (같은 버튼 연타 방지)

	local function jsonSafe(text)
		local out = tostring(text or "")
		out = out:gsub("\\", " "):gsub('"', "'"):gsub("[%c]", " ")
		return out
	end

	local function persistLastRun()
		if not lastRun or type(writefile) ~= "function" then
			return
		end
		pcall(writefile, RECENT_FILE, ('{"id":%d,"title":"%s","ok":%s,"ts":%d}'):format(
			lastRun.id, jsonSafe(lastRun.title), lastRun.ok and "true" or "false", lastRun.ts or 0))
	end

	local function restoreLastRun()
		if type(readfile) ~= "function" then
			return
		end
		if type(isfile) == "function" then
			local okCheck, exists = pcall(isfile, RECENT_FILE)
			if okCheck and not exists then
				return
			end
		end
		local okRead, content = pcall(readfile, RECENT_FILE)
		if not okRead or type(content) ~= "string" or content == "" then
			return
		end
		local id = tonumber(string.match(content, '"id"%s*:%s*(%d+)') or "")
		if not id then
			return
		end
		lastRun = {
			id = id,
			title = tostring(string.match(content, '"title"%s*:%s*"([^"]*)"') or ("id " .. tostring(id))),
			ok = (string.match(content, '"ok"%s*:%s*(%a+)') == "true"),
			ts = tonumber(string.match(content, '"ts"%s*:%s*(%d+)') or "") or 0,
		}
	end

	-- 첫 실행 1회 안내
	-- 파일 저장이 되는 실행기: 파일에 기록해 정말 한 번만.
	-- 파일 API 가 없는 실행기: 세션 메모리에만 기록해 한 세션에 한 번.
	local ONBOARD_FILE = "seoyul_hub_onboard.json"
	local onboardSeenInSession = false
	local function hasFileApi()
		return type(readfile) == "function" and type(writefile) == "function"
	end
	local function isFirstRun()
		if hasFileApi() then
			if type(isfile) == "function" then
				local okCheck, exists = pcall(isfile, ONBOARD_FILE)
				if okCheck and exists then
					return false
				end
				return true
			end
			local okRead, content = pcall(readfile, ONBOARD_FILE)
			if okRead and type(content) == "string" and content ~= "" then
				return false
			end
			return true
		end
		return not onboardSeenInSession
	end

	local function markFirstRunSeen()
		onboardSeenInSession = true
		if hasFileApi() then
			pcall(writefile, ONBOARD_FILE, '{"seen":true}')
		end
	end

	restoreLastRun()

	local function runById(id)
		-- 같은 스크립트 연타 방지 (1.2초)
		local nowClock = os.clock()
		if runningAt[id] and (nowClock - runningAt[id]) < 1.2 then
			return false
		end
		runningAt[id] = nowClock

		local ok, message = HubCore.RunScript(id)
		local entry = findEntry(id)
		lastRun = {
			id = id,
			title = entry and entry.title or ("id " .. tostring(id)),
			ok = (ok == true),
			ts = os.time(),
		}
		persistLastRun()

		if ok then
			notifyResult("Run complete", message, 4)
		else
			notify("Run failed", message, 8)
		end
		return ok
	end

	-- ---------- 즐겨찾기 상태 (여러 탭이 함께 씀) ----------
	local favoritesDropdown = nil
	local favoriteSelection = nil
	local favoriteToggles = {}
	local syncingFavorites = false

	local function refreshFavorites()
		local favorites = HubCore.GetScripts(FAV_CATEGORY, "")
		local labels = {}
		for _, entry in ipairs(favorites) do
			labels[#labels + 1] = makeLabel(entry)
		end

		if favoritesDropdown then
			favoritesDropdown:Refresh(labels)
			if #labels > 0 then
				favoritesDropdown:Set(labels[1])
				favoriteSelection = idFromLabel(labels[1]) -- 첫 항목을 바로 실행할 수 있게
			else
				favoriteSelection = nil
			end
		end

		syncingFavorites = true
		for id, toggle in pairs(favoriteToggles) do
			local entry = findEntry(id)
			if entry then
				pcall(function()
					toggle:Set(entry.isFavorite)
				end)
			end
		end
		syncingFavorites = false

		return #labels
	end

	-- ---------- 즐겨찾기 파일 저장 (writefile/readfile 은 지원 실행기에서만) ----------
	local function parseFavoriteIds(content)
		local ids = {}
		if type(content) ~= "string" then
			return ids
		end
		local arrayText = string.match(content, "%[(.-)%]")
		if not arrayText then
			return ids
		end
		for digits in string.gmatch(arrayText, "%d+") do
			local id = tonumber(digits)
			if id then
				ids[#ids + 1] = id
			end
		end
		return ids
	end

	local function applyFavoriteIds(ids)
		local wanted = {}
		for _, id in ipairs(ids) do
			wanted[id] = true
		end
		for _, entry in ipairs(allEntries()) do
			local want = wanted[entry.id] == true
			if entry.isFavorite ~= want then
				HubCore.ToggleFavorite(entry.id)
			end
		end
	end

	local function saveFavorites(quiet)
		if not hubSettings.saveFavorites then
			return false, "Favorite file saving is off"
		end
		if type(writefile) ~= "function" then
			return false, "This executor has no writefile (favorites last for this session only)"
		end

		local parts = {}
		for _, entry in ipairs(HubCore.GetScripts(FAV_CATEGORY, "")) do
			parts[#parts + 1] = tostring(entry.id)
		end
		local content = ('{"version":2,"favorites":[%s]}'):format(table.concat(parts, ","))

		local ok, err = pcall(writefile, FAV_FILE, content)
		if not ok then
			return false, "Could not save favorites: " .. tostring(err)
		end
		if not quiet then
			notify("Favorites saved", ("Saved %d to %s"):format(#parts, FAV_FILE), 5)
		end
		return true, ("%d saved"):format(#parts)
	end

	local function loadFavorites(quiet)
		if not hubSettings.saveFavorites then
			return false, "Favorite file saving is off"
		end
		if type(readfile) ~= "function" then
			return false, "This executor has no readfile (favorites last for this session only)"
		end
		if type(isfile) == "function" then
			local okCheck, exists = pcall(isfile, FAV_FILE)
			if okCheck and not exists then
				return false, "No saved favorites file yet"
			end
		end

		local ok, content = pcall(readfile, FAV_FILE)
		if not ok or type(content) ~= "string" or content == "" then
			return false, "Could not read the favorites file"
		end

		local ids = parseFavoriteIds(content)
		applyFavoriteIds(ids)
		refreshFavorites()
		if not quiet then
			notify("Favorites loaded", ("Loaded %d"):format(favoriteCount()), 5)
		end
		return true, ("%d loaded"):format(favoriteCount())
	end

	local function setFavorite(id, value)
		local entry = findEntry(id)
		if not entry then
			notify("Favorites", "No such script (id " .. tostring(id) .. ")", 5)
			return
		end

		local want = (value == true)
		if entry.isFavorite ~= want then
			HubCore.ToggleFavorite(id)
			entry = findEntry(id) or entry
		end

		local title = entry.title
		local nowFavorite = entry.isFavorite
		refreshFavorites()
		pcall(function()
			saveFavorites(true)
		end)
		if nowFavorite then
			notify("Added to favorites", ("%s · %d favorite(s)"):format(title, favoriteCount()), 4)
		else
			notify("Removed from favorites", ("%s · %d favorite(s)"):format(title, favoriteCount()), 4)
		end
	end

	local function toggleFavorite(id)
		local entry = findEntry(id)
		if not entry then
			notify("Favorites", "No such script (id " .. tostring(id) .. ")", 5)
			return
		end
		setFavorite(id, not entry.isFavorite)
	end

	-- ---------- 0) 현재 게임 상태 (4분기 공용) ----------
	local BADGE_ICON = { green = "🟢", yellow = "🟡", gray = "⚪", red = "🔴" }

	-- [지원 게임 보기] 읽기 전용 목록 (상태와 상관없이 항상 같은 내용)
	local function showSupportedGames()
		local lines = {}
		for _, def in ipairs(HubGame.GetSupportedGames()) do
			lines[#lines + 1] = ("%s · UniverseId %s"):format(def.displayName, tostring(def.universeId))
		end
		if #lines == 0 then
			lines[1] = "No supported games registered yet"
		end
		notify("Supported games", table.concat(lines, "\n"), 8)
	end

	-- ---------- 1) 홈 탭: 현재 게임 상태 + 검색 ----------
	local HomeTab = Window:CreateTab("Home")
	HomeTab:CreateSection((BADGE_ICON[uiState.badge] or "•") .. " " .. uiState.label)
	if uiState.message then
		addParagraph(HomeTab, "Note", uiState.message)
	end
	-- ---------- 자동 로드(HubLoader) 상태 표시 ----------
	-- Rayfield 의 CreateParagraph 는 내용을 나중에 갱신할 수 없어서,
	-- 처음 상태는 문단으로 보여 주고 이후 상태는 [자동 로드 상태] 버튼으로 확인합니다.
	local function loaderStateLine()
		local st = HubLoader.GetStatus()
		local text
		if st.state == "loaded" then
			text = "Auto Load on · loaded"
		elseif st.state == "failed" then
			text = "Auto Load failed — " .. tostring(st.message or "")
		elseif st.state == "unregistered" then
			text = "Auto Load on · no module registered for this game yet"
		elseif st.state == "unsupported" then
			text = "Auto Load · supported games only"
		elseif st.enabled then
			text = "Auto Load on"
		else
			text = "Auto Load off (turn it on in Settings)"
		end
		return text
	end

	addParagraph(HomeTab, "Auto Load", loaderStateLine())
	HomeTab:CreateButton({
		Name = "🔄 Check Auto Load status",
		Callback = function()
			notify("Auto Load status", loaderStateLine(), 5)
		end,
	})
	HomeTab:CreateButton({
		Name = "🎮 Supported games",
		Callback = showSupportedGames,
	})

	-- ---------- [v2.3.2 UX] 최근 실행 + 첫 사용 안내 ----------
	HomeTab:CreateSection("Quick start")
	local function lastRunLine()
		if not lastRun then
			return "No scripts run yet"
		end
		local when = (lastRun.ts and lastRun.ts > 0) and os.date("%m/%d %H:%M", lastRun.ts) or "this session"
		return ("%s %s · %s"):format(lastRun.ok and "✅" or "⚠️", lastRun.title, when)
	end

	addParagraph(HomeTab, "Last run", lastRunLine())
	HomeTab:CreateButton({
		Name = "🔁 Run the last script again",
		Callback = function()
			if not lastRun then
				notify("No last run", "No scripts run yet. Pick one from the list below.", 4)
				return
			end
			local entry = findEntry(lastRun.id)
			if not entry then
				notify("Last run", "Could not find the last script (the list may have changed)", 5)
				return
			end
			runById(lastRun.id)
		end,
	})

	if isFirstRun() then
		HomeTab:CreateSection("First time? It takes three steps")
		addParagraph(HomeTab, "Step 1", "Pick a script from the 'Search results' list above")
		addParagraph(HomeTab, "Step 2", "Press '▶ Run selected script'")
		addParagraph(HomeTab, "Step 3", "Star the ones you use often and run them from the 'Favorites' tab")
		markFirstRunSeen()
	end

	HomeTab:CreateSection("Search scripts")

	local searchQuery = ""
	local searchSelectedId = nil
	local searchDropdown = nil
	local searchInput = nil

	local initialLabels = {}
	for _, entry in ipairs(allEntries()) do
		initialLabels[#initialLabels + 1] = makeLabel(entry)
	end

	local function refreshSearchResults(announce)
		local results = HubCore.GetScripts(ALL_CATEGORY, searchQuery)
		local labels = {}
		for _, entry in ipairs(results) do
			labels[#labels + 1] = makeLabel(entry)
		end

		if searchDropdown then
			searchDropdown:Refresh(labels)
			if #labels > 0 then
				searchDropdown:Set(labels[1])
				-- [v2.3.2 UX] 화면에 첫 항목이 보이는데 '선택 없음'이던 문제 수정
				searchSelectedId = idFromLabel(labels[1])
			else
				searchSelectedId = nil
			end
		end

		if announce then
			if #labels == 0 then
				notifyResult("No results", ("No scripts match '%s'"):format(searchQuery), 5)
			else
				notifyResult("Search results", ("Found %d. Pick one from the list to run."):format(#labels), 4)
			end
		end

		return #labels
	end

	searchDropdown = HomeTab:CreateDropdown({
		Name = "Search results",
		Options = initialLabels,
		MultipleOptions = false,
		Callback = function(value)
			local label = value
			if type(value) == "table" then
				label = value[1]
			end
			searchSelectedId = idFromLabel(label)
		end,
	})
	if #initialLabels > 0 then
		searchDropdown:Set(initialLabels[1])
		searchSelectedId = idFromLabel(initialLabels[1]) -- 첫 항목을 바로 실행할 수 있게
	end

	searchInput = HomeTab:CreateInput({
		Name = "Search",
		PlaceholderText = "Title or game name (empty shows all)",
		CurrentValue = "",
		RemoveTextAfterFocusLost = false,
		Callback = function(text)
			searchQuery = text or ""
			refreshSearchResults(true)
		end,
	})

	HomeTab:CreateButton({
		Name = "▶ Run selected script",
		Callback = function()
			if not searchSelectedId then
				notify("Nothing selected", "Pick a script from the 'Search results' list first", 5)
				return
			end
			runById(searchSelectedId)
		end,
	})

	HomeTab:CreateButton({
		Name = "Clear search (show all)",
		Callback = function()
			pcall(function()
				searchInput:Set("")
			end)
			searchQuery = ""
			refreshSearchResults(false)
			notify("Showing all", ("Showing all %d scripts"):format(#allEntries()), 4)
		end,
	})

	HomeTab:CreateSection("Help")
	HomeTab:CreateButton({
		Name = "Hub info (version " .. HUB_VERSION .. ")",
		Callback = function()
			notify(
				"PickleHub",
				("v%s · %d total · %d favorite(s)"):format(HUB_VERSION, #allEntries(), favoriteCount()),
				6
			)
		end,
	})

	-- ---------- 2) 전체 + 게임별 탭 ----------
	-- 탭 이름은 HubCore.GetCategories() 가 돌려주는 목록만 그립니다 (UI 에 게임 탭을 박아 두지 않음).
	local createdCategoryTabs = {}
	for _, category in ipairs(HubCore.GetCategories()) do
		if category ~= FAV_CATEGORY then
			createdCategoryTabs[category] = true
			local entries = HubCore.GetScripts(category, "")
			local tab = Window:CreateTab(category)
			tab:CreateSection((("%s scripts (%d)"):format(category, #entries)))

			if #entries == 0 then
				tab:CreateSection("No scripts registered")
			end

			for _, entry in ipairs(entries) do
				local id = entry.id
				local title = entry.title
				local gameName = entry.game

				tab:CreateButton({
					Name = ("▶ %s · %s"):format(title, gameName),
					Callback = function()
						runById(id)
					end,
				})

				tab:CreateButton({
					Name = ("☆ Toggle favorite · %s"):format(title),
					Callback = function()
						toggleFavorite(id)
					end,
				})
			end
		end
	end

	-- 지원 게임인데 전용 스크립트가 아직 없으면(준비 중) 게임 탭을 하나 열어 안내만 보여줍니다.
	-- (지원 게임 이름은 하드코딩하지 않고 감지 결과에서 가져옵니다. 'All'은 이 상태에서 이미 열려 있어요.)
	if uiState.kind == "supported_preparing" and detected.displayName and not createdCategoryTabs[detected.displayName] then
		local GameTab = Window:CreateTab(detected.displayName)
		GameTab:CreateSection(("%s scripts (coming soon)"):format(detected.displayName))
		addParagraph(GameTab, "Coming soon", uiState.message or "Game-specific scripts are coming soon.")
		GameTab:CreateButton({
			Name = "🎮 Supported games",
			Callback = showSupportedGames,
		})
	end

	-- ---------- 3) 즐겨찾기 탭 ----------
	local FavTab = Window:CreateTab(FAV_CATEGORY)
	FavTab:CreateSection("Run favorites")

	favoritesDropdown = FavTab:CreateDropdown({
		Name = "Favorite scripts",
		Options = {},
		MultipleOptions = false,
		Callback = function(value)
			local label = value
			if type(value) == "table" then
				label = value[1]
			end
			favoriteSelection = idFromLabel(label)
		end,
	})

	FavTab:CreateButton({
		Name = "▶ Run selected favorite",
		Callback = function()
			if not favoriteSelection then
				notify("No favorites", "Turn scripts on in 'Manage favorites' below and they appear here", 5)
				return
			end
			runById(favoriteSelection)
		end,
	})

	FavTab:CreateSection("Manage favorites (on / off)")
	for _, entry in ipairs(allEntries()) do
		local id = entry.id
		favoriteToggles[id] = FavTab:CreateToggle({
			Name = ("%s · %s"):format(entry.title, entry.game),
			CurrentValue = entry.isFavorite,
			Callback = function(value)
				if syncingFavorites then
					return
				end
				setFavorite(id, value == true)
			end,
		})
	end

	-- 저장 파일이 있으면 시작할 때 즐겨찾기를 복원합니다. (미지원 실행기는 조용히 넘어감)
	pcall(function()
		loadFavorites(true)
	end)

	refreshFavorites()

	-- ---------- 4) 유틸 탭 ----------
	local UtilTab = Window:CreateTab("Utilities")
	UtilTab:CreateSection("Character movement")

	local walkSlider = UtilTab:CreateSlider({
		Name = "WalkSpeed",
		Range = { 16, 150 },
		Increment = 1,
		Suffix = "",
		CurrentValue = 16,
		Callback = function(value)
			if HubUtil.IsCleaning() then
				return
			end
			local ok, message = HubUtil.SetWalkSpeed(value)
			if not ok then
				notify("WalkSpeed", message, 6)
			end
		end,
	})

	local jumpSlider = UtilTab:CreateSlider({
		Name = "JumpPower",
		Range = { 50, 250 },
		Increment = 1,
		Suffix = "",
		CurrentValue = 50,
		Callback = function(value)
			if HubUtil.IsCleaning() then
				return
			end
			local ok, message = HubUtil.SetJumpPower(value)
			if not ok then
				notify("JumpPower", message, 6)
			end
		end,
	})

	local infiniteToggle = UtilTab:CreateToggle({
		Name = "Infinite jump",
		CurrentValue = false,
		Callback = function(value)
			if HubUtil.IsCleaning() then
				return
			end
			local ok, message = HubUtil.SetInfiniteJump(value == true)
			if ok then
				notify("Infinite jump", message, 4)
			else
				notify("Infinite jump failed", message, 6)
			end
		end,
	})

	UtilTab:CreateSection("Graphics")
	UtilTab:CreateButton({
		Name = "⚡ FPS boost (set parts to SmoothPlastic)",
		Callback = function()
			local ok, message = HubUtil.FpsBoost()
			if ok then
				notify("FPS boost", message, 5)
			else
				notify("FPS boost failed", message, 6)
			end
		end,
	})

	UtilTab:CreateSection("Restore")
	UtilTab:CreateButton({
		Name = "♻ Restore everything (Cleanup)",
		Callback = function()
			local ok, steps = HubUtil.Cleanup()
			if ok then
				notify("Restore complete", cleanupSummary(steps), 7)
			else
				notify("Restore failed", cleanupSummary(steps), 7)
			end
		end,
	})

	-- Cleanup 때 유틸 UI 도 기본값으로 돌립니다. (등록 순서상 가장 먼저 실행됨)
	HubUtil.OnCleanup(function()
		pcall(function()
			walkSlider:Set(16)
		end)
		pcall(function()
			jumpSlider:Set(50)
		end)
		pcall(function()
			infiniteToggle:Set(false)
		end)
		return "Utilities UI reset to defaults"
	end)

	-- ---------- 5) 설정 탭 ----------
	local SettingsTab = Window:CreateTab("Settings")

	SettingsTab:CreateSection("Notifications")
	SettingsTab:CreateToggle({
		Name = "Run result notifications",
		CurrentValue = true,
		Callback = function(value)
			hubSettings.notifyResults = (value == true)
			if hubSettings.notifyResults then
				notify("Notifications", "Run and search result notifications on", 4)
			else
				notify("Notifications", "Run and search result notifications off (failure alerts still show)", 5)
			end
		end,
	})

	-- ---------- 자동 로드 (HubLoader 연동 · 2단계 UI) ----------
	SettingsTab:CreateSection("Auto Load (supported games only)")
	local autoLoadToggle
	local revertingToggle = false

	-- 한글은 UTF-8 3바이트라 바이트로 자르면 깨집니다. 문자 단위로 자릅니다.
	local function truncateChars(text, maxChars)
		local out, n = {}, 0
		for ch in string.gmatch(text, "[\1-\127\194-\244][\128-\191]*") do
			n = n + 1
			if n > maxChars then
				return table.concat(out) .. "…"
			end
			out[#out + 1] = ch
		end
		return text
	end

	local function failText(reason)
		local r = truncateChars(tostring(reason or "unknown error"), 60)
		return "Load failed. Common utilities and manual runs still work. (" .. r .. ")"
	end

	autoLoadToggle = SettingsTab:CreateToggle({
		Name = "Auto-load the game module",
		CurrentValue = HubLoader.IsEnabled(),
		Flag = "AutoLoad",
		Callback = function(value)
			if revertingToggle then
				return
			end

			-- 미지원/판별 실패 게임에서는 켜지 않음
			local cur = HubGame.GetCurrent()
			if value == true and cur.state ~= "supported" then
				notify("Auto Load", "Supported games only.", 4)
				-- 화면 토글과 로더 상태를 함께 꺼짐으로 맞춥니다 (한쪽만 꺼지면 다음 판정이 어긋납니다)
				pcall(HubLoader.SetEnabled, false)
				revertingToggle = true
				pcall(function() autoLoadToggle:Set(false) end)
				revertingToggle = false
				return
			end

			-- SetEnabled 의 첫 반환값은 "성공 여부"가 아니라 state == "loaded" 입니다.
			-- (끌 때·미지원·미등록에서도 false) 그래서 성공 판단은 GetStatus().state 로만 합니다.
			local ok = pcall(HubLoader.SetEnabled, value == true)
			if not ok then
				notify("Auto Load failed", failText("SetEnabled call error"), 6)
				return
			end

			local st = HubLoader.GetStatus()
			if value == true then
				if st.state == "loaded" then
					notify("Auto Load", tostring(st.message or "Game module loaded."), 4)
				elseif st.state == "unregistered" then
					notify("Auto Load", "No module registered for this game yet.", 4)
				elseif st.state == "failed" then
					notify("Auto Load failed", failText(st.message), 6)
				elseif st.state == "unsupported" then
					notify("Auto Load", "Supported games only.", 4)
					pcall(HubLoader.SetEnabled, false)
					revertingToggle = true
					pcall(function() autoLoadToggle:Set(false) end)
					revertingToggle = false
				end
			else
				notify("Auto Load", "Auto Load off. Already loaded modules stay active.", 4)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "Retry Auto Load",
		Callback = function()
			local st = HubLoader.GetStatus()
			if st.state ~= "failed" then
				notify("Auto Load", "Nothing to retry.", 3)
				return
			end
			HubLoader.SetEnabled(false)
			local ok = pcall(HubLoader.SetEnabled, true)
			local after = HubLoader.GetStatus()
			if not ok then
				notify("Auto Load failed", failText("SetEnabled call error"), 6)
				return
			end
			if after.state == "loaded" then
				notify("Auto Load", tostring(after.message or "Game module loaded."), 4)
			else
				notify("Auto Load failed", failText(after.message), 6)
			end
		end,
	})

	SettingsTab:CreateSection("Save favorites to a file (supported executors)")
	SettingsTab:CreateToggle({
		Name = "Save favorites to a file",
		CurrentValue = true,
		Callback = function(value)
			hubSettings.saveFavorites = (value == true)
			if hubSettings.saveFavorites then
				pcall(function()
					loadFavorites(true)
				end)
				pcall(function()
					saveFavorites(true)
				end)
				notify("Favorites saved", "File saving on (supported executors only)", 5)
			else
				notify("Favorites saved", "File saving off · favorites last for this session only", 5)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "Save favorites now",
		Callback = function()
			local ok, message = saveFavorites(false)
			if not ok then
				notify("Favorites saved", message, 6)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "Load saved favorites",
		Callback = function()
			local ok, message = loadFavorites(false)
			if not ok then
				notify("Favorites loaded", message, 6)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "Check file support",
		Callback = function()
			notify(
				"Check file support",
				("writefile: %s · readfile: %s · isfile: %s"):format(
					type(writefile) == "function" and "yes" or "no",
					type(readfile) == "function" and "yes" or "no",
					type(isfile) == "function" and "yes" or "no"
				),
				7
			)
		end,
	})

	SettingsTab:CreateSection("Close the hub (restore first)")
	SettingsTab:CreateButton({
		Name = "Closing the UI (auto Cleanup)",
		Callback = function()
			notify(
				"Closing the hub",
				"Pressing 'Close hub' restores WalkSpeed, JumpPower, infinite jump and part materials, then closes the window",
				7
			)
		end,
	})

	SettingsTab:CreateButton({
		Name = "🚪 Close hub (restore, then exit)",
		Callback = function()
			local ok, steps = HubUtil.Cleanup()
			notify(ok and "Restore complete" or "Restore failed", cleanupSummary(steps), 6)
			pcall(function()
				Rayfield:Destroy()
			end)
		end,
	})

	-- ---------- 시작 알림 (1회 · 감지 상태 한 줄 요약) ----------
	-- 모든 탭·토글이 만들어졌으니 마지막 한 칸 (85%) 을 올리고 알림을 띄웁니다.
	IntroSplash.SetProgress(85, "Finishing touches...")
	local startupLine
	if uiState.kind == "supported_ready" then
		startupLine = detected.displayName .. " — game scripts available"
	elseif uiState.kind == "supported_preparing" then
		startupLine = detected.displayName .. " — game scripts coming soon (common utilities available)"
	elseif uiState.kind == "unsupported" then
		startupLine = "Unsupported game — common utilities only"
	else
		startupLine = "Could not read game info — common utilities only"
	end
	-- 자동 로드 상태 한 토막 (지원 게임일 때만)
	if uiState.kind == "supported_ready" or uiState.kind == "supported_preparing" then
		local st = HubLoader.GetStatus()
		if st.state == "loaded" then
			startupLine = startupLine .. " · Auto Load loaded"
		elseif st.state == "failed" then
			startupLine = startupLine .. " · Auto Load failed"
		elseif st.enabled then
			startupLine = startupLine .. " · Auto Load on"
		else
			startupLine = startupLine .. " · Auto Load off (turn on in Settings)"
		end
	end

	notify(
		"PickleHub",
		("v%s · %s"):format(HUB_VERSION, startupLine),
		7
	)
end

-- ===== [실행] =====
-- 스플래시는 이미 Begin() 으로 떠서 대기 중입니다. 여기서 레이필드 다운로드 · 윈도우/탭 생성 · script_key 자동 인증까지
-- 실제로 끝낸 뒤에 Finish() 로 내립니다. 중간에 무슨 에러가 나도 pcall 로 받아 Finish() 를 반드시 부르므로
-- 화면이 초록색으로 멈추는 일이 없습니다.
local okBoot, bootError = pcall(function()
	IntroSplash.SetProgress(30, "Loading PickleHub...")
	local Rayfield, loadError = loadRayfield()

	if Rayfield then
		IntroSplash.SetProgress(65, "Building the interface...")
		local okBuild, buildError = pcall(buildUI, Rayfield)
		if not okBuild then
			warn("[PickleHub] UI build failed: " .. tostring(buildError))
			pcall(function()
				Rayfield:Notify({
					Title = "Hub UI error",
					Content = tostring(buildError),
					Duration = 8,
				})
			end)
		end
		-- v2.3.6 실기 수정 3: buildUI(Rayfield) 가 끝나면 창은 이미 만들어졌지만 화면에 그려지기까지는
		-- 한두 프레임이 더 걸립니다. 95% 를 잠깐 보여 주며 그 프레임을 기다린 뒤 스플래시를 걷어,
		-- 스플래시가 사라진 자리에 허브 창이 이미 떠 있게 합니다 (예전엔 100% 만 찍고 먼저 사라졌습니다).
		IntroSplash.SetProgress(95, "Almost ready...")
		Compat.sleep(0.15)
	else
		warn("[PickleHub] Could not load the Rayfield UI: " .. tostring(loadError))
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {
				Title = "PickleHub",
				Text = "Rayfield UI failed to load · check the console (F9) for details",
				Duration = 8,
			})
		end)
	end
end)
if not okBoot then
	warn("[PickleHub] hub start failed: " .. tostring(bootError))
end

-- 로드가 끝났으니 (또는 에러가 났으니) 스플래시를 내립니다. 실패해도 허브는 그대로 뜹니다.
pcall(IntroSplash.Finish)
