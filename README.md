# 서율 컴퍼니 스크립트 허브

클라이언트 실행기(Executor)에서 **한 줄**로 불러와 쓰는 단일 파일 스크립트 허브입니다.
UI는 오픈소스 라이브러리 [Rayfield](https://sirius.menu/rayfield)를 사용하고, 스크립트 데이터와 안전 실행 엔진(`HubCore`)은 이 파일 하나에 들어 있습니다.

## 바로 실행하기

실행기 콘솔에 아래 한 줄을 붙여 넣으면 됩니다.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/yul4402/seoyul-script-hub/main/script-hub.lua"))()
```

## 들어 있는 기능

| 탭 | 기능 |
|---|---|
| **홈** | 검색어 입력(제목·게임 이름, 대소문자 무시) → 검색 결과 드롭다운 → 선택한 스크립트 실행, 검색어 지우기, 허브 정보 |
| **전체 / 게임별 탭** | 등록된 스크립트마다 `▶ 실행` 버튼과 `☆ 즐겨찾기 토글` 버튼. 실행 결과는 Rayfield 알림으로 성공/실패 표시 |
| **즐겨찾기** | 즐겨찾기 목록에서 골라 실행 + 스크립트별 켜고 끄기 토글 |

- 창 이름 `서율 컴퍼니 스크립트 허브`, 로딩 타이틀 `서율 컴퍼니 허브`
- 설정 파일 저장(ConfigurationSaving)은 **꺼 두었습니다** — 파일 시스템을 지원하지 않는 실행기에서도 에러가 나지 않습니다.
- 키 시스템 없음.

## 안전 설계

- **서버 명령·RemoteEvent를 쓰지 않습니다.** 모든 코드는 클라이언트에서만 실행됩니다.
- 스크립트 실행은 `pcall` + `loadstring`으로 감싸서, 스크립트 하나가 에러를 내도 허브 창은 죽지 않고 "실행 실패" 알림만 뜹니다.
- Rayfield 로더를 못 받으면 콘솔 경고 + 코어 알림만 남기고 조용히 종료합니다.
- 개인정보(토큰·이메일·전화번호)는 코드와 이 문서에 들어 있지 않습니다.

## 구조

```lua
-- [CORE 섹션] 데이터 규격: { id, title, game, code, isFavorite }
HubCore.GetCategories()          -- { "전체", "즐겨찾기", 게임별... }
HubCore.GetScripts(category, q)  -- 복사본 목록 반환 (UI에서 수정해도 원본 유지)
HubCore.ToggleFavorite(id)       -- (성공, 새 상태|에러 메시지)
HubCore.RunScript(id)            -- pcall + loadstring 안전 실행, (성공, 메시지)

-- [UI 섹션] Rayfield:CreateWindow → 탭/입력/드롭다운/버튼/토글 생성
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
- 실제 Rayfield API 시그니처(`CreateWindow`, `CreateTab`, `CreateInput`, `CreateDropdown`, `CreateButton`, `CreateToggle`, `Notify`, `:Refresh`, `:Set`)를 모사한 테스트 환경에서 로직 테스트 57개 통과 (스크립트 실행, 검색, 즐겨찾기 동기화, 컴파일 실패 알림, Rayfield 로드 실패 경로 포함)

## 크레딧 / 주의

- UI: **Rayfield Interface Suite** by Sirius (https://sirius.menu/rayfield)
- 각 게임의 이용약관을 확인하고 사용하세요. 계정 제재 등 사용에 따른 책임은 사용자에게 있습니다.
