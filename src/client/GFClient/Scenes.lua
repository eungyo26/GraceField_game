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
local SceneUI = require(script.Parent.SceneUI)
local TripTimer = require(script.Parent.TripTimer)
require(script.Parent.Pause) -- Esc 일시정지 메뉴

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
	State.scene = scene
	UI.hud.setScene(scene)
	Atmos.set(scene, 2)
	Sound.bgm((Config.AtmosphereByScene or {})[scene])
end


-- 피그마 S06 '목적지 방향' 표시: 목적지 위에 항상 보이는 크림색 칩 (예: "도서관 방향")
local function destMarker(target, label)
	if not target then
		return function() end
	end
	local part = target:IsA("BasePart") and target or target:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return function() end
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "GF_DestMarker"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(150, 46)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	bb.Adornee = part
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex("FBF6EA")
	f.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromHex("E8913F")
	st.Thickness = 2
	st.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "▼ " .. label
	t.TextSize = 20
	t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.fromHex("2E241C")
	t.Parent = f
	bb.Parent = game.Players.LocalPlayer:WaitForChild("PlayerGui")
	return function()
		bb:Destroy()
	end
end

-- 10분 왕복 타이머 (S06 출발 ~ S08 노먼에게 복귀) → 피그마 상단 타이머 HUD (TripTimer.lua)
local timerWatch = 0
local function startTimer(offset)
	TripTimer.start(offset)
	timerWatch += 1
	local my = timerWatch
	task.spawn(function()
		local warned, over = false, false
		while my == timerWatch and TripTimer.state.running do
			local left = Config.LibraryTimeLimit - TripTimer.elapsed()
			if left <= 60 and not warned then
				warned = true
				UI.hud.toast("denied", "엠마(속마음) '이런, 벌써 시간이 이렇게 됐어?'", 3)
			end
			if left <= 0 and not over then
				over = true
				UI.hud.toast("denied", "엠마(속마음) '너무 오래 걸렸어…….'", 3)
			end
			task.wait(0.5)
		end
	end)
end
local function stopTimer()
	timerWatch += 1
	return TripTimer.stop()
end

-- 마마를 지점들 따라 걸어가게 함 (PivotTo, 높이는 지금 높이 유지)
local function walkMama(points, speed)
	local mama = World.npc("Mama", "마마")
	if not mama then
		return
	end
	local RunService = game:GetService("RunService")
	for _, goalPos in ipairs(points) do
		while true do
			local cur = mama:GetPivot().Position
			local g = Vector3.new(goalPos.X, cur.Y, goalPos.Z)
			local diff = g - cur
			if diff.Magnitude < 0.4 then
				break
			end
			local dt = RunService.Heartbeat:Wait()
			local step = diff.Unit * math.min(diff.Magnitude, (speed or 9) * dt)
			mama:PivotTo(CFrame.lookAt(cur + step, cur + step + diff.Unit))
		end
	end
end
local function mamaPathPoint(name)
	local p = World.find("MamaPath", name)
	return p and World.position(p)
end

