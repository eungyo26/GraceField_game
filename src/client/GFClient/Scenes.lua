-- Scenes : DAY X 하루 진행 (S01 ~ S11). 각 장면은 위에서 아래로 순서대로 실행된다.
-- 맵에 지점이 없으면 World가 임시 블록을 만들어 주므로 흐름 전체를 테스트할 수 있다.

local Lighting = game:GetService("Lighting")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)
local World = require(script.Parent.World)
local Movement = require(script.Parent.Movement)
local Cam = require(script.Parent.CameraController)
local I = require(script.Parent.Interaction)
local MG = require(script.Parent.Minigames)
local Stealth = require(script.Parent.Stealth)
local D = require(script.Parent.Dialogue)
local Atmos = require(script.Parent.Atmosphere)
local Sound = require(script.Parent.Sound)

local Scenes = {}

---------------------------------------------------------------- 공용 도우미
local function talk(lines)
	Movement.lock()
	UI.play(lines)
	Movement.unlock()
end

local function goal(text)
	UI.setQuestTitle("[목표] " .. text)
end

local function clock(scene)
	UI.hud.setScene(scene)
	Atmos.set(scene, 2)
	Sound.bgm((Config.AtmosphereByScene or {})[scene])
end

local function openNoteAndWait()
	Movement.lock()
	if not UI.isNoteOpen() then
		UI.toggleNote()
	end
	while UI.isNoteOpen() do
		task.wait(0.1)
	end
	Movement.unlock()
end

-- 10분 왕복 타이머 (S06 출발 ~ S08 노먼에게 복귀)
local timer = { running = false, start = 0, elapsed = 0 }
local function startTimer()
	timer.running = true
	timer.start = os.clock()
	local warned, over = false, false
	task.spawn(function()
		while timer.running do
			local left = Config.LibraryTimeLimit - (os.clock() - timer.start)
			UI.setTimer(left, "복귀까지 ")
			if left <= 60 and not warned then
				warned = true
				UI.toast("엠마(속마음) '이런, 벌써 시간이 이렇게 됐어?'", 3)
			end
			if left <= 0 and not over then
				over = true
				UI.toast("엠마(속마음) '너무 오래 걸렸어…….'", 3)
			end
			task.wait(0.2)
		end
		UI.setTimer(nil)
	end)
end
local function stopTimer()
	timer.running = false
	timer.elapsed = os.clock() - timer.start
	return timer.elapsed
end

---------------------------------------------------------------- S01
local function S01()
	clock("S01")
	UI.setQuest("[목표] 노트 확인하기", {
		{ id = "milk", text = "우유팩 30개 채우기" },
		{ id = "exam", text = "정기 시험 보기" },
		{ id = "train", text = "체력 단련하기" },
		{ id = "branch", text = "나뭇가지 모으기 (0/3)" },
		{ id = "boat", text = "노먼과 보트 만들기" },
		{ id = "library", text = "도서관 B300번대 조사하기" },
		{ id = "scissors", text = "밤에 가위 돌려놓기" },
	})
	talk(D.S01_Wake)

	-- 노트를 보기 전에는 공동침실 문이 막힌다
	local door = World.find("Points", "S01_Door")
	local noteRead = false
	local reminding = false
	if door then
		door.CanCollide = true
		door.Touched:Connect(function(hit)
			if noteRead or reminding then
				return
			end
			if hit:IsDescendantOf(game.Players.LocalPlayer.Character) then
				reminding = true
				talk(D.S01_Reminder)
				reminding = false
			end
		end)
	end

	I.waitFor("S01_Note", "노트 보기", { objectText = "엠마의 노트" })
	State.addNote("DAYX1", "EMMA'S NOTE — DAY X-1", D.NOTE_DAYX1)
	openNoteAndWait()
	noteRead = true
	State.setFlag("S01_NOTE_READ")
	if door then
		door.CanCollide = false
	end
	talk(D.S01_AfterNote)
	goal("식당으로 이동하기")
	World.waitZone("Z_Dining")
