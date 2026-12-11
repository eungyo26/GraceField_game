# GRACE FIELD — Roblox (DAY X 준비의 하루)

2.5D 쿼터뷰 · PC 전용 · 서버당 1명. 기준 문서는 `GRACE FIELD.pdf`(DAY X, S01~S11), 수치는 `Grace_Field_참고데테.xlsx`.

## 작업 방식

| 무엇 | 어디서 관리 | 누가 |
|---|---|---|
| 코드 (`src/`) | 이 GitHub 저장소 → Rojo로 Studio에 자동 반영 | Claude + 개발 팀원 |
| 맵·모델·에셋 | Roblox Studio (Team Create) | 팀원 |
| UI·캐릭터 이미지 | 피그마 → `assets/`에 PNG → Studio에 업로드 → ID를 `Config.lua`에 입력 | 디자이너 → Claude → 팀원 |

**규칙**
- `StarterPlayerScripts/GFClient` 안의 스크립트는 **Studio에서 직접 고치지 마세요.** Rojo가 저장소 내용으로 덮어씁니다. 수정은 GitHub의 파일에서.
- 기존 에셋(약속의 네버랜드 원본)은 건드리지 않고 **복제(Ctrl+D)해서** `Workspace/GF` 폴더 안에 배치합니다.
- Rojo는 이 저장소에 있는 `GFClient` 폴더만 관리합니다. 맵이나 다른 스크립트는 지우거나 바꾸지 않습니다.

## 처음 세팅 (각자 1번, 15분)

1. **Rojo 설치** — 둘 중 하나
   - VS Code: 확장 프로그램에서 **"Rojo"** 설치 (가장 쉬움, Rojo 본체도 같이 설치됨)
   - 또는 [Aftman](https://github.com/LPGhatguy/aftman) 설치 후 이 폴더에서 `aftman install`
2. **Studio 플러그인 설치** — VS Code 확장 사용 시: 명령 팔레트(Ctrl+Shift+P) → `Rojo: Install Roblox Studio plugin`
3. **저장소 받기** — `git clone https://github.com/eungyo26/GraceField_game.git` (또는 GitHub Desktop)
4. **서버 켜기** — VS Code에서 이 폴더 열기 → 명령 팔레트 → `Rojo: Open menu` → `default.project.json` 옆의 ▶ 시작
   (터미널이면 `rojo serve`)
5. **Studio 연결** — 게임 파일 열기 → 플러그인 탭 → Rojo → **Connect**

연결되면 `StarterPlayer/StarterPlayerScripts/GFClient`가 생깁니다. 이후 GitHub에서 `git pull` 하면 Studio에 바로 반영됩니다.

> Team Create로 같이 작업할 때는 **한 명만 Rojo를 연결**하는 게 안전합니다. (코드 반영 담당 1명)

## Studio에서 한 번만 할 설정

- 게임 설정 → Places → 서버 크기(Server Size) **1**
- 게임 설정 → 기본 정보 → 기기: **컴퓨터만** 체크
- `StarterPlayer` → `EnableMouseLockOption` **끄기** (Shift가 달리기라서)
- 엠마: 3D 모델 대신 2D 이미지 사용. `assets/characters/emma_*.png` 4장을 업로드하고 `Config.lua`의 `Config.Sprites.Emma`에 ID 입력

## 맵 이름 규칙 (Workspace/GF)

코드는 아래 이름으로 맵을 찾습니다. **없으면 실행 중에만 노란 임시 블록**이 생기므로 맵이 덜 만들어져도 테스트할 수 있습니다.

| 폴더 | 내용 | 예시 |
|---|---|---|
| `GF/Points` | 상호작용·위치 파트 (이름 = ID) | `S01_Note`, `S02_Seat`, `S07_Shelf` |
| `GF/Zones` | 투명·비충돌 영역 파트. 속성 `Camera`가 있으면 고정 카메라 구역 | `Z_Dining`, `Z_Bedroom` |
| `GF/Cameras` | 카메라 위치 파트 (앞면이 보는 방향) | `Cam_S02`, `Cam_S07` |
| `GF/BoatPath` | 보트 경로 B1, B2, … (출발 강가 → 도서관) | `B1`~`B6` |
| `GF/MamaPath` | 마마 순찰 경로 M1, M2, … | `M1`~`M8` |
| `GF/HideSpots` | 숨을 수 있는 영역 (웅크리면 시야 차단) | 아무 이름 |
| `GF/NPC` | NPC 모델 | `Norman`, `Mama`, `Don` |

전체 ID 목록은 `docs/map-ids.md`에 정리합니다.

## 조작

WASD 이동 · Shift 달리기 · Ctrl(또는 C) 웅크리기 · E 상호작용 · N 노트 · Space/클릭 대사 넘기기

## 이미지 자동 업로드 (에셋 파이프라인)

1. PNG를 `assets/` 아래 폴더에 넣고 GitHub에 push (GitHub 웹의 Add file → Upload files 도 됨)
2. GitHub Actions(`Upload assets to Roblox`)가 새로 바뀐 이미지만 Roblox에 올리고
   `src/client/GFClient/AssetIds.lua`에 ID를 적어서 자동 커밋함 (1~2분)
3. VS Code에서 `git pull` → 코드에서 `Config.asset("폴더/파일이름")` 으로 사용
   예: `assets/characters/emma_front.png` → `Config.asset("characters/emma_front")`

처음 한 번 설정: 저장소 Settings → Secrets and variables → Actions
- Secrets: `ROBLOX_API_KEY` (Creator Dashboard → Open Cloud → API Keys, Assets API 읽기/쓰기)
- Variables: `ROBLOX_USER_ID` (업로드 계정 숫자 ID). 그룹 게임이면 `ROBLOX_GROUP_ID`