---------------------------------------------------------------- S01
local function S01()
	clock("S01")
	-- 아침: 공동침실 엠마 침대 옆에서 시작 (S01_Start → S01_Note → 침대 순)
	-- (스트리밍 때문에 시작 직후엔 지점이 아직 안 들어왔을 수 있어서 잠깐 기다린다)
	local start = World.waitFind("Points", "S01_Start", 8) or World.find("Points", "S01_Note") or World.find("Points", "S11_Bed")
	if start then
		World.teleport(start)
	end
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
	Movement.lock()
	SceneUI.morningNote() -- 피그마 S01-01 아침 노트
	Movement.unlock()
	noteRead = true
	State.setFlag("S01_NOTE_READ")
	-- 침실 문짝(맵 파트, 속성 GF_DoorPassable)을 열린 것처럼 숨기고 지나갈 수 있게
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("GF_DoorPassable") then
			d.CanCollide = false
			d.Transparency = 1
		end
	end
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
	local before = State.item("milk")
	local win = MG.meal()
	local sets = win and 2 or 1
	State.addItem("milk", sets)
	State.addItem("straw", sets)
	SceneUI.mealResult(win, before, State.item("milk"))
	UI.play(win and D.S02_Win or D.S02_Lose)
	State.setResult("meal", win)
	if State.item("milk") >= 30 then
		UI.check("milk", true)
	end
	require(script.Parent.NpcSprites).dismiss({ "Norman", "Leo", "Rea" }) -- 식사 끝나면 아이들 퇴장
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
	-- 자리 가까이 가면 바로 시작 (E로 앉아도 됨)
	do
		local seat = World.point("S03_Seat")
		local p = I.prompt(seat, "앉기")
		local pressed = false
		p.Triggered:Connect(function()
			pressed = true
		end)
		while not pressed do
			local r = World.root()
			if r and (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(seat.Position.X, 0, seat.Position.Z)).Magnitude < (Config.SeatAutoRadius or 3.5) then
				break
			end
			task.wait(0.1)
		end
		p:Destroy()
	end
	Movement.lock()
	Cam.front("Cam_S03")
	local intBefore = State.stats.intellect
	local score, detail = MG.exam()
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
	SceneUI.examResult({
		score = score, correct = detail.correct, total = detail.total, unanswered = detail.unanswered,
		submitted = detail.submitted, intBefore = intBefore, intAfter = State.stats.intellect,
	})
	UI.check("exam", true)
	require(script.Parent.NpcSprites).dismiss({ "Leo", "Rea" }) -- 시험 끝나면 아이들 퇴장
	-- 노먼은 정원 집결 지점에 먼저 가 있음 (멀리서도 보이게, 갑자기 생기지 않게)
	do
		local g = World.find("Points", "S04_Gather")
		if g then
			require(script.Parent.NpcSprites).bringTo("Norman", g.Position - Vector3.new(0, g.Size.Y / 2, 0), "front")
		else
			require(script.Parent.NpcSprites).dismiss({ "Norman" })
		end
	end
	Cam.clear()
	Movement.unlock()
	talk(D.S03_End)
	goal("정원으로 이동하기")
	World.waitZone("Z_Garden")
end

---------------------------------------------------------------- S04
local function S04()
	clock("S04")
	-- 대화 전에 노먼을 엠마 옆(화면 오른쪽)에 앞모습으로 세움
	do
		local r = World.root()
		if r then
			local right = workspace.CurrentCamera.CFrame.RightVector
			right = Vector3.new(right.X, 0, right.Z)
			right = right.Magnitude > 0.1 and right.Unit or Vector3.new(1, 0, 0)
			local hum = r.Parent:FindFirstChildOfClass("Humanoid")
			local footY = r.Position.Y - r.Size.Y / 2 - (hum and hum.HipHeight or 2)
			local p = r.Position + right * (Config.NormanS04Gap or 5)
			-- 이미 가까이 와 있으면(집결 지점에서 기다리던 노먼) 그대로 둠
			local npcF = World.folder("NPC")
			local nm = npcF and npcF:FindFirstChild("Norman")
			local near = nm and (nm:GetPivot().Position - r.Position).Magnitude < (Config.NormanS04Near or 18)
			if not near then
				require(script.Parent.NpcSprites).bringTo("Norman", Vector3.new(p.X, footY, p.Z), "front")
			end
		end
	end
	talk(D.S04_Start)
	Movement.lock()
	local choice = SceneUI.tagChoice() -- 피그마 S04-01 참여 선택 (1~4)
	if choice == 2 or choice == 3 then
		-- 아이들을 부르면 쌍둥이(레오·레아)가 실제로 엠마 주변으로 뛰어옴
		local r = World.root()
		if r then
			local hum = r.Parent:FindFirstChildOfClass("Humanoid")
			local footY = r.Position.Y - r.Size.Y / 2 - (hum and hum.HipHeight or 2)
			require(script.Parent.NpcSprites).gather({ "Leo", "Rea" }, Vector3.new(r.Position.X, footY, r.Position.Z), 6)
		end
	end
	UI.play(D.S04_Choice[choice])
	Movement.unlock()

	if choice == 4 then
		State.setResult("tag", "미참여")
	else
		goal("술래를 피해 도망치기 (Shift 달리기, Ctrl 웅크리기)")
		State.setResult("tagChoice", choice)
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
		Movement.lock()
		SceneUI.tagResult(choice, result)
		Movement.unlock()
		talk(D.S04_End)
	end
end