end

---------------------------------------------------------------- S02
local function S02()
	clock("S02")
	goal("자리에 앉기")
	I.waitFor("S02_Seat", "앉기")
	Movement.lock()
	Cam.front("Cam_S02")
	UI.play(D.S02_Start)
	local win = MG.meal()
	if win then
		State.addItem("milk", 2)
		State.addItem("straw", 2)
		UI.play(D.S02_Win)
	else
		State.addItem("milk", 1)
		State.addItem("straw", 1)
		UI.play(D.S02_Lose)
	end
	State.setResult("meal", win)
	if State.item("milk") >= 30 then
		UI.check("milk", true)
	end
	Cam.clear()
	UI.play(D.S02_End)
	Movement.unlock()
	goal("시험실로 이동하기")
	World.waitZone("Z_ExamRoom")
end

---------------------------------------------------------------- S03
local function S03()
	clock("S03")
	goal("자리에 앉아 시험 보기")
	I.waitFor("S03_Seat", "앉기")
	Movement.lock()
	Cam.front("Cam_S03")
	local score = MG.exam()
	State.setResult("exam", score)
	if Config.ExamSetsIntellect then
		State.setStat("intellect", score)
	end
	if score >= 90 then
		State.activity("S03_EXAM", "EXAM_HIGH")
		UI.play(D.S03_High)
	elseif score >= 70 then
		State.activity("S03_EXAM", "EXAM_MID")
		UI.play(D.S03_Mid)
	else
		State.activity("S03_EXAM", "EXAM_LOW")
		UI.play(D.S03_Low)
	end
	UI.toast(("시험 점수 %d점"):format(score), 3)
	UI.check("exam", true)
	Cam.clear()
	Movement.unlock()
	talk(D.S03_End)
	goal("정원으로 이동하기")
	World.waitZone("Z_Garden")
end

---------------------------------------------------------------- S04
local function S04()
	clock("S04")
	talk(D.S04_Start)
	Movement.lock()
	local choice = UI.choose(D.S04_Options, "노먼", "어떻게 할래?")
	UI.play(D.S04_Choice[choice])
	Movement.unlock()

	if choice == 4 then
		State.setResult("tag", "미참여")
	else
		goal("술래를 피해 도망치기 (Shift 달리기, Ctrl 웅크리기)")
		local result = MG.tag(choice, World.point("S04_Gather"))
		if result == "rest" then
			State.activity("S04_TAG", "TAG_REST")
			State.setResult("tag", "휴식")
		elseif result == "caught" then
			State.activity("S04_TAG", "TAG_CAUGHT")
			State.setResult("tag", "잡힘")
		else
			State.activity("S04_TAG", choice == 1 and "TAG_SOLO_FINISH" or "TAG_TEAM_FINISH")
			State.setResult("tag", "완주")
		end
		UI.check("train", true)
		talk(D.S04_End)
	end
end

