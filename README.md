# 서율 컴퍼니 스크립트 허브

클라이언트 실행기(Executor)에서 **한 줄**로 불러와 쓰는 단일 파일 스크립트 허브입니다.
UI는 오픈소스 라이브러리 [Rayfield](https://sirius.menu/rayfield)를 사용하고, 스크립트 데이터·안전 실행 엔진(`HubCore`)·클라이언트 유틸 엔진(`HubUtil`)이 이 파일 하나에 들어 있습니다.

## 바로 실행하기

실행기 콘솔에 아래 한 줄을 붙여 넣으면 됩니다. (v2 에서도 주소는 그대로)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
```

## 들어 있는 기능

| 탭 | 기능 |
|---|---|
| **홈** | 검색어 입력(제목·게임 이름, 대소문자 무시) → 검색 결과 드롭다운 → 선택한 스크립트 실행, 검색어 지우기, 허브 정보 |
| **전체 / 게임별 탭** | 등록된 스크립트마다 `▶ 실행` 버튼과 `☆ 즐겨찾기 토글` 버튼. 실행 결과는 Rayfield 알림으로 성공/실패 표시 |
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

- 캐릭터가 없거나 Humanoid 를 못 찾으면 에러 대신 안내 알림만 뜹니다.
- `CharacterAdded` 리스폰 대응은 연결이 실패해도 기능 자체는 동작합니다.

## 설정 탭 자세히

- **실행 결과 알림** (기본 켜짐): 끄면 실행 성공·검색 결과 알림을 생략합니다. **실패·오류 알림은 항상 표시**됩니다.
- **즐겨찾기 파일 저장** (기본 켜짐): 실행기가 `writefile`/`readfile`/`isfile` 을 지원하면 즐겨찾기 ID 를 `seoyul_hub_favs.json` 에 저장하고 시작할 때 복원합니다. 지원하지 않는 실행기에서는 아무 에러 없이 조용히 넘어갑니다(즐겨찾기는 그 세션에만 유지).
- **지금 즐겨찾기 저장 / 저장된 즐겨찾기 불러오기 / 파일 저장 지원 확인** 버튼으로 수동 제어·확인.
- **허브 닫기**: `Rayfield:Destroy()` 전에 Cleanup 을 자동 실행해서 이동 속도·점프력·재질을 원래대로 돌려놓습니다.

## 안전 설계

- **서버 명령·RemoteEvent를 쓰지 않습니다.** 모든 코드는 클라이언트에서만 실행됩니다.
- 스크립트 실행은 `pcall` + `loadstring`으로 감싸서, 스크립트 하나가 에러를 내도 허브 창은 죽지 않고 "실행 실패" 알림만 뜹니다.
- 유틸 기능은 전부 `pcall` 로 감싸고, 실행기·게임에 따라 없는 API(`writefile`, `readfile`, `JumpRequest`, `UseJumpPower` 등)는 조용히 건너뜁니다.
- Rayfield 로더를 못 받으면 콘솔 경고 + 코어 알림만 남기고 조용히 종료합니다.
- 개인정보(토큰·이메일·전화번호)는 코드와 이 문서에 들어 있지 않습니다.

## 구조

```lua
-- [CORE 섹션] 데이터 규격: { id, title, game, code, isFavorite }
HubCore.GetCategories()          -- { "전체", "즐겨찾기", 게임별... }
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

-- [UI 섹션] Rayfield:CreateWindow → 탭/입력/드롭다운/버튼/토글/슬라이더 생성
```

## 스크립트 추가하는 법

`script-hub.lua`의 CORE 섹션에 있는 `scripts` 표에 한 줄 추가하면 탭과 검색에 자동으로 나타납니다. (`id`는 겹치지 않게)

```lua
{ id = 6, title = "내 스크립트", game = "게임이름",
  code = [[ print("여기에 실제 코드") ]], isFavorite = false },
```

`isFavorite = true`로 두면 처음부터 즐겨찾기 탭에 들어갑니다.

## 검증

- `luaparser`로 전체 파일 문법 검사 통과
- 실제 Rayfield API 시그니처(`CreateWindow`, `CreateTab`, `CreateInput`, `CreateDropdown`, `CreateButton`, `CreateToggle`, `CreateSlider`, `Notify`, `Refresh`, `Set`, `Destroy`)를 모사한 테스트 환경에서 로직 테스트 **135개 통과**
  - 스크립트 실행·검색·즐겨찾기 동기화, 컴파일 실패 알림
  - 유틸: 걷기 속도 적용/리스폰 재적용/Cleanup 원복, 점프력·`UseJumpPower` 원복, 무한 점프 켜기/끄기(연결 누수 없음), FPS 부스터(원본 재질 백업 유지)와 Cleanup 전체 복구
  - 설정: 실행 결과 알림 끄기(실패 알림은 유지), 파일 저장 미지원 실행기 폴백, 메모리 파일 시스템에서 저장·복원, 허브 닫기 시 Cleanup + Destroy

## 크레딧 / 주의

- UI: **Rayfield Interface Suite** by Sirius (https://sirius.menu/rayfield)
- 각 게임의 이용약관을 확인하고 사용하세요. 계정 제재 등 사용에 따른 책임은 사용자에게 있습니다.
