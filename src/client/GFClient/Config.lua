-- Config : 모든 수치를 한곳에 모은 설정 표
-- 출처: GRACE FIELD 문서(DAY X) + Grace_Field_참고데테.xlsx
-- "임시" 표시가 붙은 값은 문서 06장 '추후 확정 사항'이라 아직 정해지지 않은 값이다.

local Config = {}

-- 테스트용: 시작할 장면 번호 (1 = S01부터, 10 = S10 야간 은신부터)
Config.DebugStartScene = 1
-- true면 장면 진행 없이 자유롭게 돌아다니며 배치 도구(F2)만 사용
Config.PlaceMode = false
-- 처음 시작할 때 타이틀 화면 보여 주기 (DebugStartScene = 1 일 때만)
Config.ShowTitle = true

-- 카메라 (2.5D 쿼터뷰)
Config.Camera = {
	-- 2.5D 쿼터뷰: 멀리서 좁은 화각으로 찍어서 원근 왜곡을 줄임 (거의 평행 투영처럼 보이게)
	Pitch = 28, -- 내려다보는 각도(도). 25~45. 작을수록 옆에서 본 느낌. 클수록 위에서 본 느낌
	Yaw = 45, -- 대각선 방향(도). 45 = 정석 쿼터뷰
	OutdoorYaw = 0, -- 실외에서 쓸 방향(도). 0/90/180/270 중 건물 정면이 보이는 값으로. nil이면 실외도 쿼터뷰
	YawTurnSpeed = 4, -- 실내↔실외 전환 회전 속도
	Distance = 70, -- 캐릭터와 카메라 거리. 마우스 휠로 MinDistance~MaxDistance 사이 조절
	MinDistance = 45,
	MaxDistance = 160,
	FOV = 18, -- 작을수록 평평한(아이소메트릭) 느낌
	LookHeight = 2, -- 캐릭터 발 위 이 높이를 화면 중앙으로
	Smooth = 8, -- 클수록 빠르게 따라감
	RoofCenterExtra = 4, -- 중심이 (RoofHeight + 이 값)보다 위면 숨김. 지붕 조각이 남으면 줄이기
	RoofHeight = 5, -- 캐릭터 발보다 이만큼(스터드) 위에서 시작하는 파트는 지붕·위층으로 보고 숨김
	RoofRadius = 120, -- 캐릭터 주변 이 거리 안의 지붕만 숨김
	WallFade = 1,
	-- 이름에 이 단어가 들어간 모델/파트는 실내에서 항상 숨김 (지붕 조각이 남을 때 추가)
	RoofNames = { "roof", "shingle", "ceiling", "attic", "지붕", "천장" },
	KeepWalls = {}, -- 단면 뷰에서도 안 숨길 벽 ("모델이름/파트이름")
	OutdoorCutaway = false, -- true면 실외에서도 머리 위 파트(지붕·위층)를 잘라냄 (예전 방식)
	IndoorWallRadius = 30, -- 실내일 때 캐릭터에서 카메라 쪽으로 이 거리 안의 벽은 숨김 -- 카메라와 캐릭터 사이 벽 투명도 (1 = 완전히 안 보임)
}

-- 2D 캐릭터 이미지 (Studio에 업로드 후 "rbxassetid://숫자"로 채우기)
-- 비어 있으면 기본 Roblox 캐릭터가 그대로 보인다.
-- 이미지 ID는 AssetIds.lua(자동 생성)에서 가져온다. assets/ 폴더 경로 = 이름
local okIds, AssetIds = pcall(require, script.Parent.AssetIds)
if not okIds then
	AssetIds = {}
end
local function asset(name, fallback)
	return AssetIds[name] or fallback or ""
end
Config.asset = asset