---------------------------------------------------------------- S05
local function S05()
	clock("S05")
	goal("보트 재료 모으기")
	local need = Config.Craft.BranchNeeded
	local pending = {}
	for i = 1, need do
		pending["S05_Branch" .. i] = "줍기"
	end
	if State.item("milk") < Config.Craft.MilkNeeded then
		pending["S05_Milk"] = "우유팩 챙기기"
	end
	pending["S05_Scissors"] = "가위 챙기기"

	local firstBranch = true
	while next(pending) do
		local list = {}
		for id, text in pairs(pending) do
			table.insert(list, { id, text })
		end
		local id = I.waitAny(list)
		pending[id] = nil
		if id:find("Branch") then
			State.addItem("branch", 1)
			UI.hud.toast("item", "나뭇가지 +1", 2.5)
			if firstBranch then
				firstBranch = false
				talk(D.S05_Branch)
			end
			UI.setObjectiveText("branch", ("나뭇가지 모으기 (%d/%d)"):format(State.item("branch"), need))
			if State.item("branch") >= need then
				UI.check("branch", true)
			end
		elseif id == "S05_Milk" then
			State.addItem("milk", Config.Craft.MilkNeeded - State.item("milk"))
			State.items.straw = State.item("milk")
			UI.check("milk", true)
			UI.hud.toast("item", "우유팩 · 빨대 세트 30/30", 2.5)
		elseif id == "S05_Scissors" then
			State.addItem("scissors", 1)
			UI.hud.toast("item", "가위 +1", 2.5)
			UI.toast("빌려 온 가위를 챙겼다.", 2)
		end
	end

	goal("노먼에게 돌아가기")
	I.waitFor("S05_Norman", "말 걸기", { objectText = "노먼" })
	talk(D.S05_Norman)

	goal("작업대에서 보트 만들기")
	I.waitFor("S05_Workbench", "만들기")
	Movement.lock()
	Cam.front("Cam_S05")
	while not MG.craft() do
		task.wait(0.2)
	end
	Cam.clear()
	UI.play(D.S05_Crafted)
	Movement.unlock()
	State.setResult("boat", true)
	UI.check("boat", true)
	goal("노먼과 함께 강가로 이동하기")
	World.waitZone("Z_Riverbank")
end

---------------------------------------------------------------- S06
local function S06()
	clock("S06")
	talk(D.S06)
	goal("보트를 타고 강 건너기")
	I.waitFor("S06_Boat", "타기", { objectText = "우유팩 보트" })
	startTimer()
	Movement.lock()
	MG.boatRide(false, "S06_Landing")
	Movement.unlock()
	goal("10분 이내에 도서관을 조사하고 노먼에게 돌아오기")
	World.waitZone("Z_Library")
end