---------------------------------------------------------------- S05
-- 모델·파트를 이 화면에서만 보이게/안 보이게
local function setVisible(inst, on)
	for _, d in ipairs({ inst, unpack(inst:GetDescendants()) }) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = on and 0 or 1
		end
	end
end
-- 맵의 나뭇가지 모델(GF_Placed/BranchVisuals)은 S05 전까지 숨김
task.spawn(function()
	for i = 1, 6 do
		local m = World.waitFind("BranchVisuals", "S05_Branch" .. i, i == 1 and 20 or 1)
		if m and State.scene ~= "S05" then
			setVisible(m, false)
		end
	end
end)

-- 목표 지점을 눈에 보이는 상자로 표시. 반환값을 부르면 다시 숨김
local function markSpot(name, color)
	local p = World.find("Points", name)
	if not p then
		return function() end
	end
	p.Transparency = Config.BranchBoxTransparency or 0.2
	p.Color = color or Color3.fromRGB(150, 105, 60)
	p.Material = Enum.Material.Neon
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(255, 220, 140)
	hl.Parent = p
	return function()
		p.Transparency = 1
		hl:Destroy()
	end
end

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
	local unmark = {}
	-- 가위 모델이 맵에 있으면 네모 상자 대신 모델 자체를 은은하게 빛나게
	local scissorsModel = World.find("ItemVisuals", "S05_Scissors")
	if scissorsModel then
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 0.6
		hl.FillColor = Color3.fromRGB(255, 220, 140)
		hl.OutlineColor = Color3.fromRGB(255, 220, 140)
		hl.Parent = scissorsModel
		unmark.S05_Scissors = function()
			hl:Destroy()
		end
	else
		unmark.S05_Scissors = markSpot("S05_Scissors", Color3.fromRGB(120, 170, 220))
	end
	if pending.S05_Milk then
		unmark.S05_Milk = markSpot("S05_Milk", Color3.fromRGB(235, 235, 225))
	end

	-- 나뭇가지 자리를 눈에 보이는 상자로 표시 (주우면 사라짐)
	local branchBoxes = {}
	local propSet = {}
	for i = 1, need do
		local p = World.find("Points", "S05_Branch" .. i)
		-- 맵에 나뭇가지 모델(Points/S05_Branch숫자_Prop)이 있으면 그 모델을 빛나게 표시
		local prop = World.find("BranchVisuals", "S05_Branch" .. i) or World.find("Points", "S05_Branch" .. i .. "_Prop")
		if p and prop then
			setVisible(prop, true)
			propSet[prop] = true
			local hl = Instance.new("Highlight")
			hl.FillTransparency = 0.6
			hl.FillColor = Color3.fromRGB(255, 220, 140)
			hl.OutlineColor = Color3.fromRGB(255, 220, 140)
			hl.Parent = prop
			branchBoxes[p.Name] = prop
		elseif p then
			p.Transparency = Config.BranchBoxTransparency or 0.2
			p.Color = Color3.fromRGB(150, 105, 60)
			p.Material = Enum.Material.Neon
			local hl = Instance.new("Highlight")
			hl.FillTransparency = 1
			hl.OutlineColor = Color3.fromRGB(255, 220, 140)
			hl.Parent = p
			branchBoxes[p.Name] = p
		end
	end
	local firstBranch = true
	local collect = SceneUI.collectHud() -- 피그마 S05 수집 진행 HUD
	collect.show()
	while next(pending) do
		local list = {}
		for id, text in pairs(pending) do
			table.insert(list, { id, text })
		end
		local id = I.waitAny(list)
		pending[id] = nil
		if unmark[id] then
			unmark[id]()
		end
		if id:find("Branch") then
			local box = branchBoxes[id]
			if box and propSet[box] then
				local hl = box:FindFirstChildOfClass("Highlight")
				if hl then
					hl:Destroy()
				end
				setVisible(box, false)
			elseif box then
				box.Transparency = 1
				local hl = box:FindFirstChildOfClass("Highlight")
				if hl then
					hl:Destroy()
				end
			end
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
			local sv = World.find("ItemVisuals", "S05_Scissors")
			if sv then
				setVisible(sv, false) -- 맵에 놓인 가위 모델도 사라짐
			end
			State.addItem("scissors", 1)
			UI.hud.toast("item", "가위 +1", 2.5)
			UI.toast("빌려 온 가위를 챙겼다.", 2)
		end
		collect.update()
	end
	collect.hide()

	goal("노먼에게 돌아가기")
	I.waitFor("S05_Norman", "말 걸기", { objectText = "노먼" })
	talk(D.S05_Norman)

	require(script.Parent.NpcSprites).follow("Norman", true) -- 노먼이 같이 작업대로 감
	goal("작업대에서 보트 만들기")
	local unmarkBench = markSpot("S05_Workbench", Color3.fromRGB(230, 180, 80))
	I.waitFor("S05_Workbench", "만들기")
	unmarkBench()
	Movement.lock()
	Cam.front("Cam_S05")
	while not MG.craft() do
		-- 닫기(Esc): 재료는 그대로, 작업대에서 다시 열기
		Cam.clear()
		Movement.unlock()
		I.waitFor("S05_Workbench", "만들기")
		Movement.lock()
		Cam.front("Cam_S05")
	end
	require(script.Parent.NpcSprites).follow("Norman", false)
	SceneUI.boatDone() -- 피그마 S05-02 완성 카드
	MG.showBoat(false) -- 강가에 우유팩 보트가 보이게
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
	goal("강가에 있는 보트 타고 강 건너기")
	MG.showBoat(false)
	I.waitFor("S06_Boat", "타기", { objectText = "우유팩 보트" })
	startTimer()
	Movement.lock()
	MG.boatRide(false, "S06_Landing")
	Movement.unlock()
	goal("10분 이내에 도서관을 조사하고 노먼에게 돌아오기")
	local clearMark = destMarker(World.zone("Z_Library"), "도서관 방향")
	World.waitZone("Z_Library")
	clearMark()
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
	MG.showBoat(true)
	I.waitFor("S08_Boat", "타기", { objectText = "우유팩 보트" })
	Movement.lock()
	MG.boatRide(true, "S08_Landing")
	Movement.unlock()
	clock("S08")
	local clearMark = destMarker(World.point("S08_Norman"), "노먼 방향")
	I.waitFor("S08_Norman", "돌아왔다", { objectText = "노먼" })
	clearMark()
	local elapsed = stopTimer()
	local late = elapsed > Config.LibraryTimeLimit
	State.setFlag("LATE", late)
	State.setResult("returnTime", late and "지연" or "정시")
	Movement.lock()
	SceneUI.judge(late, elapsed) -- 피그마 S08-01/02 복귀 판정
	Movement.unlock()
	TripTimer.hide()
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
	-- 마마는 복도에서 대기 (엠마가 침대에 들어가면 들어옴)
	local mama = World.npc("Mama", "마마")
	local hall = mamaPathPoint("M3")
	if mama and hall then
		mama:PivotTo(CFrame.new(Vector3.new(hall.X, mama:GetPivot().Position.Y, hall.Z)))
	end
	goal("공동침실로 이동하기")
	World.waitZone("Z_Bedroom")
	goal("침대에 눕기")
	local clearMark = destMarker(World.point("S11_Bed"), "침대")
	I.waitFor("S11_Bed", "눕기")
	clearMark()