Config.Sprites = {
	Emma = {
		front = asset("characters/emma_front", "rbxassetid://133983771437513"),
		back = asset("characters/emma_back", "rbxassetid://74408271523639"),
		left = asset("characters/emma_left", "rbxassetid://127095208105920"),
		right = asset("characters/emma_right", "rbxassetid://110660914693362"),
	},
}
-- 걷기 프레임 시트 (한 장에 프레임 여러 개, 격자). 비어 있으면 위 정지 그림 + 흔들림 모션으로 대체
-- 파일: assets/characters/emma_walk_left.png, emma_walk_right.png (256px x 8프레임, 4열 2행)
Config.SpriteSheets = {
	Emma = {
		front = { image = asset("characters/emma_walk_front", ""), cols = 4, rows = 2, count = 8, cell = 256 },
		back = { image = asset("characters/emma_walk_back", ""), cols = 4, rows = 2, count = 8, cell = 256 },
		left = { image = asset("characters/emma_walk_left", "rbxassetid://95511486283814"), cols = 4, rows = 2, count = 8, cell = 256 },
		right = { image = asset("characters/emma_walk_right", "rbxassetid://129381917825406"), cols = 4, rows = 2, count = 8, cell = 256 },
	},
}
-- 웅크리기(숨기) 시트: 4행(앞·뒤·왼·오) x 4프레임, 첫 칸은 선 자세 (서 있을 때도 사용)
Config.SpriteHide = {
	image = asset("characters/emma_hide", ""),
	cell = 256,
	frames = 4,
	fps = 8,
	rows = { front = 0, back = 1, left = 2, right = 3 },
}
Config.SpriteFPS = { Walk = 10, Run = 15, Crouch = 7 }
Config.SpriteSize = Vector2.new(5, 5) -- studs (가로, 세로)
Config.SpriteTilt = 12 -- 캐릭터 판자를 카메라 반대쪽으로 기울이는 각도(도). 0 = 똑바로 섬, 클수록 위에서 본 느낌이 줄어듦
Config.SpriteBob = 0.35
-- 걷기 모션. 방향마다 그림을 여러 장 주면 { "rbxassetid://1", "rbxassetid://2" } 처럼 넣으면 번갈아 재생됨
Config.SpriteAnim = {
	Sway = 6, -- 걸을 때 좌우로 흔들리는 각도(도)
	Squash = 0.06, -- 발 디딜 때 눌리는 정도
	Breath = 0.02, -- 서 있을 때 숨쉬는 정도
	FramesPerStep = 1, -- 걸음 한 번에 넘길 프레임 수 (프레임 여러 장일 때만)
} -- 걸을 때 위아래로 튀는 높이
Config.SpriteOffsetY = -0.5 -- 발이 땅에 닿도록 위아래 위치 조정

-- NPC 2D 캐릭터 (모델 이름이 names 중 하나면 자동으로 그림으로 바뀜)
-- 시트: assets/characters/<key>_walk_<방향>.png (256px, 4열 2행 8프레임). ID 없으면 원래 모델 그대로
local function npcSheets(key)
	local t = {}
	for _, d in ipairs({ "front", "back", "left", "right" }) do
		t[d] = { image = asset("characters/" .. key .. "_walk_" .. d, ""), cols = 4, rows = 2, count = 8, cell = 256 }
	end
	return t
end
Config.RemoveOld3DCharacters = true -- 맵에 있던 3D 사람 모델을 게임 시작 때 지움 (false면 그대로)
-- 장면별 NPC 등장 (NpcSprites.lua). 없는 장면에서는 숨김.
-- "home" = F2로 찍은 자리, "free" = 미니게임이 움직임, 그 밖 = 그 Points 이름 자리
-- Points에 "Mama_S02" 처럼 <이름>_<장면> 마커를 찍으면 그 장면에선 거기 나옴 (표보다 우선)
Config.NpcStaging = {
	Mama = { S09 = "home", S10 = "free" }, -- S01은 목소리만 (사용자 요청: 시작할 때 안 보이게)
	Norman = { S02 = { at = "Norman_S02", facing = "back", sit = true }, S03 = { at = "Norman_S03", facing = "back", sit = true }, S04 = "free", S05 = { at = "S05_Norman", wander = 4, speed = 4 }, S06 = "S08_Norman", S08 = "S08_Norman", S09 = "home", S11 = "home" },
	-- 표 형태: at = 설 자리("home" 또는 Points 이름), wander = 그 주변 반경(스터드), speed = 걷는 속도
	Leo = { S02 = { at = "Leo_S02", facing = "back", sit = true }, S03 = { at = "Leo_S03", facing = "back", sit = true }, S04 = { at = "S04_Gather", wander = 24, speed = 12 }, S05 = { at = "home", wander = 18, speed = 5 } },
	Rea = { S02 = { at = "Rea_S02", facing = "back", sit = true }, S03 = { at = "Rea_S03", facing = "back", sit = true }, S04 = { at = "S04_Gather", wander = 24, speed = 13 }, S05 = { at = "home", wander = 18, speed = 5 } },
	Phil = { S04 = "free" }, -- 술래잡기 술래 (미니게임이 움직임)
}

