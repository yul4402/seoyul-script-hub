# 서율 컴퍼니 스크립트 허브

클라이언트 실행기(Executor)에서 **한 줄**로 불러와 쓰는 단일 파일 스크립트 허브입니다. (현재 버전 **v2.1.0**)
UI는 오픈소스 라이브러리 [Rayfield](https://sirius.menu/rayfield)를 사용하고, 스크립트 데이터·안전 실행 엔진(`HubCore`)·클라이언트 유틸 엔진(`HubUtil`)·게임 감지 엔진(`HubGame`)이 이 파일 하나에 들어 있습니다.

## 바로 실행하기

실행기 콘솔에 아래 한 줄을 붙여 넣으면 됩니다. (v2.0.0 → v2.1.0 에서도 주소·명령은 그대로)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
```

## v2.1.0: 지원 게임 자동 감지

허브를 열면 **지금 접속한 게임을 스스로 확인**해서, 그 게임에 맞는 화면만 보여 줍니다. 게임 이름을 직접 고르거나 탭을 뒤질 필요가 없습니다.

- 감지 기준: `game.PlaceId` / `game.GameId`(UniverseId). PlaceId 를 읽을 수 없는 환경에서는 `AssetService:GetGamePlaceInfoAsync()` 로 한 번 더 확인합니다.
- 감지 결과는 **허브를 열 때 1회** 읽고 캐시합니다. 게임을 옮겼다면 허브를 다시 실행하면 새 게임으로 판정됩니다.
- 현재 지원 게임은 **킹피스 (King Legacy)** 하나입니다.

| 지원 게임 | UniverseId | PlaceId |
|---|---|---|
| **킹피스 (King Legacy)** | `1451439645` | 본편 `4520749081` · Second Sea `6381829480` · Third Sea `15759515082` · Golden Arena `5931540094` |

### 상태 4분기

감지 결과는 아래 4가지 상태 중 하나로 화면 전체가 갈립니다. 홈 탭 맨 위에 배지와 한 줄 안내가 표시되고, 시작할 때 알림으로도 한 번 알려 줍니다.

| 상태 | 홈 상단 표시 | 탭 구성 | 안내 |
|---|---|---|---|
| `supported_ready` | 🟢 현재 게임: 킹피스 (King Legacy) | 홈 · 전체 · 공통 · 게임 탭 · 즐겨찾기 · 유틸 · 설정 | 이 게임 전용 스크립트를 바로 실행 |
| `supported_preparing` | 🟡 현재 게임: 킹피스 (King Legacy) | 홈 · 전체 · 공통 · 킹피스 탭(준비 중) · 즐겨찾기 · 유틸 · 설정 | 전용 스크립트는 준비 중, 공통 유틸은 사용 가능 |
| `unsupported` | ⚪ 지원하지 않는 게임이에요 | 홈 · 공통 · 즐겨찾기 · 유틸 · 설정 (**전체·게임 탭 없음**) | 전용 스크립트 없음, 공통 유틸만 제공 |
| `unknown` | ⚪ 게임 정보를 확인할 수 없어요 | 홈 · 공통 · 즐겨찾기 · 유틸 · 설정 (**전체·게임 탭 없음**) | 감지 실패, 공통 유틸은 그대로 사용 가능 |

- `unknown` 은 PlaceId·UniverseId 를 둘 다 읽지 못했거나(0/nil) 감지 중 오류가 난 경우입니다. 이때도 허브는 죽지 않고 공통 유틸로 정상 동작합니다.
- `supported_preparing` 은 지원 게임으로 감지됐지만 그 게임 전용 스크립트가 아직 0개일 때입니다. 현재 킹피스가 이 상태이며, 게임 탭에는 "준비 중" 안내만 표시됩니다.
- 홈 탭의 **[🎮 지원 게임 보기]** 버튼을 누르면 지원 중인 게임과 UniverseId 목록을 읽기 전용 알림으로 보여 줍니다.

### 스코프 필터 (탭이 줄어드는 이유)

감지된 게임에 맞춰 스크립트 목록이 자동으로 좁혀집니다.

- **지원 게임**: `전체` = 공통 스크립트 + 현재 게임 스크립트. 다른 게임의 탭과 스크립트는 보이지 않습니다.
- **미지원 / 알 수 없음**: `전체` 탭과 게임별 탭이 **숨겨지고** `공통` 탭만 남습니다.
- **항상 유지되는 것**: `공통` 스크립트와 유틸 5종(걷기 속도·점프력·무한 점프·FPS 부스터·Cleanup), 그리고 `즐겨찾기`·`설정` 탭은 어떤 상태에서도 그대로 쓸 수 있습니다.

## 들어 있는 기능

| 탭 | 기능 |
|---|---|
| **홈** | 현재 게임 상태(배지·안내 문구), **[🎮 지원 게임 보기]**, 검색어 입력(제목·게임 이름, 대소문자 무시) → 검색 결과 드롭다운 → 선택한 스크립트 실행, 검색어 지우기, 허브 정보 |
| **전체** | 지원 게임에서는 "공통 + 현재 게임" 스크립트. 미지원/알 수 없음 상태에서는 숨김 |
| **공통 / 게임별 탭** | 등록된 스크립트마다 `▶ 실행` 버튼과 `☆ 즐겨찾기 토글` 버튼. 실행 결과는 Rayfield 알림으로 성공/실패 표시 |
| **즐겨찾기** | 즐겨찾기 목록에서 골라 실행 + 스크립트별 켜고 끄기 토글 |
| **유틸** | 걷기 속도 슬라이더, 점프력 슬라이더, 무한 점프 토글, FPS 부스터 버튼, 전체 원상복구(Cleanup) 버튼 |
| **설정** | 실행 결과 알림 켜기/끄기, 즐겨찾기 파일 저장(지원 실행기만), 저장/불러오기 버튼, 허브 닫기(Cleanup 자동) |

## 유틸 탭 자세히

| 기능 | 조작 | 원래 값 백업 / 복구 |
|---|---|---|
| **걷기 속도** | 슬라이더 16~150 (기본 16) | 처음 만진 Humanoid 의 `WalkSpeed` 를 백업, Cleanup 에서 원복. 리스폰(`CharacterAdded`)되면 새 Humanoid 에도 자동 적용 |
| **점프력** | 슬라이더 50~250 (기본 50) | `UseJumpPower = true`(가능한 환경에서만) + `JumpPower` 조절, 원래 `JumpPower`·`UseJumpPower` 백업 후 Cleanup 원복 |
| **무한 점프** | 토글 켜기/끄기 | 켜면 `UserInputService.JumpRequest` 연결 → 점프 요청마다 `ChangeState(Enum.HumanoidStateType.Jumping)`. 끄면 `conn:Disconnect()` 로 연결 해제 |
| **FPS 부스터** | 버튼 | `workspace:GetDescendants()` 의 모든 `BasePart` 재질을 `SmoothPlastic` 으로 변경. **처음 만진 파트만** 원래 재질을 백업(두 번 눌러도 원본이 덮이지 않음) |
| **전체 원상복구** | 버튼 | 등록된 복구 함수를 **역순으로 pcall 실행** — 유틸 UI 기본값 복원 → 리스폰 연결 해제 → FPS 재질 원복 → 무한 점프 연결 해제 → 점프력 원복 → 걷기 속도 원복, 마지막에 Rayfield 알림 |

- 유틸 5종은 게임 감지 상태와 무관하게 항상 사용할 수 있습니다.
- 캐릭터가 없거나 Humanoid 를 못 찾으면 에러 대신 안내 알림만 뜹니다.
- `CharacterAdded` 리스폰 대응은 연결이 실패해도 기능 자체는 동작합니다.

## 설정 탭 자세히

- **실행 결과 알림** (기본 켜짐): 끄면 실행 성공·검색 결과 알림을 생략합니다. **실패·오류 알림은 항상 표시**됩니다.
- **즐겨찾기 파일 저장** (기본 켜짐): 실행기가 `writefile`/`readfile`/`isfile` 을 지원하면 즐겨찾기 ID 를 `seoyul_hub_favs.json` 에 저장하고 시작할 때 복원합니다. 지원하지 않는 실행기에서는 아무 에러 없이 조용히 넘어갑니다(즐겨찾기는 그 세션에만 유지).
- **지금 즐겨찾기 저장 / 저장된 즐겨찾기 불러오기 / 파일 저장 지원 확인** 버튼으로 수동 제어·확인.
- **허브 닫기**: `Rayfield:Destroy()` 전에 Cleanup 을 자동 실행해서 이동 속도·점프력·재질을 원래대로 돌려놓습니다.

## 안전 설계

- **서버 명령·RemoteEvent를 쓰지 않습니다.** 모든 코드는 클라이언트에서만 실행됩니다.
- 게임 감지는 `PlaceId`·`GameId` 같은 읽기 전용 값을 보는 것뿐이며, 게임이나 서버에 어떤 요청도 보내지 않습니다. 감지 중 오류는 `pcall` 로 흡수해 상태를 `unknown` 으로만 낮춥니다.
- 스크립트 실행은 `pcall` + `loadstring`으로 감싸서, 스크립트 하나가 에러를 내도 허브 창은 죽지 않고 "실행 실패" 알림만 뜹니다.
- 유틸 기능은 전부 `pcall` 로 감싸고, 실행기·게임에 따라 없는 API(`writefile`, `readfile`, `JumpRequest`, `UseJumpPower` 등)는 조용히 건너뜁니다.
- Rayfield 로더를 못 받으면 콘솔 경고 + 코어 알림만 남기고 조용히 종료합니다.
- 개인정보(토큰·이메일·전화번호)는 코드와 이 문서에 들어 있지 않습니다.

## 구조

```lua
-- [CORE 섹션] 데이터 규격: { id, title, game, code, isFavorite }
HubCore.GetCategories()          -- { "전체", "즐겨찾기", 게임별... } (감지 스코프 반영)
HubCore.GetScripts(category, q)  -- 복사본 목록 반환 (UI에서 수정해도 원본 유지)
HubCore.ToggleFavorite(id)       -- (성공, 새 상태|에러 메시지)
HubCore.RunScript(id)            -- pcall + loadstring 안전 실행, (성공, 메시지)

-- [UTIL 섹션] 클라이언트 유틸 엔진
HubUtil.SetWalkSpeed(value)      -- 걷기 속도 적용 (원래 값 자동 백업)
HubUtil.SetJumpPower(value)      -- 점프력 적용 (UseJumpPower 포함)
HubUtil.SetInfiniteJump(true)    -- JumpRequest 연결 / false 면 Disconnect
HubUtil.FpsBoost()               -- BasePart 재질 백업 후 SmoothPlastic
HubUtil.OnCleanup(fn)            -- 복구 함수 등록
HubUtil.Cleanup()                -- 등록된 복구 함수 역순 pcall 실행
HubUtil.IsCleaning()             -- 복구 중 재진입 방지용

-- [HubGame 섹션] 게임 감지 + 스코프 필터 + 4상태 판정
HubGame.Detect(placeId, gameId)  -- 순수 함수: placeId/gameId → supported|unsupported|unknown
HubGame.GetCurrent(force)        -- 현재 상태 (첫 호출만 실제 감지, force=true 면 캐시 무시)
HubGame.ClearCache()             -- 캐시 비우기
HubGame.GetSupportedGames()      -- 지원 게임 목록 (gameKey, displayName, universeId)
HubGame.SetGameScope(gameKey)    -- 스코프 지정 (nil/"전체" = 전체)
HubGame.GetGameScope()           -- 지금 스코프
HubGame.ApplyDetectedScope()     -- 현재 게임 기준 기본 스코프 적용
HubGame.GetUiState()             -- UI 분기값: kind = supported_ready|supported_preparing|unsupported|unknown

-- [UI 섹션] Rayfield:CreateWindow → 탭/입력/드롭다운/버튼/토글/슬라이더 생성
```

## 스크립트 추가하는 법

`script-hub.lua`의 CORE 섹션에 있는 `scripts` 표에 한 줄 추가하면 탭과 검색에 자동으로 나타납니다. (`id`는 겹치지 않게)

```lua
{ id = 6, title = "내 스크립트", game = "킹피스 (King Legacy)",
  code = [[ print("여기에 실제 코드") ]], isFavorite = false },
```

- `game` 에 게임 이름을 넣으면 그 이름의 탭이 생깁니다. `game = "공통"` 은 모든 상태에서 보입니다.
- `isFavorite = true`로 두면 처음부터 즐겨찾기 탭에 들어갑니다.

### 지원 게임 추가하는 법

HubGame 섹션의 `SUPPORTED` 목록에 정의를 한 줄 추가하면 감지·스코프 필터·4상태 판정이 함께 따라옵니다.

```lua
local MY_GAME = {
    gameKey     = "mygame",
    displayName = "내 게임",
    universeId  = 0000000000,          -- game.GameId
    scriptCount = 0,                    -- 전용 스크립트 개수 (0이면 supported_preparing)
    placeIds    = { [0000000000] = true }, -- game.PlaceId 들
}
local SUPPORTED = { KING_LEGACY, MY_GAME }
```

`scripts` 의 `game` 값은 `HubGame` 의 `GAME_ALIASES`(예: `["킹피스"] = "kinglegacy"`)로 정규화되므로, 새 게임을 넣을 때 별칭도 한 줄 맞춰 주세요.

## 검증

v2.1.0 기준 (Lua 5.1 / 5.2 / 5.3 / 5.4 / LuaJIT 2.1):

- **전체 파일 문법 검사 통과**, 5개 런타임 **컴파일 5/5 PASS**
- 실제 Rayfield API 시그니처(`CreateWindow`, `CreateTab`, `CreateSection`, `CreateParagraph`, `CreateInput`, `CreateDropdown`, `CreateButton`, `CreateToggle`, `CreateSlider`, `Notify`, `Refresh`, `Set`, `Destroy`)를 모사한 테스트 환경에서 **런타임 12케이스 · 검사 307개 FAIL 0**
  - 감지: 킹피스 본편 `4520749081` / Second Sea `6381829480` / Third Sea `15759515082` / Golden Arena `5931540094` → `supported_preparing`, UniverseId `1451439645` 만 일치해도 지원 판정
  - 미지원(`12345`/`99999`) → `unsupported`, `0`/`0`·`nil`/`nil`·`GetService` 오류 → `unknown`
  - `scriptCount = 1` 변형 → `supported_ready`
  - 상태별 탭 구성·홈 배지·안내 문구·시작 알림 문구, [🎮 지원 게임 보기] 알림 내용
  - 모든 상태에서 공통 스크립트 3개 노출·실행(`loadstring`), 유틸 5종 접근
  - Rayfield `HttpGet` 차단 → 창 없이 경고 + StarterGui 알림, `CreateParagraph` 미지원 → 섹션 폴백
  - 스크립트 실행·검색·즐겨찾기 동기화·파일 저장/복원, 유틸 적용/리스폰 재적용/Cleanup 원복
- Rayfield 는 목(mock)으로 검증했습니다. 실기기(실행기)에서의 시각 확인은 별도로 필요합니다.

## 변경 기록

### v2.1.0

- **지원 게임 자동 감지** (`HubGame` 섹션): `PlaceId`/`UniverseId` 로 현재 게임 판정, 킹피스(본편·Second Sea·Third Sea·Golden Arena) 지원
- **4상태 UI 분기**: `supported_ready` / `supported_preparing` / `unsupported` / `unknown` — 홈 배지·안내 문구, 시작 알림, 탭 구성이 상태에 따라 바뀜
- **스코프 필터**: 미지원/알 수 없음 상태에서 `전체`·게임별 탭 숨김, 지원 게임에서는 해당 게임 범위만 노출. `공통` 스크립트와 유틸 5종은 항상 유지
- **[🎮 지원 게임 보기]** 버튼과 `supported_preparing` 게임 탭(준비 중 안내) 추가
- 실행 명령·유틸·설정 기능은 v2.0.0 그대로 (하위 호환)

### v2.0.0

- 유틸 탭(걷기 속도·점프력·무한 점프·FPS 부스터·Cleanup)과 설정 탭(알림·즐겨찾기 파일 저장·허브 종료) 추가

## 크레딧 / 주의

- UI: **Rayfield Interface Suite** by Sirius (https://sirius.menu/rayfield)
- 각 게임의 이용약관을 확인하고 사용하세요. 계정 제재 등 사용에 따른 책임은 사용자에게 있습니다.