end

---------------------------------------------------------------- S09
local function S09()
	clock("S09")
	Movement.lock()
	-- 엠마가 침대에 들어오면 마마가 복도에서 들어와 엠마 앞까지 옴
	do
		local bed = World.point("S11_Bed")
		local m3, m2 = mamaPathPoint("M3"), mamaPathPoint("M2")
		local pts = {}
		if m3 then
			table.insert(pts, m3)
		end
		if m2 then
			table.insert(pts, m2)
		end
		if bed then
			local b = World.position(bed)
			local from = m2 or b
			local dir = Vector3.new(from.X - b.X, 0, from.Z - b.Z)
			table.insert(pts, b + (dir.Magnitude > 0.1 and dir.Unit * 4 or Vector3.new(4, 0, 0)))
		end
		walkMama(pts, 8)
	end
	UI.play(D.S09_Start)
	UI.play(State.flag("LATE") and D.S09_Late or D.S09_OnTime)
	UI.fade(true, 1.2)
	clock("S10")
	UI.fade(false, 0.6)
	-- 소등 직후 대사 구간만 어둡게 (밤 기본 조명은 그대로 두고 잠깐 덮음)
	local dark = Instance.new("ColorCorrectionEffect")
	dark.Name = "GF_LightsOut"
	dark.Brightness = -0.22
	dark.Contrast = 0.08
	dark.Saturation = -0.35
	dark.TintColor = Color3.fromRGB(170, 185, 235)
	dark.Parent = Lighting
	SceneUI.lightsOut() -- 피그마 S09-01 소등 화면 (E로 가위 챙기기)
	UI.play(D.S09_LightsOut)
	game:GetService("TweenService"):Create(dark, TweenInfo.new(1.5), { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	task.delay(1.6, function()
		dark:Destroy()
	end)
	-- 마마가 공동침실을 나간 뒤에야 감시 시작 (S10)
	walkMama({ mamaPathPoint("M2"), mamaPathPoint("M3") }, 8)
	Movement.unlock()
	goal("마마에게 들키지 않고 가위를 원래 위치에 돌려놓기")
end

---------------------------------------------------------------- S10
local function S10()
	Sound.bgm("Tension")
	talk(D.S10_Start)
	-- 새 디자인(S10-01B): 게임오버 없이 발각 알림 → 공동침실로 강제 복귀 (반납 전이면 반납 취소)
	local res = Stealth.run()
	State.setResult("scissorsReturned", res.returned)
	State.setResult("caught", res.caught)
	if res.caught then
		Sound.play("Caught")
		SceneUI.spotted(3) -- 피그마 S10-01B 발각 알림
		talk(D.S10_Caught)
		State.applyOnce("S10_CAUGHT", { suspicion = Config.Stealth.CaughtSuspicion })
	elseif res.returned then
		State.activity("S10_NIGHT", "NIGHT_SNEAK")
	end
	-- 발각이든 아니든 공동침실 엠마 침대 옆에서 S11 시작 (문턱·복도 어둠에 갇히지 않게)
	UI.fade(true, 1)
	World.teleport(World.point("S11_Bed"))
	task.wait(0.5)
	UI.fade(false, 1)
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
	-- 잠들기 전에 바로 하루 결과 노트(S11-01)를 펼침
	State.addNote("DAYX", "EMMA'S NOTE — DAY X · 오늘의 기록", resultNote())
	Movement.lock()
	SceneUI.dayResult() -- 피그마 S11-01 하루 결과 노트
	Movement.unlock()
	goal("잠들기")
	local clearMark = destMarker(World.point("S11_Bed"), "침대")
	I.waitFor("S11_Bed", "잠들기")
	clearMark()
	Movement.lock()
	UI.setQuestTitle("")
	UI.fade(true, 1.5)
	UI.fade(false, 0.5)
	SceneUI.dayEnd() -- 피그마 S11-02 하루 종료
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

-- 재료가 다 모이면 어느 장면에서든 목표 목록에 체크 (한 번 체크되면 유지)
local autoChecked = {}
State.Changed.Event:Connect(function()
	local c = Config.Craft
	if not autoChecked.milk and State.item("milk") >= c.MilkNeeded then
		autoChecked.milk = true
		UI.check("milk", true)
	end
	if not autoChecked.branch and State.item("branch") >= c.BranchNeeded then
		autoChecked.branch = true
		UI.check("branch", true)
	end
end)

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
		-- 건너뛴 장면에서 끝났을 목표는 체크 (장면 번호 = 그 목표가 끝나는 장면)
		for id, doneAt in pairs({ milk = 2, exam = 3, train = 4, branch = 5, boat = 5, library = 7, scissors = 10 }) do
			if startAt > doneAt then
				UI.check(id, true)
			end
		end
		-- 테스트 시작 위치: 그 장면이 시작되는 곳으로 옮김 (S09~S11은 공동침실)
		local name = Scenes.names[startAt]
		local alt = ({ [8] = "S08_Boat", [9] = "S01_Start", [10] = "S01_Start", [11] = "S11_Bed" })[startAt]
		local p = World.find("Points", name .. "_Start") or (alt and World.waitFind("Points", alt, 8))
		if p then
			World.teleport(p)
		end
	end
	for i = startAt, #Scenes.order do
		print("[GF] 장면 시작:", Scenes.names[i])
		Scenes.order[i]()
	end
	print("[GF] DAY X 종료")
end

return Scenes