-- 그림이 아직 없으면 다른 아이 그림으로 대신 (필 그림 받으면 자동으로 바뀜)
local function npcSheetsOr(key, fallback)
	if asset("characters/" .. key .. "_walk_front", "") == "" then
		return npcSheets(fallback)
	end
	return npcSheets(key)
end
Config.NpcSprites = {
	Mama = { names = { "Mama", "마마", "Isabella", "이자벨라" }, size = Vector2.new(6.5, 6.5), fps = 9, sheets = npcSheets("mama") },
	Leo = { names = { "Leo", "레오" }, size = Vector2.new(5, 5), fps = 10, sheets = npcSheets("leo") },
	Norman = { names = { "Norman", "노먼" }, size = Vector2.new(5, 5), fps = 10, sheets = npcSheets("norman") },
	Rea = { names = { "Rea", "Lea", "레아" }, size = Vector2.new(5, 5), fps = 10, sheets = npcSheets("rea") },
	Phil = { names = { "Phil", "필" }, size = Vector2.new(4.5, 4.5), fps = 11, sheets = npcSheetsOr("phil", "leo") },
}

-- 이동 (문서 S10-1, S10-2)
Config.Move = {
	Walk = 10, Run = 17, Crouch = 6, -- studs/s
	AgilityDiv = 250, -- 최종 속도 = 기본 × (1 + 민첩성/250)
	StaminaMax = 100,
	StaminaDrain = 20, -- 달리기 초당 감소
	RegenDelay = 0.8, -- 멈춘 뒤 회복 시작까지
	RegenTime = 4, -- 0 → 최대까지 걸리는 시간
	RunUnlock = 25, -- 소진 후 이 값 이상 회복되어야 다시 달리기
	-- 발소리 반경 (임시, studs). 최종 반경 = 기본 × (1 - 민첩성/250)
	Noise = { Run = 28, Walk = 10, Crouch = 3, Idle = 0 },
}

-- 수치 초기값 (참고데테 '게이지·반복' 시트)
Config.StatsInit = {
	intellect = 20, -- 지력 (공개)
	agility = 20, -- 민첩성 (공개)
	suspicion = 20, -- 마마 의심도 (공개)
	cooperation = 25, -- 협력 (비공개)
	compliance = 25, -- 규칙 순응 (비공개)
	truth = 10, -- 진실 추적 (비공개)
	sacrifice = 10, -- 희생 감수 (비공개)
}
Config.StatLabels = {
	intellect = "지력", agility = "민첩성", suspicion = "의심도",
	cooperation = "협력", compliance = "규칙 순응", truth = "진실 추적", sacrifice = "희생 감수",
}

-- 활동별 증감 (참고데테 '게이지·반복' 시트 값 그대로. 단위(pp) 확인 필요)
-- 민첩성 정수값(+3/+2/+1)은 GRACE FIELD 문서 S04 결과 판정 기준.
Config.Activity = {
	EXAM_HIGH = { intellect = 0.24, suspicion = -0.12, compliance = 0.12 }, -- 90점 이상
	EXAM_MID = { intellect = 0.12, compliance = 0.06 }, -- 70~89
	EXAM_LOW = { suspicion = 0.18 }, -- 70 미만
	TAG_REST = { suspicion = -0.06 }, -- 벤치 휴식
	TAG_SOLO_FINISH = { agility = 0 }, -- 2인 단독 완주: 변화 없음 (문서)
	TAG_TEAM_FINISH = { agility = 3, cooperation = 0.12 }, -- 팀 완주
	TAG_CAUGHT = { agility = 1, cooperation = 0.06 }, -- 잡힘
	NIGHT_SNEAK = { agility = 0.12, suspicion = -0.18 }, -- 야간 은신 성공
	LIBRARY = { truth = 0.26, intellect = 0.12 }, -- 도서관 기록 확인 (열 위치 확인 필요)
}
Config.ExamSetsIntellect = true -- true면 시험 점수가 지력이 된다 (기말 PPT: "지력 = 최근 시험 점수")

