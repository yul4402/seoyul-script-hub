--[[
	서율 컴퍼니 스크립트 허브 / Seoyul Company Script Hub (v2.2.0)
	- 100% 클라이언트 실행기 전용: 서버 명령, RemoteEvent를 쓰지 않습니다.
	- 위쪽 [CORE 섹션] = 스크립트 데이터 + 안전 실행 엔진 (loadstring + pcall) + 게임 모듈용 RegisterScript
	- 가운데 [UTIL 섹션] = 클라이언트 유틸 엔진 (걷기 속도·점프력·무한 점프·FPS 부스터·Cleanup)
	- 그 아래 [HubGame 섹션] = 게임 감지(PlaceId/UniverseId) + 스코프 필터 + 상태 4분기 + RegisterScriptCount
	- [HubLoader 섹션] = 게임 전용 모듈 자동 로드 (idle·disabled·unsupported·not_registered·failed·loaded)
	- [KING LEGACY 섹션] = 킹피스 전용 기능 6종 (HubKing · 자동 실행 없이 등록만)
	- 아래쪽 [UI 섹션] = Rayfield UI 연결 (홈 상태 표시, 자동 로드 토글·다시 시도, 탭, 검색, 즐겨찾기, 유틸, 설정, 알림)
	- 실행 방법(실행기 콘솔에 한 줄):
	  loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
]]

local HUB_VERSION = "2.2.0"
local RAYFIELD_URL = "https://sirius.menu/rayfield" -- Rayfield 공식 로더 (200 OK 확인됨)

-- ===== [CORE 섹션] 단일 파일 상단에 붙이세요 =====
-- 데이터 규격: { id, title, game, code, isFavorite }
local HubCore = {}

do
	local ALL_TAB = "전체"
	local FAV_TAB = "즐겨찾기"

	-- 샘플 스크립트 (내용은 모두 무해한 예시)
	local scripts = {
		{ id = 1, title = "Hello 출력", game = "공통",
		  code = 'print("Hello from HubCore!")', isFavorite = false },
		{ id = 2, title = "내 캐릭터 이름 출력", game = "공통",
		  code = 'print(game:GetService("Players").LocalPlayer.Name)', isFavorite = false },
		{ id = 3, title = "FPS 한 번 측정", game = "공통",
		  code = 'local dt = game:GetService("RunService").RenderStepped:Wait(); print(("FPS: %.0f"):format(1 / dt))',
		  isFavorite = false },
		{ id = 4, title = "Simulator 샘플", game = "Simulator",
		  code = 'print("Simulator 샘플: 여기에 코드를 넣으세요")', isFavorite = false },
		{ id = 5, title = "Obby 샘플", game = "Obby",
		  code = 'print("Obby 샘플: 여기에 코드를 넣으세요")', isFavorite = false },
	}

	local function findById(id)
		for _, entry in ipairs(scripts) do
			if entry.id == id then
				return entry
			end
		end
		return nil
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

	-- [2단계] 게임 전용 모듈이 스크립트를 등록할 때 쓸 다음 id.
	-- 기존 샘플 중 가장 큰 id 다음부터 채워 id 가 겹치지 않게 합니다.
	local nextId = 1
	for _, entry in ipairs(scripts) do
		if entry.id >= nextId then
			nextId = entry.id + 1
		end
	end

	-- UI 왼쪽 탭용: { "전체", "즐겨찾기", 게임별... }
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

	-- category: "전체" / "즐겨찾기" / 게임 이름 (nil이면 전체)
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
			return false, "존재하지 않는 id: " .. tostring(id)
		end
		entry.isFavorite = not entry.isFavorite
		return true, entry.isFavorite
	end

	-- [2단계] 게임 전용 모듈이 자기 스크립트를 등록할 때 씁니다.
	-- data = { title, game, code } → 등록된 id 반환 (실패 시 nil, 이유)
	function HubCore.RegisterScript(data)
		if type(data) ~= "table" or type(data.title) ~= "string" or type(data.code) ~= "string" then
			return nil, "RegisterScript: title·code 가 필요합니다"
		end
		local entry = {
			id = nextId,
			title = data.title,
			game = tostring(data.game or "공통"),
			code = data.code,
			isFavorite = false,
		}
		nextId = nextId + 1
		table.insert(scripts, entry)
		return entry.id
	end

	-- 등록된 전체 개수 (gameName 을 주면 그 게임 것만)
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

	-- pcall + loadstring 안전 실행. 항상 (성공 여부, 메시지) 반환, 에러가 나도 허브는 안 죽어요.
	function HubCore.RunScript(id)
		local entry = findById(id)
		if not entry then
			return false, "존재하지 않는 id: " .. tostring(id)
		end

		local ok, err = pcall(function()
			if type(loadstring) ~= "function" then
				error("이 환경에는 loadstring이 없어요", 0)
			end
			local fn, compileErr = loadstring(entry.code)
			if not fn then
				error("컴파일 실패: " .. tostring(compileErr), 0)
			end
			fn()
		end)

		if ok then
			return true, entry.title .. " 실행 완료"
		end
		return false, entry.title .. " 실행 실패: " .. tostring(err)
	end
end
-- ===== [CORE 섹션 끝] 아래에 UTIL + UI 섹션을 이어 붙이세요 =====