---------------------------------------------------------------- S07
local cluePrompts = {}
local function S07()
	Sound.bgm("Library")
	talk(D.S07_Enter)

	-- 단서 조사 (선택, 순서 자유)
	for id, clue in pairs(D.S07_Clues) do
		local part = World.find("Points", id)
		if part then
			local p = I.prompt(part, "조사하기")
			p.Triggered:Connect(function()
				State.addNote(id, clue[1], clue[2])
				UI.toast("엠마의 노트에 기록되었다. (N)", 2)
				p:Destroy()
			end)
			table.insert(cluePrompts, p)
		end
	end

	goal("B300번대 서가 찾기")
	if World.find("Zones", "Z_B300") then
		World.waitZone("Z_B300")
	end
	talk(D.S07_B300)

	goal("B300번대 책장 조사하기")
	I.waitFor("S07_Shelf", "책장 조사")
	Movement.lock()
	Cam.front("Cam_S07")
	MG.books()
	UI.play(D.S07_Found)
	for i = 1, #Config.Morse do
		MG.morse(i)
	end
	State.activity("S07_LIBRARY", "LIBRARY")
	State.setResult("morse", #Config.Morse)
	Cam.clear()
	UI.play(D.S07_Done)
	Movement.unlock()
	UI.check("library", true)
end

---------------------------------------------------------------- S08
local function S08()
	goal("강을 건너 노먼에게 돌아가기")
	I.waitFor("S08_Boat", "타기", { objectText = "우유팩 보트" })
	Movement.lock()
	MG.boatRide(true, "S08_Landing")
	Movement.unlock()
	clock("S08")
	I.waitFor("S08_Norman", "돌아왔다", { objectText = "노먼" })
	local elapsed = stopTimer()
	local late = elapsed > Config.LibraryTimeLimit
	State.setFlag("LATE", late)
	State.setResult("returnTime", late and "지연" or "정시")
	if late then
		talk(D.S08_Late)
		State.applyOnce("S08_LATE", { suspicion = Config.LateSuspicion })
	else
		talk(D.S08_OnTime)
	end
	for _, p in ipairs(cluePrompts) do
		if p.Parent then
			p:Destroy()
		end
	end
	UI.fade(true, 1, "저녁 식사를 마쳤다")
	Lighting.ClockTime = 19
	UI.fade(false, 1)
	goal("공동침실로 이동하기")
	World.waitZone("Z_Bedroom")
end

---------------------------------------------------------------- S09
local function S09()
	clock("S09")
	Movement.lock()
	UI.play(D.S09_Start)
	UI.play(State.flag("LATE") and D.S09_Late or D.S09_OnTime)
	UI.fade(true, 1.2)
	clock("S10")
	UI.fade(false, 1.2)
	UI.play(D.S09_LightsOut)
	Movement.unlock()
	goal("마마에게 들키지 않고 가위를 원래 위치에 돌려놓기")
end

---------------------------------------------------------------- S10
local function S10()
	Sound.bgm("Tension")
	talk(D.S10_Start)
	local startPos = World.root() and World.root().CFrame
	local res
	while true do
		res = Stealth.run()
		if not res.caught then
			break
		end
		-- 발각: 다시 시도하거나 그대로 진행 (문서: 게임오버 후 S10 처음부터)
		Sound.play("Caught")
		UI.fade(true, 0.8, "마마에게 들켰다…")
		local pick = UI.choose({ "다시 시도 (밤 처음부터)", "그대로 진행" }, nil, "어떻게 할까?")
		if pick == 2 then
			UI.fade(false, 0.5)
			break
		end
		if not res.returned then
			-- 가위를 못 돌려놨으면 그대로 다시
		else
			State.addItem("scissors", 1) -- 반납 전 상태로 되돌림
			UI.check("scissors", false)
		end
		local r = World.root()
		if r and startPos then
			r.CFrame = startPos
		end
		UI.fade(false, 0.8)
	end
	State.setResult("scissorsReturned", res.returned)
	State.setResult("caught", res.caught)
	if res.caught then
		talk(D.S10_Caught)
		State.applyOnce("S10_CAUGHT", { suspicion = Config.Stealth.CaughtSuspicion })
		UI.fade(true, 1)
		World.teleport(World.point("S11_Bed"))
		UI.fade(false, 1)
	elseif res.returned then
		State.activity("S10_NIGHT", "NIGHT_SNEAK")
	end
end

---------------------------------------------------------------- S11
local function resultNote()
	local r = State.results
	local lines = {
		("· 우유팩·빨대: %s"):format(r.meal and "아침 식사에서 2세트 획득" or "아침 1세트 + 오후 보충"),
		("· 정기 시험: %s점"):format(tostring(r.exam or "-")),
		("· 술래잡기: %s"):format(r.tag or "-"),
		("· 나뭇가지: %d개 수집"):format(Config.Craft.BranchNeeded),
		("· 보트 제작: %s"):format(r.boat and "완료" or "미완료"),
		("· 도서관 조사: 암호 %d개 획득, 복귀 %s"):format(r.morse or 0, r.returnTime or "-"),
		("· 가위 반납: %s"):format(r.scissorsReturned and "완료" or "실패"),
		("· 마마에게 발각: %s"):format(r.caught and "발각됨" or "들키지 않음"),
	}
	local text = table.concat(lines, "\n")
	if r.scissorsReturned and not r.caught and r.returnTime == "정시" then
		text ..= "\n\n" .. D.S11_AllDone
	end
	return text
end

local function S11()
	talk(D.S11_Start)
	local r = State.results
	if r.scissorsReturned and not r.caught then
		talk(D.S11_Success)
	elseif r.scissorsReturned then
		talk(D.S11_ReturnedCaught)
	else
		talk(D.S11_Failed)
	end
	goal("노트 확인하기")
	I.waitFor("S01_Note", "노트 보기", { objectText = "엠마의 노트" })
	State.addNote("DAYX", "EMMA'S NOTE — DAY X · 오늘의 기록", resultNote())
	openNoteAndWait()
	goal("잠들기")
	I.waitFor("S11_Bed", "잠들기")
	Movement.lock()
	UI.setQuestTitle("")
	UI.fade(true, 3, "GRACE FIELD\n준비의 하루\nDAY X — END")
end

---------------------------------------------------------------- 전체 실행
Scenes.order = { S01, S02, S03, S04, S05, S06, S07, S08, S09, S10, S11 }
Scenes.names = { "S01", "S02", "S03", "S04", "S05", "S06", "S07", "S08", "S09", "S10", "S11" }

-- startAt: 테스트용 시작 장면 번호 (1~11). Config.DebugStartScene 로 지정
local function titleScreen()
	Movement.lock()
	local gui = Instance.new("ScreenGui")
	gui.Name = "GF_Title"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.Parent = game.Players.LocalPlayer:WaitForChild("PlayerGui")
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 16, 14)
	bg.Parent = gui
	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.38)
	title.Size = UDim2.fromOffset(800, 120)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Merriweather
	title.Text = "GRACE FIELD"
	title.TextSize = 84
	title.TextColor3 = Color3.fromRGB(240, 220, 170)
	title.Parent = bg
	local sub = title:Clone()
	sub.Position = UDim2.fromScale(0.5, 0.5)
	sub.Size = UDim2.fromOffset(800, 40)
	sub.Font = Enum.Font.Gotham
	sub.Text = "준비의 하루 — DAY X"
	sub.TextSize = 26
	sub.TextColor3 = Color3.fromRGB(200, 190, 170)
	sub.Parent = bg
	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = UDim2.fromScale(0.5, 0.68)
	btn.Size = UDim2.fromOffset(260, 60)
	btn.BackgroundColor3 = Color3.fromRGB(200, 150, 70)
	btn.Font = Enum.Font.GothamBold
	btn.Text = "시작하기"
	btn.TextSize = 24
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Parent = bg
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
	local hint = sub:Clone()
	hint.Position = UDim2.fromScale(0.5, 0.9)
	hint.Text = "이동 WASD · 달리기 Shift · 웅크리기 C · 상호작용 E · 노트 N"
	hint.TextSize = 18
	hint.TextColor3 = Color3.fromRGB(150, 140, 125)
	hint.Parent = bg
	local go = Instance.new("BindableEvent")
	btn.MouseButton1Click:Connect(function()
		go:Fire()
	end)
	local conn = game:GetService("UserInputService").InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space then
			go:Fire()
		end
	end)
	go.Event:Wait()
	conn:Disconnect()
	Sound.play("Click")
	local TweenService = game:GetService("TweenService")
	for _, d in ipairs(bg:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			TweenService:Create(d, TweenInfo.new(0.8), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		end
	end
	TweenService:Create(bg, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	task.wait(1.2)
	gui:Destroy()
	Movement.unlock()
end

function Scenes.run(startAt)
	startAt = startAt or 1
	if startAt == 1 and Config.ShowTitle then
		titleScreen()
	end
	if startAt > 1 then
		-- 앞 장면을 건너뛸 때 필요한 기본 상태
		State.addNote("DAYX1", "EMMA'S NOTE — DAY X-1", D.NOTE_DAYX1)
		if startAt > 5 then
			State.items.boat = 1
			State.items.scissors = 1
		end
		UI.setQuest("[목표] 테스트 시작 — " .. Scenes.names[startAt], {
			{ id = "milk", text = "우유팩 30개 채우기" }, { id = "exam", text = "정기 시험 보기" },
			{ id = "train", text = "체력 단련하기" }, { id = "branch", text = "나뭇가지 모으기 (0/3)" },
			{ id = "boat", text = "노먼과 보트 만들기" }, { id = "library", text = "도서관 B300번대 조사하기" },
			{ id = "scissors", text = "밤에 가위 돌려놓기" },
		})
		if startAt >= 7 and startAt <= 8 then
			startTimer()
		end
	end
	for i = startAt, #Scenes.order do
		print("[GF] 장면 시작:", Scenes.names[i])
		Scenes.order[i]()
	end
	print("[GF] DAY X 종료")
end

return Scenes
