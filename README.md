# 서율 컴퍼니 스크립트 허브

클라이언트 실행기(Executor)에서 **한 줄**로 불러와 쓰는 단일 파일 스크립트 허브입니다. (현재 버전 **v2.3.7**)
UI는 오픈소스 라이브러리 [Rayfield](https://sirius.menu/rayfield)를 사용하고, 스크립트 데이터·안전 실행 엔진(`HubCore`)·클라이언트 유틸 엔진(`HubUtil`)·게임 감지 엔진(`HubGame`)·게임 전용 모듈 자동 로드 엔진(`HubLoader`)·킹피스 전용 모듈(`HubKing`)·키 검증 게이트(`KeyGate`)·P 스플래시(`IntroSplash`)가 이 파일 하나에 들어 있습니다.

배포되는 `script-hub.lua` 는 **난독화 빌드**(문자열 암호화 + LZSS + RC4 + base64 로더)입니다. 실행 방법과 동작은 평문 소스와 같고, 평문 소스는 비공개 저장소에서 관리합니다.

## 바로 실행하기

실행기 콘솔에 아래 한 줄을 붙여 넣으면 됩니다. (v2.0.0 이후 주소·명령은 그대로)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
```

v2.3.7 부터는 **키가 있어야 기능이 열립니다.** 디스코드 PickleHub 서버 `#get-key` 에서 `🔑 Get 24h Key` 를 누른 뒤, 허브 창이 뜨면 키를 넣으세요. 실행기에 `getgenv().script_key` 가 있으면 자동으로 인증합니다.

## v2.3.7: 키 검증(KeyGate) · 영어 UI · P 스플래시

- **키 검증(KeyGate)**: 실행하면 PickleHub 검증 서버(`https://picklehub-keys.picklehub.workers.dev/v1/key/verify`)로 키를 `POST` 하고, 유효한 키를 받은 기기에서만 기능이 열립니다. 서버에는 키 원문이 아니라 SHA-256 해시만 저장됩니다.
- **기기 1대 결속(HWID)**: 첫 검증 때 실행기의 기기 ID 가 그 키에 묶입니다. 기기를 바꾸면 `#get-key` 의 `🔄 Reset HWID` 로 초기화하세요. 기기 ID 를 읽을 수 없는 실행기에서는 보안상 실행을 막습니다(fail-closed).
- **영어 UI**: 사용자에게 보이는 탭·버튼·안내·알림 문구를 모두 영어로 통일했습니다.
- **P 스플래시**: 실행 직후 초록 배경 위에 P 로고가 뜨고, 회전하는 링이 위에서 내려와 P 주위를 돕니다. 로딩 진행률이 차오른 뒤 링이 아래로 빠지고 P 가 페이드아웃되면서 허브 창이 열립니다. (P는 화면 중앙 고정 · 링만 분리해 회전·퇴장)
- **실기 수정**: `Compat.waitGameLoaded` 가 로블록스 `game`(type 이 `userdata`)을 table 로 오판해 매 실행마다 15초를 기다리던 문제를 고쳤습니다. 요청 본문용 `jsonEscape` 도 문자를 지우는 방식에서 정상 이스케이프로 바꿨습니다.
- **키 게이트 보안 강화(#925)**: 발급 키는 `seoyul_hub_key.json` 에 저장되지만 **매 실행마다 서버에서 다시 검증**합니다(저장된 키만으로는 열리지 않음). 확인 중에 누른 실행은 보류되지 않으므로 인증이 끝나면 다시 눌러야 합니다. 광고 링크형 키 형식만 통과시키던 경로와 알 수 없는 검증 모드의 폴백을 없애 **검증이 불가능하면 닫히는 쪽(fail-closed)** 으로 바꿨고, 자동 로드도 같은 키 게이트를 통과해야 모듈을 실행합니다. **Clear key** 는 세션과 함께 저장된 키 파일도 지웁니다.
- **디스코드 초대**: **Access / Key** 탭의 **💬 Join Discord** 버튼을 누르면 PC 에서 실행 중인 디스코드 앱으로 **영구 초대**를 보냅니다(`127.0.0.1:6463` RPC). 앱이 꺼져 있거나 실행기가 로컬 RPC 를 막으면 초대 링크를 클립보드에 복사합니다.

## v2.2.0: 2단계 — 게임 전용 모듈

v2.1.0 의 게임 감지 위에 **게임 전용 모듈**을 얹었습니다. 감지된 게임에 맞는 모듈을 따로 불러오고, 그 모듈이 자기 스크립트를 허브에 등록합니다.

### `HubLoader` 자동 로드 엔진

- 감지된 게임에 등록된 모듈이 있으면 `HubLoader.Load()` 가 그 모듈을 불러옵니다. 모듈은 실패해도 허브를 죽이지 않고, `pcall` 로 감싸 상태값만 남깁니다.
- 상태는 6가지입니다: `idle`(아직 호출 안 함) · `disabled`(꺼짐) · `unsupported`(미지원 게임) · `not_registered`(모듈 미등록) · `failed`(로드 실패) · `loaded`(로드 완료).
- **자동 로드는 기본 꺼짐**입니다. 설정 탭에서 직접 켜야 하며, 켜고 끄는 값은 세션 단위로만 유지됩니다(파일 저장 없음).
- 실패 뒤에는 **자동으로 다시 시도하지 않습니다.** 설정 탭의 **[자동 로드 다시 시도]** 를 눌렀을 때만 `failed` 상태에서 한 번 더 시도합니다.
- 미지원/판별 불가 게임에서는 토글을 켜도 **UI 단계에서 먼저 막고** 로드 자체를 시도하지 않습니다.

| `state` | 홈 상태줄 끝에 붙는 문구 | 설정 토글 |
|---|---|---|
| `idle` | ` · 자동 로드 꺼짐` | 켜면 `loaded` / `failed` / `not_registered` 로 |
| `disabled` | ` · 자동 로드 꺼짐` (로드 이력이 있으면 ` · 자동 로드 꺼짐 (이미 불러온 기능 유지)`) | 유지 |
| `loaded` | ` · 자동 로드 켜짐 · 로드 완료` | 유지 |
| `failed` | ` · 전용 모듈 로드에 실패했어요 (설정 탭에서 다시 시도)` | 유지(켜짐) |
| `not_registered` | ` · 이 게임 모듈이 아직 등록되지 않았어요` | 유지 |
| `unsupported` | 문구 없음(기존 4분기 안내 그대로) | 자동으로 꺼짐 |

### 킹피스 1차 전용 기능 6종 (`HubKing`)

킹피스 감지 시 전용 모듈이 자기 기능 6종을 허브에 **등록**합니다. 등록만 하고 **자동 실행은 하지 않으며**, 킹피스 탭 카드나 검색에서 직접 실행합니다.

| # | 기능 | 하는 일 |
|---|---|---|
| 1 | **내 캐릭터 상태** | 체력·최대 체력, 현재 좌표를 콘솔에 출력 |
| 2 | **서버 플레이어 목록** | 같은 서버의 플레이어 이름과 내 위치로부터의 거리를 콘솔에 출력 |
| 3 | **현재 좌표 저장** | 지금 위치를 실행기 환경(`getgenv()`/`_G`)에 저장 |
| 4 | **저장 좌표로 복귀** | 저장한 좌표로 이동 (클라이언트 전용, 서버가 위치를 되돌릴 수 있음) |
| 5 | **시야각 90으로** | 카메라 `FieldOfView` 를 90으로 (되돌리려면 70) |
| 6 | **HUD (인원·FPS·PlaceId)** | 화면 왼쪽 위에 서버 인원·FPS·PlaceId HUD 표시 (다시 누르면 끔) |

- 6종 모두 **100% 클라이언트 전용**이며 서버 명령·RemoteEvent 를 쓰지 않습니다.
- 등록된 개수가 `HubGame` 의 `scriptCount` 로 그대로 연동되어, 킹피스는 이제 시작부터 `supported_ready`(🟢) 이고 킹피스 탭에 6개 카드가 보입니다.

### UI: 자동 로드 토글 · 홈 상태줄 · [다시 시도]

- **홈 탭 상태줄**: 기존 게임 상태 배지·안내 옆에 자동 로드 상태를 덧붙여 보여 줍니다. Rayfield 가 `CreateLabel` 을 지원하면 토글 후 문구가 **바로 갱신**되고, 없으면 문단으로 한 번 보여 줍니다.
- **설정 탭 `자동 로드 (지원 게임 전용 모듈)` 토글**: 켜고 끄기. 미지원 게임에서 켜면 안내 알림 뒤 토글이 **자동으로 되돌아갑니다**(콜백 재진입 방지 가드 포함).
- **설정 탭 `자동 로드 다시 시도` 버튼**: `failed` 상태에서만 동작하고, 그 외에는 "다시 시도할 내용이 없어요" 안내만 뜹니다.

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
- `supported_preparing` 은 지원 게임으로 감지됐지만 그 게임 전용 스크립트가 아직 0개일 때입니다. v2.2.0 부터는 킹피스 기능 6종이 시작 시 등록되므로 실제 킹피스에서는 🟢 `supported_ready` 로 열리고, 준비 중(🟡)은 모듈 등록이 실패한 경우에만 나옵니다.
- 홈 탭의 **[🎮 지원 게임 보기]** 버튼을 누르면 지원 중인 게임과 UniverseId 목록을 읽기 전용 알림으로 보여 줍니다.

### 스코프 필터 (탭이 줄어드는 이유)

감지된 게임에 맞춰 스크립트 목록이 자동으로 좁혀집니다.

- **지원 게임**: `전체` = 공통 스크립트 + 현재 게임 스크립트. 다른 게임의 탭과 스크립트는 보이지 않습니다.
- **미지원 / 알 수 없음**: `전체` 탭과 게임별 탭이 **숨겨지고** `공통` 탭만 남습니다.
- **항상 유지되는 것**: `공통` 스크립트와 유틸 5종(걷기 속도·점프력·무한 점프·FPS 부스터·Cleanup), 그리고 `즐겨찾기`·`설정` 탭은 어떤 상태에서도 그대로 쓸 수 있습니다.

## 들어 있는 기능

| 탭 | 기능 |
|---|---|
| **홈** | 현재 게임 상태(배지·안내 문구)·자동 로드 상태줄, **[🎮 지원 게임 보기]**, 검색어 입력(제목·게임 이름, 대소문자 무시) → 검색 결과 드롭다운 → 선택한 스크립트 실행, 검색어 지우기, 허브 정보 |
| **전체** | 지원 게임에서는 "공통 + 현재 게임" 스크립트(킹피스 기준 9개). 미지원/알 수 없음 상태에서는 숨김 |
| **공통 / 게임별 탭** | 등록된 스크립트마다 `▶ 실행` 버튼과 `☆ 즐겨찾기 토글` 버튼. 실행 결과는 Rayfield 알림으로 성공/실패 표시. **킹피스** 탭에는 전용 기능 6종 |
| **즐겨찾기** | 즐겨찾기 목록에서 골라 실행 + 스크립트별 켜고 끄기 토글 |
| **유틸** | 걷기 속도 슬라이더, 점프력 슬라이더, 무한 점프 토글, FPS 부스터 버튼, 전체 원상복구(Cleanup) 버튼 |
| **설정** | 실행 결과 알림 켜기/끄기, **자동 로드 토글·다시 시도 버튼**, 즐겨찾기 파일 저장(지원 실행기만), 저장/불러오기 버튼, 허브 닫기(Cleanup 자동) |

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
- **자동 로드 (지원 게임 전용 모듈)** (기본 꺼짐): 켜면 감지된 게임의 전용 모듈을 불러옵니다. 미지원/판별 불가 게임에서 켜면 안내 알림 뒤 토글이 자동으로 돌아갑니다. 켜고 끈 값은 세션 동안만 유지됩니다.
- **자동 로드 다시 시도**: `failed` 일 때만 동작합니다. 실패 원인은 알림에 80자까지 표시합니다.
- **즐겨찾기 파일 저장** (기본 켜짐): 실행기가 `writefile`/`readfile`/`isfile` 을 지원하면 즐겨찾기 ID 를 `seoyul_hub_favs.json` 에 저장하고 시작할 때 복원합니다. 지원하지 않는 실행기에서는 아무 에러 없이 조용히 넘어갑니다(즐겨찾기는 그 세션에만 유지).
- **지금 즐겨찾기 저장 / 저장된 즐겨찾기 불러오기 / 파일 저장 지원 확인** 버튼으로 수동 제어·확인.
- **허브 닫기**: `Rayfield:Destroy()` 전에 Cleanup 을 자동 실행해서 이동 속도·점프력·재질을 원래대로 돌려놓습니다.

## 킹피스 전용 기능 자세히

- 시작 시 `HubKing.Register()` 가 6종을 허브 스크립트로 **등록만** 합니다(자동 실행 없음). 여러 번 불려도 1회만 등록합니다.
- 자동 로드가 켜져 있으면 `HubLoader` 가 `HubKing.OnAutoLoad()` 를 불러 "킹피스 모듈 준비 완료 (6개 기능)" 를 돌려줍니다. 이때도 6종을 실행하지는 않습니다.
- 실행 결과는 다른 스크립트와 똑같이 `pcall` + `loadstring` 으로 감싸여, 하나가 실패해도 허브 창은 살아 있습니다.
- 저장 좌표는 실행기 환경(`getgenv()`/`_G`)에만 있고, 실행기를 닫으면 사라집니다.

## 안전 설계

- **서버 명령·RemoteEvent를 쓰지 않습니다.** 모든 코드는 클라이언트에서만 실행됩니다.
- 게임 감지는 `PlaceId`·`GameId` 같은 읽기 전용 값을 보는 것뿐이며, 게임이나 서버에 어떤 요청도 보내지 않습니다. 감지 중 오류는 `pcall` 로 흡수해 상태를 `unknown` 으로만 낮춥니다.
- 자동 로드도 클라이언트 안에서 모듈 함수를 부르는 것뿐입니다. 모듈 로드가 실패해도 `pcall` 로 잡아 상태값(`failed`)만 남기고, 공통 스크립트·유틸은 그대로 쓸 수 있습니다.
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
HubCore.RegisterScript(data)     -- 게임 모듈이 스크립트 등록, 등록된 id 반환 (실패 시 nil, 이유)
HubCore.CountScripts(gameName)   -- 전체(또는 그 게임) 등록 개수

-- [UTIL 섹션] 클라이언트 유틸 엔진
HubUtil.SetWalkSpeed(value)      -- 걷기 속도 적용 (원래 값 자동 백업)
HubUtil.SetJumpPower(value)      -- 점프력 적용 (UseJumpPower 포함)
HubUtil.SetInfiniteJump(true)    -- JumpRequest 연결 / false 면 Disconnect
HubUtil.FpsBoost()               -- BasePart 재질 백업 후 SmoothPlastic
HubUtil.OnCleanup(fn)            -- 복구 함수 등록
HubUtil.Cleanup()                -- 등록된 복구 함수 역순 pcall 실행
HubUtil.IsCleaning()             -- 복구 중 재진입 방지용

-- [HubGame 섹션] 게임 감지 + 스코프 필터 + 4상태 판정
HubGame.Detect(placeId, gameId)         -- 순수 함수: placeId/gameId → supported|unsupported|unknown
HubGame.GetCurrent(force)               -- 현재 상태 (첫 호출만 실제 감지, force=true 면 캐시 무시)
HubGame.ClearCache()                    -- 캐시 비우기
HubGame.GetSupportedGames()             -- 지원 게임 목록 (gameKey, displayName, universeId)
HubGame.SetGameScope(gameKey)           -- 스코프 지정 (nil/"전체" = 전체)
HubGame.GetGameScope()                  -- 지금 스코프
HubGame.ApplyDetectedScope()            -- 현재 게임 기준 기본 스코프 적용
HubGame.GetUiState()                    -- UI 분기값: kind = supported_ready|supported_preparing|unsupported|unknown
HubGame.RegisterScriptCount(gameKey, n) -- 모듈이 실제 등록 개수를 알려 줄 때 (scriptCount 갱신 + 캐시 비움)

-- [HubLoader 섹션] 게임 전용 모듈 자동 로드
HubLoader.Register(gameKey, module)     -- gameKey → 모듈 { OnAutoLoad = function(gameInfo) ... end }
HubLoader.GetStatus()                   -- { state, enabled, loaded, gameKey, message }
HubLoader.IsEnabled()                   -- 자동 로드 켜짐 여부
HubLoader.IsLoaded(gameKey)             -- 그 게임 모듈을 이미 불러왔는지
HubLoader.Load(gameInfo, enabled)       -- (loaded 여부, 상태) — gameInfo 없으면 GetCurrent() 사용
HubLoader.SetEnabled(enabled)           -- 켜고 끄기 (끄면 이미 불러온 기능은 유지)
HubLoader.Retry()                       -- failed 일 때만 한 번 더 시도

-- [KING LEGACY 섹션] 킹피스 전용 모듈
HubKing.Register()                      -- 기능 6종을 HubCore 에 등록 (1회만) + scriptCount 연동
HubKing.OnAutoLoad(gameInfo)            -- HubLoader 진입점 — 등록만, (성공, 메시지) 반환
HubKing.RunFeature(id)                  -- 등록된 킹피스 기능 실행 (성공, 메시지)
HubKing.GetFeatures()                   -- { {id, title}, ... }
HubKing.GetUiSummary()                  -- UI 표시용 { gameKey, displayName, scriptCount, featureCount }

-- [UI 섹션] Rayfield:CreateWindow → 탭/입력/드롭다운/버튼/토글/슬라이더 생성
```

## 스크립트 추가하는 법

`script-hub.lua`의 CORE 섹션에 있는 `scripts` 표에 한 줄 추가하면 탭과 검색에 자동으로 나타납니다. (`id`는 겹치지 않게)

> 공개 저장소의 `script-hub.lua` 는 난독화 빌드라 직접 고칠 수 없습니다. 수정은 비공개 저장소의 평문 소스에서 하고, 난독화 빌드로 다시 배포합니다. 아래는 평문 소스 기준 설명입니다.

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
    universeId  = 0000000000,           -- game.GameId
    scriptCount = 0,                    -- 전용 스크립트 개수 (0이면 supported_preparing)
    placeIds    = { [0000000000] = true }, -- game.PlaceId 들
}
local SUPPORTED = { KING_LEGACY, MY_GAME }
```

`scripts` 의 `game` 값은 `HubGame` 의 `GAME_ALIASES`(예: `["킹피스"] = "kinglegacy"`)로 정규화되므로, 새 게임을 넣을 때 별칭도 한 줄 맞춰 주세요.

### 게임 전용 모듈 추가하는 법

새 게임 모듈은 함수 두 개만 만들면 됩니다. 등록 개수를 꼭 `HubGame.RegisterScriptCount` 로 알려 주세요(그래야 `supported_preparing` → `supported_ready` 로 바뀝니다).

```lua
local MyGame = {}
function MyGame.OnAutoLoad(gameInfo)          -- 자동 로드 시 불릴 진입점
    local id = HubCore.RegisterScript({ title = "내 게임 · 기능", game = "내 게임", code = [[ ... ]] })
    if not id then return false, "등록 실패" end
    HubGame.RegisterScriptCount("mygame", 1)
    HubGame.ClearCache()
    return true, "내 게임 모듈 준비 완료 (1개 기능)"
end
HubLoader.Register("mygame", MyGame)
```

## 검증

v2.3.7 기준: `test/run_tests.py` **정적 검사 114개 · 런타임 24개 시나리오 전부 PASS (FAIL 0)** — Lua 5.1 문법 컴파일, 사용자 노출 한글 0건, 버전·섹션·내장 로고 PNG 검사와 함께, 실행기 호환(제노 · 트윈/GUI/Canvas/UIScale 미지원 · 파일/에셋 미지원 · watchdog)과 키 검증(자동 인증·실패·타임아웃·위조 세션·HWID 없음·**저장 키 재검증**) 흐름까지 24개 시나리오로 확인합니다. 배포하는 난독화 빌드도 같은 24개 시나리오(early_finish 3종은 암호화 전 주입 빌드)와 **디스코드 RPC 요청 실캡처**를 통과했습니다.

v2.2.0 기준 (Lua 5.1 / 5.2 / 5.3 / 5.4 / LuaJIT 2.1):

- **전체 파일 문법(컴파일) 검사 5개 런타임 5/5 PASS**
- 실제 Rayfield API 시그니처(`CreateWindow`, `CreateTab`, `CreateSection`, `CreateLabel`, `CreateParagraph`, `CreateInput`, `CreateDropdown`, `CreateButton`, `CreateToggle`, `CreateSlider`, `Notify`, `Refresh`, `Set`, `Destroy`)를 모사한 테스트 환경에서 **런타임 21개 시나리오 · 검사 399개 FAIL 0**
  - 감지: 킹피스 본편 `4520749081` / Second Sea `6381829480` / Third Sea `15759515082` / Golden Arena `5931540094`, UniverseId `1451439645` 만 일치해도 지원 판정 → `supported_ready` · 킹피스 탭 6개
  - 미지원(`12345`/`99999`) · 판별 불가(`0`/`0`·`nil`/`nil`·`GetService` 오류) → 각 분기 탭 구성·공통 3개·유틸 5종 유지
  - 자동 로드: 켜기(`loaded`) → 끄기(`disabled`, 실패 알림 없음) · 로드 실패 → `failed` → **[다시 시도]** → `loaded` · 로드 예외 → 계속 `failed` · 모듈 미등록 → `not_registered` · 미지원 게임에서 토글 켜기 → 자동 꺼짐 · 시작부터 켜짐 → 시작 시 1회 로드
  - UI 폴백: `CreateLabel` 없음 → 문단 폴백 · `CreateParagraph` 없음 → 섹션 폴백 · Rayfield `HttpGet` 차단 → 창 없이 경고 + StarterGui 알림
  - 스크립트 실행·검색·즐겨찾기 동기화·파일 저장/복원, 유틸 적용/리스폰 재적용/Cleanup 원복, 정적 구조 검사(`HUB_VERSION 2.2.0`, 필수 API 존재, 섹션 순서)
- Rayfield 는 목(mock)과 실제 API 소스 대조로 검증했습니다. 실기기(실행기)에서의 시각 확인은 별도로 필요합니다.

## 변경 기록

### v2.3.7

- **버전 표기 통일**: 코드 `HUB_VERSION`·머리말·이 문서·디스코드 `#loader` 패널 표기를 모두 `v2.3.7` 로 맞췄습니다. (아래 v2.3.6 내용과 같은 파일)
- **보안 패치(#925)**: 저장 키는 기동 시 서버 재검증 · 확인 중 보류 실행 제거 · adlink 형식 프리패스와 미지원 모드 폴백 제거(fail-closed) · 자동 로드 게이트 · Clear key 시 저장 키 삭제
- **디스코드 초대**: Access / Key 탭 **💬 Join Discord** — 디스코드 앱 자동 초대(영구 초대), 실패 시 링크 복사
- **배포본 난독화**: 공개 `script-hub.lua` 를 난독화 빌드로 교체(평문 소스는 비공개 저장소)

### v2.3.6

- **KeyGate 키 검증**: `POST {key, game_id, client_version, hwid}` → `200 {status:"authorized", session_token, expires_at}` 계약 v1. 거부 코드별 안내(`invalid_key`·`expired`·`revoked`·`rate_limited`·`unavailable`·`hwid_mismatch`)
- **기기 결속(HWID)** 과 **기존 키 복구**: 같은 사람이 다시 발급을 요청하면 새 키 대신 기존 키 상태를 돌려주고, 기기 변경 시 Reset HWID
- **영어 UI 전환**과 **P 스플래시**(실제 P 로고 PNG · 회전 링 · 로딩 진행률 · 로드 완료 후 퇴장)
- **실기 수정**: `waitGameLoaded` 의 `type(game)` 오판으로 인한 15초 대기 제거, `jsonEscape` 정상화

### v2.2.0

- **게임 전용 모듈 자동 로드** (`HubLoader` 섹션): `idle·disabled·unsupported·not_registered·failed·loaded` 6상태, `Register`·`Load`·`SetEnabled`·`Retry`·`GetStatus`
- **킹피스 1차 전용 기능 6종** (`HubKing` 섹션): 내 캐릭터 상태 · 서버 플레이어 목록 · 현재 좌표 저장 · 저장 좌표로 복귀 · 시야각 90으로 · HUD(인원·FPS·PlaceId). 시작 시 등록만, 자동 실행 없음
- **모듈용 등록 API**: `HubCore.RegisterScript` · `HubCore.CountScripts` · `HubGame.RegisterScriptCount` — 등록 개수가 `scriptCount`·UI 상태에 바로 반영
- **UI**: 설정 탭 `자동 로드` 토글과 `[다시 시도]` 버튼, 홈 상태줄에 자동 로드 상태 표시(`CreateLabel` 있으면 즉시 갱신)
- 실행 명령·감지·유틸·설정의 기존 기능은 v2.1.0 그대로 (하위 호환)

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