-- ===== [UTIL 섹션] 클라이언트 유틸 엔진 =====
-- 걷기 속도 · 점프력 · 무한 점프 · FPS 부스터를 켜고, Cleanup 으로 원래 값까지 되돌립니다.
-- 모든 함수는 (성공 여부, 메시지) 를 돌려주고, 실행기 환경 차이는 pcall 로 막습니다.
local HubUtil = {}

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
			return nil, nil, "LocalPlayer를 찾지 못했어요 (게임에 들어간 뒤 다시 시도하세요)"
		end

		local character = player.Character
		if not character then
			return player, nil, "캐릭터가 아직 없어요 (리스폰을 기다린 뒤 다시 시도하세요)"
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
			return player, nil, "Humanoid를 찾지 못했어요"
		end

		return player, humanoid
	end

	-- ---------- 걷기 속도 ----------
	local function applyWalk(humanoid, speed)
		if not humanoid then
			return false, "Humanoid가 없어요"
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
			return false, "WalkSpeed를 바꾸지 못했어요"
		end
		return true, ("걷기 속도 %.0f"):format(speed)
	end

	-- ---------- 점프력 ----------
	local function applyJump(humanoid, power)
		if not humanoid then
			return false, "Humanoid가 없어요"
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
			return false, "JumpPower를 바꾸지 못했어요"
		end
		return true, ("점프력 %.0f"):format(power)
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
		return ("걷기 속도 원복 %d개"):format(restored)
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
		return ("점프력 원복 %d개"):format(restored)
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
		return ("FPS 재질 원복 %d개"):format(restored)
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
			return "무한 점프 연결 해제"
		end
		return "무한 점프 이미 꺼짐"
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
			return "리스폰 연결 해제"
		end
		return "리스폰 연결 없음"
	end)

	-- ---------- 공개 API ----------
	function HubUtil.IsCleaning()
		return state.cleaning
	end

	function HubUtil.SetWalkSpeed(value)
		local speed = tonumber(value)
		if not speed then
			return false, "속도 값이 숫자가 아니에요"
		end
		if state.cleaning then
			return false, "원상복구 중에는 바꿀 수 없어요"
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
		local power = tonumber(value)
		if not power then
			return false, "점프력 값이 숫자가 아니에요"
		end
		if state.cleaning then
			return false, "원상복구 중에는 바꿀 수 없어요"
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
				return true, "무한 점프를 껐어요"
			end
			return true, "무한 점프는 이미 꺼져 있었어요"
		end

		if state.infinite.conn then
			return true, "무한 점프는 이미 켜져 있어요"
		end
		if state.cleaning then
			return false, "원상복구 중에는 켤 수 없어요"
		end

		local input = inputService()
		if not input or not input.JumpRequest then
			return false, "이 실행기에서는 UserInputService.JumpRequest를 쓸 수 없어요"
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
			return false, "무한 점프 연결에 실패했어요: " .. tostring(conn)
		end

		state.infinite.conn = conn
		return true, "무한 점프를 켰어요 (점프 버튼을 누를 때마다 한 번 더 점프)"
	end

	function HubUtil.FpsBoost()
		local okCall, result = pcall(function()
			local ws = workspaceObject()
			if not ws or type(ws.GetDescendants) ~= "function" then
				error("workspace 를 찾지 못했어요", 0)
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
			return false, "FPS 부스터 실패: " .. tostring(result)
		end
		return true, ("FPS 부스터 적용: 파트 %d개를 SmoothPlastic 으로 바꿨어요"):format(result)
	end

	-- 등록된 복구 함수를 역순으로 pcall 실행. 하나가 실패해도 나머지는 계속 진행합니다.
	function HubUtil.Cleanup()
		if state.cleaning then
			return false, { "이미 원상복구 중이에요" }
		end
		state.cleaning = true
		local steps = {}
		for index = #state.cleanups, 1, -1 do
			local ok, message = pcall(state.cleanups[index])
			if ok then
				steps[#steps + 1] = tostring(message)
			else
				steps[#steps + 1] = "실패: " .. tostring(message)
			end
		end
		state.cleaning = false
		return true, steps
	end
end
-- ===== [UTIL 섹션 끝] =====

-- ============================================================
-- [HubGame 섹션] 게임 감지 + 스코프 필터  (v2.2.0 / 1·2단계)
-- 100% 클라이언트 전용. 서버 명령·RemoteEvent 없음.
-- 기존 HubCore 위/아래 어디에 붙여도 되고, HubCore 뒤에 붙이면 됩니다.
-- ============================================================

-- ===== [1] 게임 감지 =====
local HubGame = {}

do
	-- 킹피스 (King Legacy)
	local KING_LEGACY = {
		gameKey     = "kinglegacy",
		displayName = "킹피스 (King Legacy)",
		universeId  = 1451439645,
		-- 2단계: 아래 [KING LEGACY 섹션] 의 HubKing.Register() 가 시작 시 6으로 올려 준다.
		-- (등록 전 기본값 0 → supported_preparing, 등록 후 supported_ready)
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
				displayName = "알 수 없는 게임",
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
			displayName = "지원하지 않는 게임",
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
				displayName = "알 수 없는 게임",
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
	-- → GetUiState() 가 supported_preparing(🟡) 에서 supported_ready(🟢) 로 바뀝니다.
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
	local ALL_TAB = "전체"
	local FAV_TAB = "즐겨찾기"

	local currentScope = nil -- nil = 전체(모든 게임), "common", "kinglegacy" 등

	-- 게임 이름(탭 라벨)을 gameKey 로 바꾼다. 기존 데이터의 game 필드는 한글 이름일 수 있다.
	local GAME_ALIASES = {
		["전체"] = "all",
		["공통"] = "common",
		["킹피스"] = "kinglegacy",
		["킹피스 (King Legacy)"] = "kinglegacy",
		["King Legacy"] = "kinglegacy",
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

	-- 스코프 지정. nil 또는 "전체" 면 전체.
	function HubGame.SetGameScope(gameKey)
		if gameKey == nil or gameKey == ALL_TAB or gameKey == "" then
			currentScope = nil
			return currentScope
		end
		-- 탭 라벨("킹피스")이 들어와도 키("kinglegacy")로 정규화한다.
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
			if key == ALL_TAB or key == FAV_TAB or key == "common" or key == currentScope then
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
		-- 공통 스코프에서는 '전체' 탭을 강제로 되살리지 않는다(되살리면 전체가 다시 열린다)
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
				label     = "현재 게임: " .. cur.displayName,
				badge     = "green",
				showGameTab = true,
				message   = nil,
			}
		end
		return {
			kind      = "supported_preparing",
			label     = "현재 게임: " .. cur.displayName,
			badge     = "yellow",
			showGameTab = true,
			message   = "이 게임 전용 스크립트는 준비 중이에요. 공통 유틸은 쓸 수 있어요.",
		}
	end

	if cur.state == "unsupported" then
		return {
			kind      = "unsupported",
			label     = "지원하지 않는 게임이에요",
			badge     = "gray",
			showGameTab = false,
			message   = "전용 스크립트가 없어요. 공통 유틸만 제공돼요.",
		}
	end

	return {
		kind      = "unknown",
		label     = "게임 정보를 확인할 수 없어요",
		badge     = "gray",
		showGameTab = false,
		message   = "공통 유틸은 그대로 쓸 수 있어요.",
	}
end

-- [통합 v2.1.0] 원본의 맨 끝 `return HubGame` 은 단일 파일 중간 삽입이므로 제거했습니다.
-- (최상위 return 이 있으면 아래 buildUI 섹션이 실행되지 않습니다.)

-- ============================================================
-- [HubLoader 섹션] 게임 전용 모듈 자동 로드 (v2.2.0 / 2단계)
-- 감지된 게임에 등록된 모듈을 AutoLoad 설정이 켜져 있을 때만 1회 준비합니다.
-- 100% 클라이언트 전용. 서버 명령·RemoteEvent 없음.
-- 상태값: idle · disabled · unsupported · not_registered · failed · loaded
-- ============================================================
local HubLoader = {}

do
	local moduleLoaders = {}     -- gameKey → loader(gameInfo)
	local loadedModules = {}     -- gameKey → true (성공했을 때만 기록)
	local autoLoadEnabled = false -- 기본값 꺼짐 (#198/#210)
	local status = {
		state = "idle",
		gameKey = nil,
		message = "게임 모듈 로드 대기 중",
	}

	-- "King Legacy" · "킹피스" 같은 표기를 gameKey 로 맞춥니다.
	local function normalizeKey(value)
		local normalized = string.lower(string.gsub(tostring(value or ""), "%s+", "_"))
		if normalized == "king_legacy" or normalized == "킹피스" or normalized == "킹_피스" or normalized == "킹피스_(king_legacy)" then
			return "kinglegacy"
		end
		return normalized
	end

	local function setStatus(state, gameKey, message)
		status.state = state
		status.gameKey = gameKey
		status.message = message
		-- 첫 반환값은 "loaded 여부"입니다. 성공 판단에는 GetStatus().state 를 쓰세요. (#210 정정)
		return state == "loaded", message, HubLoader.GetStatus()
	end

	-- 읽기 전용 상태 사본. UI 는 state 값만 보고 화면을 고릅니다.
	function HubLoader.GetStatus()
		local key = status.gameKey
		return {
			state = status.state,
			gameKey = key,
			message = status.message,
			enabled = autoLoadEnabled,
			loaded = (key ~= nil and loadedModules[key] == true) or false,
		}
	end

	function HubLoader.IsEnabled()
		return autoLoadEnabled
	end

	-- 이 gameKey 모듈이 이미 로드됐는지 (gameKey 생략 시 현재 상태 기준)
	function HubLoader.IsLoaded(gameKey)
		local key = normalizeKey(gameKey or status.gameKey)
		return loadedModules[key] == true
	end

	-- gameKey 모듈 등록. module 은 함수 또는 Load(gameInfo) 를 가진 표입니다.
	function HubLoader.Register(gameKey, module)
		local key = normalizeKey(gameKey)
		if key == "" then
			return false, "게임 모듈 키가 비어 있어요"
		end
		local loader = nil
		if type(module) == "function" then
			loader = module
		elseif type(module) == "table" and type(module.Load) == "function" then
			loader = function(context)
				return module.Load(context)
			end
		else
			return false, "게임 모듈은 함수 또는 Load 함수를 가진 표여야 해요"
		end
		if moduleLoaders[key] then
			return false, "이미 등록된 게임 모듈입니다: " .. key
		end
		moduleLoaders[key] = loader
		return true, "게임 모듈 등록 완료: " .. key
	end

	-- gameInfo 가 nil 이면 HubGame.GetCurrent() 로 대체합니다. (currentGameStatus 미선언 버그 수정 · #210)
	-- enabled 를 주면 AutoLoad 설정도 함께 바꿉니다.
	function HubLoader.Load(gameInfo, enabled)
		if enabled ~= nil then
			autoLoadEnabled = enabled == true
		end
		if not autoLoadEnabled then
			return setStatus("disabled", nil, "자동 로드 설정이 꺼져 있어 게임 모듈을 실행하지 않았어요")
		end

		if type(gameInfo) ~= "table" then
			gameInfo = HubGame.GetCurrent()
		end
		if type(gameInfo) ~= "table" or gameInfo.state ~= "supported" or type(gameInfo.gameKey) ~= "string" then
			return setStatus("unsupported", nil, "지원 게임이 감지되지 않아 게임 모듈을 실행하지 않았어요")
		end

		local key = normalizeKey(gameInfo.gameKey)
		local loader = moduleLoaders[key]
		if not loader then
			return setStatus("not_registered", key, "감지된 게임에 등록된 모듈이 없어요: " .. key)
		end
		if loadedModules[key] then
			return setStatus("loaded", key, "게임 모듈이 이미 로드되어 있어 다시 실행하지 않았어요")
		end

		local ok, moduleResult, detail = pcall(loader, gameInfo)
		if not ok then
			return setStatus("failed", key, "게임 모듈 로드 오류: " .. tostring(moduleResult))
		end
		if moduleResult == false then
			return setStatus("failed", key, "게임 모듈 로드 실패: " .. tostring(detail or "모듈이 false 를 반환했어요"))
		end

		-- 성공했을 때만 기록합니다. 실패는 기록하지 않으므로 다시 시도할 수 있어요.
		loadedModules[key] = true
		-- 모듈이 (true, "메시지") 를 돌려주면 그 메시지를 상태 문구로 씁니다.
		local message = nil
		if type(moduleResult) == "string" then
			message = moduleResult
		elseif type(detail) == "string" and detail ~= "" then
			message = detail
		end
		return setStatus("loaded", key, message or ("게임 모듈 로드 완료: " .. key))
	end

	-- AutoLoad 토글은 이 API 를 부릅니다. 켜면 지금 감지 결과로 즉시 로드합니다.
	function HubLoader.SetEnabled(enabled)
		autoLoadEnabled = enabled == true
		if not autoLoadEnabled then
			return setStatus("disabled", status.gameKey, "자동 로드 설정이 꺼져 있어요. 이미 로드된 모듈은 유지됩니다")
		end
		return HubLoader.Load(HubGame.GetCurrent(), true)
	end

	-- 실패(failed) 상태에서만 다시 시도합니다. 실패는 loadedModules 에 기록되지 않아 재실행됩니다.
	function HubLoader.Retry()
		if status.state ~= "failed" then
			return false, "다시 시도할 실패 상태가 아니에요 (현재: " .. tostring(status.state) .. ")"
		end
		return HubLoader.Load(HubGame.GetCurrent(), true)
	end
end

-- ============================================================
-- [KING LEGACY 섹션] 킹피스(King Legacy) 1차 전용 기능 (2단계)
-- 100% 클라이언트 전용. 서버 명령·RemoteEvent 없음.
-- 등록한 스크립트 수가 HubGame 의 KING_LEGACY.scriptCount 로 그대로 연동됩니다.
-- ============================================================
local HubKing = {}

do
	local GAME_KEY   = "kinglegacy"
	local GAME_LABEL = "킹피스 (King Legacy)"

	-- 1차 기능 목록. code 는 실행할 때 loadstring 으로 돌아가는 독립 코드입니다.
	local features = {
		{
			title = "킹피스 · 내 캐릭터 상태",
			code = [==[
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local char = lp and lp.Character
local hum = char and char:FindFirstChildOfClass("Humanoid")
local root = char and char:FindFirstChild("HumanoidRootPart")
if not hum or not root then
	print("[킹피스] 캐릭터를 찾지 못했어요 (게임에 접속한 뒤 다시 실행하세요)")
	return
end
local p = root.Position
print(("[킹피스] 체력 %.0f/%.0f · 위치 %.0f, %.0f, %.0f"):format(hum.Health, hum.MaxHealth, p.X, p.Y, p.Z))
]==],
		},
		{
			title = "킹피스 · 서버 플레이어 목록",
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
	rows[#rows + 1] = ("%s%s · %s"):format(plr.Name, plr == lp and " (나)" or "", dist)
end
print(("[킹피스] 서버 인원 %d명"):format(#rows))
print(table.concat(rows, "\n"))
]==],
		},
		{
			title = "킹피스 · 현재 좌표 저장",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
local lp = game:GetService("Players").LocalPlayer
local root = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
if not root then
	print("[킹피스] 캐릭터를 찾지 못했어요")
	return
end
env.__SeoyulKingWaypoint = root.CFrame
local p = root.Position
print(("[킹피스] 좌표 저장: %.0f, %.0f, %.0f"):format(p.X, p.Y, p.Z))
]==],
		},
		{
			title = "킹피스 · 저장 좌표로 복귀",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
local cf = env.__SeoyulKingWaypoint
if not cf then
	print("[킹피스] 저장된 좌표가 없어요. '현재 좌표 저장'을 먼저 실행하세요")
	return
end
local lp = game:GetService("Players").LocalPlayer
local root = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
if not root then
	print("[킹피스] 캐릭터를 찾지 못했어요")
	return
end
local ok, err = pcall(function()
	root.CFrame = cf
end)
if ok then
	print("[킹피스] 저장 좌표로 이동했어요 (클라이언트 전용 · 서버가 위치를 되돌릴 수 있어요)")
else
	print("[킹피스] 이동 실패: " .. tostring(err))
end
]==],
		},
		{
			title = "킹피스 · 시야각 90으로",
			code = [==[
local cam = workspace.CurrentCamera
if not cam then
	print("[킹피스] 카메라를 찾지 못했어요")
	return
end
cam.FieldOfView = 90
print("[킹피스] 시야각을 90으로 맞췄어요 (기본값으로 되돌리려면 70)")
]==],
		},
		{
			title = "킹피스 · HUD (인원·FPS·PlaceId)",
			code = [==[
local env = (type(getgenv) == "function" and getgenv()) or _G
if env.__SeoyulKingHud then
	pcall(function()
		env.__SeoyulKingHud:Destroy()
	end)
	env.__SeoyulKingHud = nil
	print("[킹피스] HUD를 껐어요")
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local gui = Instance.new("ScreenGui")
gui.Name = "SeoyulKingHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(230, 60)
label.Position = UDim2.new(0, 12, 0, 12)
label.BackgroundTransparency = 0.35
label.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
label.TextColor3 = Color3.fromRGB(255, 255, 255)
label.Font = Enum.Font.Code
label.TextSize = 14
label.TextXAlignment = Enum.TextXAlignment.Left
label.Text = "킹피스 HUD"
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
	label.Text = ("킹피스 HUD\n인원 %d · FPS %.0f\nPlaceId %s"):format(count, fps, tostring(game.PlaceId))
end)
gui.Destroying:Connect(function()
	pcall(function()
		conn:Disconnect()
	end)
end)
print("[킹피스] HUD를 켰어요 (다시 실행하면 꺼집니다)")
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
			return false, "등록되지 않은 킹피스 기능 id: " .. tostring(id)
		end
		return HubCore.RunScript(id)
	end

	-- HubCore 에 스크립트로 등록하고, 그 수를 HubGame 쪽 scriptCount 로 연동한다.
	-- (여러 번 불려도 1회만 등록합니다.)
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

	-- [v2.2.0] AutoLoad 가 켜졌을 때 HubLoader 가 부르는 진입점.
	-- 6개 기능을 자동 실행하지 않고 "쓸 준비"만 합니다. (성공 여부, 메시지) 반환
	function HubKing.OnAutoLoad(gameInfo)
		local ok, err = pcall(HubKing.Register)
		if not ok then
			return false, "킹피스 모듈 등록 오류: " .. tostring(err)
		end
		if #registered == 0 then
			return false, "킹피스 모듈 준비 실패: 등록된 기능이 없어요"
		end
		return true, ("킹피스 모듈 준비 완료 (%d개 기능)"):format(#registered)
	end

	-- 시작 시 1회 등록: AutoLoad 가 꺼져 있어도 킹피스 탭에 6개 기능이 보이고
	-- HubGame.GetUiState() 가 supported_ready(🟢) 를 돌려줍니다. (#196 / #210)
	HubKing.Register()
end

-- ===== [KING LEGACY · HubLoader 연동] =====
-- AutoLoad 가 켜진 채 킹피스가 감지되면 HubKing 모듈을 준비(등록)만 합니다.
-- 6개 기능은 자동 실행하지 않고, 사용자가 킹피스 탭에서 직접 실행합니다.
do
	local function kingLegacyLoader(gameInfo)
		return HubKing.OnAutoLoad(gameInfo)
	end
	local ok, reason = HubLoader.Register("kinglegacy", kingLegacyLoader)
	if not ok then
		warn("[서율 허브] 킹피스 모듈 로더 등록 실패: " .. tostring(reason))
	end
end

-- ===== [UI 섹션] Rayfield 연결 =====
local ALL_CATEGORY = "전체"
local FAV_CATEGORY = "즐겨찾기"
local FAV_FILE = "seoyul_hub_favs.json"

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
	local ok, result = pcall(function()
		if type(loadstring) ~= "function" then
			error("이 실행기에는 loadstring이 없습니다", 0)
		end
		if type(game.HttpGet) ~= "function" then
			error("이 실행기에는 game:HttpGet이 없습니다", 0)
		end
		local source = game:HttpGet(RAYFIELD_URL, true)
		if type(source) ~= "string" or #source < 500 then
			error("Rayfield 소스를 받지 못했습니다 (인터넷 또는 실행기 보안 설정 확인)", 0)
		end
		local loader, compileError = loadstring(source)
		if not loader then
			error("Rayfield 로더 컴파일 실패: " .. tostring(compileError), 0)
		end
		return loader()
	end)
	if not ok then
		return nil, tostring(result)
	end
	if type(result) ~= "table" or type(result.CreateWindow) ~= "function" then
		return nil, "Rayfield 객체를 받지 못했습니다"
	end
	return result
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
		Name = "서율 컴퍼니 스크립트 허브",
		LoadingTitle = "서율 컴퍼니 허브",
		LoadingSubtitle = "Script Hub · Rayfield UI",
		ConfigurationSaving = {
			Enabled = false, -- 파일 시스템을 지원하지 않는 실행기에서도 에러가 나지 않게 끔
		},
		Discord = {
			Enabled = false,
		},
		KeySystem = false,
	})

	local function runById(id)
		local ok, message = HubCore.RunScript(id)
		if ok then
			notifyResult("실행 완료", message, 4)
		else
			notify("실행 실패", message, 8)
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
			return false, "즐겨찾기 파일 저장이 꺼져 있어요"
		end
		if type(writefile) ~= "function" then
			return false, "이 실행기는 writefile 을 지원하지 않아요 (즐겨찾기는 이번 세션에만 유지)"
		end

		local parts = {}
		for _, entry in ipairs(HubCore.GetScripts(FAV_CATEGORY, "")) do
			parts[#parts + 1] = tostring(entry.id)
		end
		local content = ('{"version":2,"favorites":[%s]}'):format(table.concat(parts, ","))

		local ok, err = pcall(writefile, FAV_FILE, content)
		if not ok then
			return false, "즐겨찾기 저장 실패: " .. tostring(err)
		end
		if not quiet then
			notify("즐겨찾기 저장", ("%d개를 %s 에 저장했어요"):format(#parts, FAV_FILE), 5)
		end
		return true, ("%d개 저장"):format(#parts)
	end

	local function loadFavorites(quiet)
		if not hubSettings.saveFavorites then
			return false, "즐겨찾기 파일 저장이 꺼져 있어요"
		end
		if type(readfile) ~= "function" then
			return false, "이 실행기는 readfile 을 지원하지 않아요 (즐겨찾기는 이번 세션에만 유지)"
		end
		if type(isfile) == "function" then
			local okCheck, exists = pcall(isfile, FAV_FILE)
			if okCheck and not exists then
				return false, "저장된 즐겨찾기 파일이 아직 없어요"
			end
		end

		local ok, content = pcall(readfile, FAV_FILE)
		if not ok or type(content) ~= "string" or content == "" then
			return false, "즐겨찾기 파일을 읽지 못했어요"
		end

		local ids = parseFavoriteIds(content)
		applyFavoriteIds(ids)
		refreshFavorites()
		if not quiet then
			notify("즐겨찾기 불러오기", ("%d개를 불러왔어요"):format(favoriteCount()), 5)
		end
		return true, ("%d개 불러옴"):format(favoriteCount())
	end

	local function setFavorite(id, value)
		local entry = findEntry(id)
		if not entry then
			notify("즐겨찾기", "존재하지 않는 스크립트입니다 (id " .. tostring(id) .. ")", 5)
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
			notify("즐겨찾기 추가", ("%s · 즐겨찾기 %d개"):format(title, favoriteCount()), 4)
		else
			notify("즐겨찾기 해제", ("%s · 즐겨찾기 %d개"):format(title, favoriteCount()), 4)
		end
	end

	local function toggleFavorite(id)
		local entry = findEntry(id)
		if not entry then
			notify("즐겨찾기", "존재하지 않는 스크립트입니다 (id " .. tostring(id) .. ")", 5)
			return
		end
		setFavorite(id, not entry.isFavorite)
	end

	-- ---------- 0) 현재 게임 상태 (4분기 공용) ----------
	local BADGE_ICON = { green = "🟢", yellow = "🟡", gray = "⚪", red = "🔴" }

	-- ---------- 0-b) 자동 로드 상태 (v2.2.0 · HubLoader 실제 API 기준) ----------
	-- 홈 상태줄과 설정 탭이 같은 값을 봅니다. 판단은 GetStatus().state 만으로 합니다. (#210)
	local homeStatusLabel = nil -- 갱신 가능한 라벨(있으면) · 없으면 정적 문단
	local homeStatusText = ""

	local function loaderStatus()
		local ok, st = pcall(HubLoader.GetStatus)
		if ok and type(st) == "table" then
			return st
		end
		return { state = "idle", enabled = false, loaded = false, message = "" }
	end

	-- 홈 상태줄 끝에 붙는 자동 로드 문구. 미지원/판별 실패는 기존 문구 그대로 둡니다.
	local function loaderSuffix(st, ui)
		ui = ui or HubGame.GetUiState()
		if ui.kind ~= "supported_ready" and ui.kind ~= "supported_preparing" then
			return ""
		end
		st = st or loaderStatus()
		if st.state == "loaded" then
			return " · 자동 로드 켜짐 · 로드 완료"
		elseif st.state == "failed" then
			return " · 전용 모듈 로드에 실패했어요 (설정 탭에서 다시 시도)"
		elseif st.state == "not_registered" then
			return " · 이 게임 모듈이 아직 등록되지 않았어요"
		elseif st.state == "unsupported" then
			return " · 지원 게임이 감지되지 않았어요"
		end
		if st.loaded then
			return " · 자동 로드 꺼짐 (이미 불러온 기능 유지)"
		end
		return " · 자동 로드 꺼짐"
	end

	local function homeStatusTextFor(ui, st)
		return (BADGE_ICON[ui.badge] or "•") .. " " .. ui.label .. loaderSuffix(st, ui)
	end

	local function refreshHomeStatus()
		local ui = HubGame.GetUiState()
		homeStatusText = homeStatusTextFor(ui, loaderStatus())
		if homeStatusLabel then
			pcall(function()
				homeStatusLabel:Set(homeStatusText)
			end)
		end
		return homeStatusText
	end

	-- [지원 게임 보기] 읽기 전용 목록 (상태와 상관없이 항상 같은 내용)
	local function showSupportedGames()
		local lines = {}
		for _, def in ipairs(HubGame.GetSupportedGames()) do
			lines[#lines + 1] = ("%s · UniverseId %s"):format(def.displayName, tostring(def.universeId))
		end
		if #lines == 0 then
			lines[1] = "아직 등록된 지원 게임이 없어요"
		end
		notify("지원 게임 목록", table.concat(lines, "\n"), 8)
	end

	-- ---------- 1) 홈 탭: 현재 게임 상태 + 자동 로드 상태 + 검색 ----------
	local HomeTab = Window:CreateTab("홈")
	HomeTab:CreateSection("현재 게임 상태")

	-- 상태줄: CreateLabel 이 있는 Rayfield 면 토글 후 문구가 바로 바뀝니다.
	-- 없으면 문단으로 한 번 보여 주고, 상태가 바뀌면 알림으로 알립니다.
	homeStatusText = homeStatusTextFor(uiState, loaderStatus())
	if type(HomeTab.CreateLabel) == "function" then
		local okLabel, label = pcall(function()
			return HomeTab:CreateLabel(homeStatusText)
		end)
		if okLabel and label ~= nil then
			homeStatusLabel = label
		end
	end
	if not homeStatusLabel then
		addParagraph(HomeTab, "현재 게임 상태", homeStatusText)
	end
	if uiState.message then
		addParagraph(HomeTab, "안내", uiState.message)
	end
	HomeTab:CreateButton({
		Name = "🎮 지원 게임 보기",
		Callback = showSupportedGames,
	})

	HomeTab:CreateSection("스크립트 검색")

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
			else
				searchSelectedId = nil
			end
		end

		if announce then
			if #labels == 0 then
				notifyResult("검색 결과 없음", ("'%s'에 해당하는 스크립트가 없습니다"):format(searchQuery), 5)
			else
				notifyResult("검색 결과", ("%d개를 찾았습니다. 목록에서 골라 실행하세요"):format(#labels), 4)
			end
		end

		return #labels
	end

	searchDropdown = HomeTab:CreateDropdown({
		Name = "검색 결과",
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
	end

	searchInput = HomeTab:CreateInput({
		Name = "검색어",
		PlaceholderText = "제목 또는 게임 이름 (비우면 전체)",
		CurrentValue = "",
		RemoveTextAfterFocusLost = false,
		Callback = function(text)
			searchQuery = text or ""
			refreshSearchResults(true)
		end,
	})

	HomeTab:CreateButton({
		Name = "▶ 선택한 스크립트 실행",
		Callback = function()
			if not searchSelectedId then
				notify("선택 없음", "'검색 결과' 목록에서 스크립트를 먼저 고르세요", 5)
				return
			end
			runById(searchSelectedId)
		end,
	})

	HomeTab:CreateButton({
		Name = "검색어 지우기 (전체 보기)",
		Callback = function()
			pcall(function()
				searchInput:Set("")
			end)
			searchQuery = ""
			refreshSearchResults(false)
			notify("전체 보기", ("전체 %d개 스크립트를 표시합니다"):format(#allEntries()), 4)
		end,
	})

	HomeTab:CreateSection("사용 안내")
	HomeTab:CreateButton({
		Name = "허브 정보 (버전 " .. HUB_VERSION .. ")",
		Callback = function()
			notify(
				"서율 컴퍼니 스크립트 허브",
				("v%s · 전체 %d개 · 즐겨찾기 %d개"):format(HUB_VERSION, #allEntries(), favoriteCount()),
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
			tab:CreateSection((("%s 스크립트 (%d개)"):format(category, #entries)))

			if #entries == 0 then
				tab:CreateSection("등록된 스크립트가 없습니다")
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
					Name = ("☆ 즐겨찾기 토글 · %s"):format(title),
					Callback = function()
						toggleFavorite(id)
					end,
				})
			end
		end
	end

	-- 지원 게임인데 전용 스크립트가 아직 없으면(준비 중) 게임 탭을 하나 열어 안내만 보여줍니다.
	-- (지원 게임 이름은 하드코딩하지 않고 감지 결과에서 가져옵니다. '전체'는 이 상태에서 이미 열려 있어요.)
	if uiState.kind == "supported_preparing" and detected.displayName and not createdCategoryTabs[detected.displayName] then
		local GameTab = Window:CreateTab(detected.displayName)
		GameTab:CreateSection(("%s 전용 스크립트 (준비 중)"):format(detected.displayName))
		addParagraph(GameTab, "준비 중", uiState.message or "이 게임 전용 스크립트는 준비 중이에요.")
		GameTab:CreateButton({
			Name = "🎮 지원 게임 보기",
			Callback = showSupportedGames,
		})
	end

	-- ---------- 3) 즐겨찾기 탭 ----------
	local FavTab = Window:CreateTab(FAV_CATEGORY)
	FavTab:CreateSection("즐겨찾기 실행")

	favoritesDropdown = FavTab:CreateDropdown({
		Name = "즐겨찾기 목록",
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
		Name = "▶ 선택한 즐겨찾기 실행",
		Callback = function()
			if not favoriteSelection then
				notify("즐겨찾기 없음", "아래 '즐겨찾기 관리'에서 스크립트를 켜면 여기에 표시됩니다", 5)
				return
			end
			runById(favoriteSelection)
		end,
	})

	FavTab:CreateSection("즐겨찾기 관리 (켜고 끄기)")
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
	local UtilTab = Window:CreateTab("유틸")
	UtilTab:CreateSection("캐릭터 이동")

	local walkSlider = UtilTab:CreateSlider({
		Name = "걷기 속도 (WalkSpeed)",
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
				notify("걷기 속도", message, 6)
			end
		end,
	})

	local jumpSlider = UtilTab:CreateSlider({
		Name = "점프력 (JumpPower)",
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
				notify("점프력", message, 6)
			end
		end,
	})

	local infiniteToggle = UtilTab:CreateToggle({
		Name = "무한 점프",
		CurrentValue = false,
		Callback = function(value)
			if HubUtil.IsCleaning() then
				return
			end
			local ok, message = HubUtil.SetInfiniteJump(value == true)
			if ok then
				notify("무한 점프", message, 4)
			else
				notify("무한 점프 실패", message, 6)
			end
		end,
	})

	UtilTab:CreateSection("그래픽")
	UtilTab:CreateButton({
		Name = "⚡ FPS 부스터 (파트 재질 SmoothPlastic)",
		Callback = function()
			local ok, message = HubUtil.FpsBoost()
			if ok then
				notify("FPS 부스터", message, 5)
			else
				notify("FPS 부스터 실패", message, 6)
			end
		end,
	})

	UtilTab:CreateSection("원상복구")
	UtilTab:CreateButton({
		Name = "♻ 전체 원상복구 (Cleanup)",
		Callback = function()
			local ok, steps = HubUtil.Cleanup()
			if ok then
				notify("원상복구 완료", cleanupSummary(steps), 7)
			else
				notify("원상복구 실패", cleanupSummary(steps), 7)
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
		return "유틸 UI 기본값 복원"
	end)

	-- ---------- 5) 설정 탭 ----------
	local SettingsTab = Window:CreateTab("설정")

	SettingsTab:CreateSection("알림")
	SettingsTab:CreateToggle({
		Name = "실행 결과 알림",
		CurrentValue = true,
		Callback = function(value)
			hubSettings.notifyResults = (value == true)
			if hubSettings.notifyResults then
				notify("알림 설정", "실행·검색 결과 알림을 켰어요", 4)
			else
				notify("알림 설정", "실행·검색 결과 알림을 껐어요 (실패 알림은 계속 표시)", 5)
			end
		end,
	})

	SettingsTab:CreateSection("자동 로드 (게임 전용 모듈)")

	local autoLoadToggle
	local reverting = false -- 토글을 코드로 되돌릴 때 콜백이 다시 도는 것 방지

	local function revertToggle()
		if not autoLoadToggle then
			return
		end
		reverting = true
		pcall(function()
			autoLoadToggle:Set(false)
		end)
		reverting = false
	end

	-- 실패 안내: 메시지 앞부분만 붙여 알림이 너무 길어지지 않게 합니다.
	local function failText(message)
		local m = tostring(message or "알 수 없는 오류")
		if #m > 80 then
			m = string.sub(m, 1, 80) .. "…"
		end
		return "로드에 실패했어요. 공통 유틸과 수동 실행은 그대로 쓸 수 있어요.\n" .. m
	end

	autoLoadToggle = SettingsTab:CreateToggle({
		Name = "자동 로드 (지원 게임 전용 모듈)",
		CurrentValue = HubLoader.IsEnabled(),
		Flag = "AutoLoad",
		Callback = function(value)
			if reverting then
				return
			end

			-- 미지원/판별 실패 게임에서는 켜지 않음
			local ui = HubGame.GetUiState()
			if value and ui.kind ~= "supported_ready" and ui.kind ~= "supported_preparing" then
				notify("자동 로드", "지원하는 게임에서만 쓸 수 있어요.", 4)
				revertToggle()
				return
			end

			-- 첫 번째 반환값은 "loaded 여부"라서 성공 판단에는 쓰지 않고 상태값만 봅니다. (#210 정정)
			local ok = pcall(HubLoader.SetEnabled, value)
			local st = loaderStatus()

			if not ok then
				notify("자동 로드 실패", failText("SetEnabled 호출 오류"), 5)
			elseif not value then
				notify("자동 로드", "자동 로드를 껐어요. 이미 불러온 기능은 이번 접속 동안 유지돼요.", 4)
			elseif st.state == "loaded" then
				notify("자동 로드", "전용 모듈을 불러왔어요.", 4)
			elseif st.state == "not_registered" then
				notify("자동 로드", "이 게임 모듈이 아직 등록되지 않았어요.", 4)
			elseif st.state == "failed" then
				notify("자동 로드 실패", failText(st.message), 5)
			elseif st.state == "unsupported" then
				notify("자동 로드", "지원하는 게임에서만 쓸 수 있어요.", 4)
				revertToggle()
			end

			refreshHomeStatus()
		end,
	})

	-- 실패했을 때만 의미 있는 재시도 버튼. 자동 재시도는 하지 않습니다.
	SettingsTab:CreateButton({
		Name = "자동 로드 다시 시도",
		Callback = function()
			local before = loaderStatus()
			if before.state ~= "failed" then
				notify("자동 로드", "다시 시도할 내용이 없어요. (현재: " .. tostring(before.state) .. ")", 3)
				return
			end
			local ok = pcall(HubLoader.Retry)
			local st = loaderStatus()
			if not ok then
				notify("자동 로드 실패", failText("Retry 호출 오류"), 5)
			elseif st.state == "loaded" then
				notify("자동 로드", "전용 모듈을 불러왔어요.", 4)
			else
				notify("자동 로드 실패", failText(st.message), 5)
			end
			refreshHomeStatus()
		end,
	})

	SettingsTab:CreateSection("즐겨찾기 파일 저장 (지원 실행기만)")
	SettingsTab:CreateToggle({
		Name = "즐겨찾기 파일 저장",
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
				notify("즐겨찾기 저장", "파일 저장을 켰어요 (지원 실행기에서만 동작)", 5)
			else
				notify("즐겨찾기 저장", "파일 저장을 껐어요 · 즐겨찾기는 이번 세션에만 유지됩니다", 5)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "지금 즐겨찾기 저장",
		Callback = function()
			local ok, message = saveFavorites(false)
			if not ok then
				notify("즐겨찾기 저장", message, 6)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "저장된 즐겨찾기 불러오기",
		Callback = function()
			local ok, message = loadFavorites(false)
			if not ok then
				notify("즐겨찾기 불러오기", message, 6)
			end
		end,
	})

	SettingsTab:CreateButton({
		Name = "파일 저장 지원 확인",
		Callback = function()
			notify(
				"파일 저장 지원 확인",
				("writefile: %s · readfile: %s · isfile: %s"):format(
					type(writefile) == "function" and "지원" or "없음",
					type(readfile) == "function" and "지원" or "없음",
					type(isfile) == "function" and "지원" or "없음"
				),
				7
			)
		end,
	})

	SettingsTab:CreateSection("허브 종료 (원상복구 포함)")
	SettingsTab:CreateButton({
		Name = "UI 닫기 안내 (Cleanup 자동)",
		Callback = function()
			notify(
				"허브 종료 안내",
				"아래 '허브 닫기'를 누르면 걷기 속도·점프력·무한 점프·FPS 재질이 모두 원래대로 돌아간 뒤 창이 닫힙니다",
				7
			)
		end,
	})

	SettingsTab:CreateButton({
		Name = "🚪 허브 닫기 (원상복구 후 종료)",
		Callback = function()
			local ok, steps = HubUtil.Cleanup()
			notify(ok and "원상복구 완료" or "원상복구 실패", cleanupSummary(steps), 6)
			pcall(function()
				Rayfield:Destroy()
			end)
		end,
	})

	-- ---------- 시작 알림 (1회 · 감지 상태 한 줄 요약) ----------
	-- 시작 시 AutoLoad 가 켜져 있으면(설정값 복원 등) 지금 감지 결과로 바로 로드합니다. (기본값 꺼짐)
	if HubLoader.IsEnabled() then
		HubLoader.Load(detected, true)
		refreshHomeStatus()
	end

	local startupLine
	if uiState.kind == "supported_ready" then
		startupLine = detected.displayName .. " — 전용 스크립트 사용 가능"
	elseif uiState.kind == "supported_preparing" then
		startupLine = detected.displayName .. " — 전용 스크립트 준비 중 (공통 유틸 사용 가능)"
	elseif uiState.kind == "unsupported" then
		startupLine = "지원하지 않는 게임 — 공통 유틸만 활성화"
	else
		startupLine = "게임 정보를 확인할 수 없어요 — 공통 유틸만 활성화"
	end

	-- 로드가 실제로 끝났을 때만 한 토막 붙입니다. (킹피스 모듈 로드됨)
	local finalStatus = loaderStatus()
	if finalStatus.state == "loaded" then
		startupLine = startupLine .. " · " .. tostring(finalStatus.message or "게임 모듈 로드됨")
	end

	notify(
		"서율 컴퍼니 스크립트 허브",
		("v%s · %s"):format(HUB_VERSION, startupLine),
		7
	)
end

-- ===== [실행] =====
local Rayfield, loadError = loadRayfield()

if Rayfield then
	local okBuild, buildError = pcall(buildUI, Rayfield)
	if not okBuild then
		warn("[서율 허브] UI 생성 실패: " .. tostring(buildError))
		pcall(function()
			Rayfield:Notify({
				Title = "허브 UI 오류",
				Content = tostring(buildError),
				Duration = 8,
			})
		end)
	end
else
	warn("[서율 허브] Rayfield UI를 불러오지 못했습니다: " .. tostring(loadError))
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "서율 컴퍼니 스크립트 허브",
			Text = "Rayfield UI 로드 실패 · 콘솔(F9)에서 원인을 확인하세요",
			Duration = 8,
		})
	end)
end