-- 시간대 (Lighting.ClockTime)
Config.Clock = { S01 = 7.5, S02 = 8, S03 = 9, S04 = 12, S05 = 14, S06 = 15, S08 = 17.5, S09 = 21, S10 = 23, S11 = 23.5 }

-- 화면 HUD (피그마 공통 HUD). HudScale = 피그마 1920x1080 크기 대비 배율
Config.UI = {
	HudScale = 1.5,
	KoreanTextBoost = 1.35, -- 한글 대체 글꼴이 작게 그려져서 대화창 글자 키움
	DDay = 12, -- 임시: 출하까지 남은 날
	Day = 3, -- 임시: Day 표시
	-- 임시: 장면별 장소 이름 (시간대 칩에 표시)
	PlaceByScene = {
		S01 = "공동침실", S02 = "식당", S03 = "교실", S04 = "숲", S05 = "작업실", S06 = "강가",
		S07 = "도서관", S08 = "하우스 정문", S09 = "공동침실", S10 = "복도", S11 = "공동침실",
	},
}

-- 시간대 분위기 (조명). 장면 → 프리셋
Config.AtmosphereByScene = { S01 = "Morning", S02 = "Morning", S03 = "Day", S04 = "Day", S05 = "Day", S06 = "Day", S07 = "Day", S08 = "Evening", S09 = "Night", S10 = "Night", S11 = "Night" }
Config.Atmosphere = {
	-- 낮은 따뜻한 햇살 톤 (사용자 요청). Contrast·ColorShift는 그림 같은 느낌용
	Morning = { Brightness = 1.5, Ambient = Color3.fromRGB(128, 120, 110), OutdoorAmbient = Color3.fromRGB(150, 140, 125), Tint = Color3.fromRGB(255, 248, 238), Saturation = 0, Exposure = -0.03, Contrast = 0.05, ColorShift = Color3.fromRGB(255, 236, 205) },
	Day = { Brightness = 1.7, Ambient = Color3.fromRGB(128, 120, 110), OutdoorAmbient = Color3.fromRGB(150, 140, 125), Tint = Color3.fromRGB(255, 249, 240), Saturation = 0.02, Exposure = -0.03, Contrast = 0.06, ColorShift = Color3.fromRGB(255, 240, 215) },
	Evening = { Brightness = 1.6, Ambient = Color3.fromRGB(130, 100, 90), OutdoorAmbient = Color3.fromRGB(150, 110, 90), Tint = Color3.fromRGB(255, 215, 180), Saturation = 0.1, Exposure = -0.02, Contrast = 0.08, ColorShift = Color3.fromRGB(255, 180, 130) },
	Night = { Brightness = 1.1, Ambient = Color3.fromRGB(105, 110, 140), OutdoorAmbient = Color3.fromRGB(110, 115, 150), Tint = Color3.fromRGB(205, 212, 255), Saturation = -0.15, Exposure = 0, Contrast = 0.03, ColorShift = Color3.fromRGB(130, 140, 180), IndoorExposure = -0.05, OutdoorExposure = 0.1 }, -- 밤: 어둡지만 방 안이 보이게
}
-- 시간 흐름: 장면 안에서도 게임 시계가 흐르고 조명이 시각에 맞춰 바뀜 (1초에 몇 분)
Config.TimeFlow = { MinutesPerSecond = 0.5, Off = false }
-- 공통 조명 느낌. IndoorExposure/IndoorBrightness = 실내(지붕 숨김)일 때 어둡게
Config.LightingLook = { ShadowSoftness = 0.4, EnvironmentSpecularScale = 0.35, EnvironmentDiffuseScale = 0.6, IndoorExposure = -0.45, IndoorBrightness = 0.7, MaxBloom = 0.15 }

-- 소리 (에셋 받으면 "rbxassetid://숫자" 채우기. 비어 있으면 무음)
Config.Sounds = {
	BgmVolume = 0.35,
	SfxVolume = 0.6,
	BGM = { Morning = "", Day = "", Library = "", Evening = "", Night = "", Tension = "" },
	SFX = { Click = "", Page = "", Alert = "", Danger = "", Caught = "", Success = "", Bell = "", Door = "" },
}

