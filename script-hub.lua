--[[
	서율 컴퍼니 스크립트 허브 / Seoyul Company Script Hub
	- 100% 클라이언트 실행기 전용: 서버 명령, RemoteEvent를 쓰지 않습니다.
	- 위쪽 [CORE 섹션] = 스크립트 데이터 + 안전 실행 엔진 (loadstring + pcall)
	- 아래쪽 [UI 섹션] = Rayfield UI 연결 (탭, 검색, 즐겨찾기, 알림)
	- 실행 방법(실행기 콘솔에 한 줄):
	  loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
]]

local HUB_VERSION = "1.0.0"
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
-- ===== [CORE 섹션 끝] 아래에 UI 섹션을 이어 붙이세요 =====

-- ===== [UI 섹션] Rayfield 연결 =====
local ALL_CATEGORY = "전체"
local FAV_CATEGORY = "즐겨찾기"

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
	-- ---------- 공통 도우미 ----------
	local function notify(title, content, duration)
		pcall(function()
			Rayfield:Notify({
				Title = tostring(title),
				Content = tostring(content),
				Duration = duration or 5,
			})
		end)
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
			notify("실행 완료", message, 4)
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

	-- ---------- 1) 홈 탭: 검색 ----------
	local HomeTab = Window:CreateTab("홈")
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
				notify("검색 결과 없음", ("'%s'에 해당하는 스크립트가 없습니다"):format(searchQuery), 5)
			else
				notify("검색 결과", ("%d개를 찾았습니다. 목록에서 골라 실행하세요"):format(#labels), 4)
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
	for _, category in ipairs(HubCore.GetCategories()) do
		if category ~= FAV_CATEGORY then
			local entries = HubCore.GetScripts(category, "")
			local tab = Window:CreateTab(category)
			tab:CreateSection(("%s 스크립트 (%d개)"):format(category, #entries))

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

	refreshFavorites()

	-- ---------- 시작 알림 ----------
	notify(
		"서율 컴퍼니 스크립트 허브",
		("v%s 준비 완료 · 탭에서 스크립트를 고르고 실행하세요"):format(HUB_VERSION),
		6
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