-- S02 아침 식사 (임시)
Config.Meal = {
	Duration = 10, -- 초
	Goal = 35, -- 엠마가 끝내기 위한 입력 수
	NpcPerSec = { { "노먼", 2.9 }, { "돈", 3.2 }, { "길다", 2.6 } }, -- NPC 초당 진행 (임시)
}

-- S03 정기 시험: 피그마 '그림 방정식 시험지'. 책·사과·클로버 값은 문제마다 무작위 (Minigames.makePuzzle)
Config.Exam = {
	Rounds = 5, -- 문제 수
	TimeLimit = 150, -- 전체 제한 시간(초)
}

-- S04 술래잡기 (문서 S04 + 임시값)
Config.Tag = {
	CountDown = 10,
	RoundTime = { [1] = 35, [2] = 50, [3] = 65 }, -- 선택지 1: 2인, 2: 3~4인, 3: 5~7인
	TaggerSpeed = 15, -- 임시
	CatchDistance = 4,
	Chaser = "Phil", -- 3인 이상일 때 술래 (2인은 노먼)
}

-- S05 재료
Config.Craft = { MilkNeeded = 30, BranchNeeded = 3 } -- 나뭇가지 수량 임시(문서: 추후 확정)

-- S06~S08 보트·도서관
Config.Boat = { Speed = 14 } -- 임시: 정해진 경로를 자동 이동 (조향은 추후)
Config.LibraryTimeLimit = 600 -- 10분 왕복 타이머
Config.LateSuspicion = 10 -- 지연 복귀 시 의심도 상승 (임시)

-- S07 책장 (문서 S07)
Config.Books = {
	{ "B301", "빨강" }, { "B302", "초록" }, { "B303", "파랑" }, { "B304", "노랑" },
	{ "B305", "파랑" }, { "B306", "노랑" }, { "B307", "초록" }, { "B308", "초록" },
	{ "B309", "노랑" }, { "B310", "빨강" }, { "B311", "파랑" }, { "B312", "초록" },
}
Config.BookAnswer = { B302 = true, B308 = true, B311 = true }
Config.BookColors = {
	["빨강"] = Color3.fromRGB(176, 58, 46), ["초록"] = Color3.fromRGB(46, 125, 50),
	["파랑"] = Color3.fromRGB(40, 80, 160), ["노랑"] = Color3.fromRGB(200, 160, 30),
}
Config.BookConditions = {
	"1. 각 선반에 한 권씩 암호가 숨겨져 있다.",
	"2. 세 책의 번호 끝자리의 합은 11이다.",
	"3. 가운데 선반의 책은 가장 위 선반의 책보다 번호가 6만큼 크다.",
	"4. 세 책 중 정확히 두 권의 표지 색상이 같다.",
	"5. 가장 아래 선반의 책은 홀수 번호이다.",
}

-- S07 모스부호 (원문 미확정 → 임시 단어. 기획 확정 후 교체)
Config.Morse = {
	{ answer = "CLIFF", note = "암호 단서 01 : 외벽 너머에는 절벽이 있다. (임시)" },
	{ answer = "TRACKER", note = "암호 단서 02 : 아이들 몸 어딘가에 위치를 알리는 장치가 있다. (임시)" },
	{ answer = "CAMERA", note = "암호 단서 03 : 장치를 멈추려면 카메라 부품이 필요하다. (임시)" },
}
Config.MorseRevealAfter = 3 -- 이 횟수만큼 틀리면 정답을 보여줌 (데모용 임시)

-- S10 야간 은신 (문서 S10-3~S10-5)
Config.Stealth = {
	MamaSpeed = 6, -- 임시
	ViewDistance = 36, -- 임시
	ViewAngle = 80, -- 시야각(전체, 도) 임시
	RiseSeen = 30, RiseSeenCrouch = 15, RiseNoise = 12,
	Fall = 15, FallHidden = 25,
	Sensitivity = { { 29, 1.0 }, { 59, 1.2 }, { 79, 1.5 }, { 100, 1.8 } }, -- 의심도 상한, 배율
	ReturnHold = 1.5, -- 가위 돌려놓기 시간 (임시)
	CaughtSuspicion = 10, -- 발각 시 의심도 상승 (임시)
}

return Config
