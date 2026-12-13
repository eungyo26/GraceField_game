-- Minigames : 식사 경쟁(S02), 시험(S03), 술래잡기(S04), 보트 제작(S05),
--             보트 이동(S06·S08), 책장 추리(S07), 모스부호(S07)
-- 화면은 피그마 디자인 (FigmaScreen + FigmaSpecs/s0x_*.lua)

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)
local World = require(script.Parent.World)
local Movement = require(script.Parent.Movement)
local FigmaScreen = require(script.Parent.FigmaScreen)
local SceneUI = require(script.Parent.SceneUI)
local EscStack = require(script.Parent.EscStack)

local MG = {}
local GREEN, ORANGE, RED = Color3.fromHex("6F9A7A"), Color3.fromHex("E8913F"), Color3.fromHex("D9573F")
local mmss = SceneUI.mmss

local function toast(kind, msg, t)
	UI.hud.toast(kind, msg, t or 2.5)
end

-- 피그마 화면 하나를 새로 만듦 (미니게임마다 처음 상태로)
local function fresh(key, opts)
	local s = FigmaScreen.new(key, opts)
	s:hideExamples()
	return s
end

---------------------------------------------------------------- S02 아침 식사 (연타 경쟁)
-- 반환: true(엠마가 먼저 끝냄) / false
function MG.meal()
	local cfg = Config.Meal
	local s = fresh("s02_meal", { displayOrder = 7, dim = false })
	UI.hud.setHidden(true) -- 화면에 남은 시간·장소 칩이 따로 있어 HUD와 겹침
	local banner = s:group({ 760, 55, 400, 100 })
	local tracks = s:rectsNamed("Track")
	local rows = {}
	local names = { { "엠마", 0 } }
	for _, n in ipairs(cfg.NpcPerSec) do
		table.insert(names, { n[1], n[2] })
	end
	for i = 1, 4 do
		local n = names[i]
		local tr = tracks[i]
		if n and tr then
			s:setText("Name", n[1], i)
			s:cover({ tr[1] + 1, tr[2] + 1, tr[3] - 2, tr[4] - 2 }, "E8DEC6", 8) -- 그림 속 예시 채움을 가림
			rows[i] = { fill = s:fill(tr, i == 1 and ORANGE or Color3.fromHex("C9BFAE"), nil, 8), value = 0, rate = n[2], name = n[1] }
			rows[i].fill.set(0)
		else
			-- 줄이 남으면 숨김
			s:setText("Name", "", i)
			s:setText("Value", "", i)
		end
	end
	s:setText("00:20", mmss(cfg.Duration))
	s:show(0.2)
	task.delay(2.5, function()
		banner.set(false)
	end)

	local eatBtn
	local pressShade
	local function press()
		rows[1].value += 1
		-- 연타할 때 오른쪽 식사하기 버튼이 눌리는 느낌 (어둡게 + 살짝 작아짐)
		if pressShade then
			pressShade.BackgroundTransparency = 0.45
			game:GetService("TweenService"):Create(pressShade, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play()
			local sc = eatBtn:FindFirstChild("PressScale")
			if sc then
				sc.Scale = 0.94
				game:GetService("TweenService"):Create(sc, TweenInfo.new(0.12), { Scale = 1 }):Play()
			end
		end
	end
	eatBtn = s:button("EatButton · 식사하기 (ImageButton)", press)
	if eatBtn then
		pressShade = Instance.new("Frame")
		pressShade.Name = "PressShade"
		pressShade.BackgroundColor3 = Color3.new(0, 0, 0)
		pressShade.BackgroundTransparency = 1
		pressShade.BorderSizePixel = 0
		pressShade.Size = UDim2.fromScale(1, 1)
		pressShade.ZIndex = 7
		pressShade.Parent = eatBtn
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = pressShade
		local sc = Instance.new("UIScale")
		sc.Name = "PressScale"
		sc.Parent = eatBtn
	end
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space then
			press()
		end
	end)
	local pop = EscStack.push(function() end)

	-- 식탁 위 급식판 음식이 먹는 만큼 줄어듦 (DiningVisuals/Tray_엠마·아이들)
	-- 급식판에서 가장 큰 파트(판)는 남기고 나머지(음식)를 진행률만큼 숨김
	local trays = {}
	for i, key in ipairs({ "Tray_Emma", "Tray_Norman", "Tray_Leo", "Tray_Rea" }) do
		local tray = World.find("DiningVisuals", key)
		if tray and rows[i] then
			local parts, biggest, bigVol = {}, nil, -1
			for _, d in ipairs(tray:GetDescendants()) do
				if d:IsA("BasePart") then
					table.insert(parts, d)
					local v = d.Size.X * d.Size.Y * d.Size.Z
					if v > bigVol then
						biggest, bigVol = d, v
					end
				end
			end
			local food = {}
			for _, d in ipairs(parts) do
				if d ~= biggest then
					d.LocalTransparencyModifier = 0
					table.insert(food, d)
				end
			end
			-- 위에 있는 것부터 없어지게
			table.sort(food, function(a, b)
				return a.Position.Y > b.Position.Y
			end)
			trays[i] = food
		end
	end
	local function updateTrays()
		for i, food in pairs(trays) do
			local p = math.clamp(rows[i].value / cfg.Goal, 0, 1)
			local gone = math.floor(p * #food + 0.0001)
			for k, d in ipairs(food) do
				d.LocalTransparencyModifier = k <= gone and 1 or 0
			end
		end
	end

	local t = cfg.Duration
	local result = nil
	while result == nil do
		local dt = RunService.Heartbeat:Wait()
		t -= dt
		for i = 2, #rows do
			rows[i].value += rows[i].rate * dt * (0.8 + math.random() * 0.4)
		end
		local lead, leadV = 1, -1
		for i, r in ipairs(rows) do
			local p = math.clamp(r.value / cfg.Goal, 0, 1)
			r.fill.set(p)
			s:setText("Value", ("%d%%"):format(math.floor(p * 100)), i)
			if r.value > leadV then
				lead, leadV = i, r.value
			end
		end
		updateTrays()
		s:setText("엠마가 선두예요!", lead == 1 and "엠마가 선두예요!" or (rows[lead].name .. "가 앞서고 있어요"))
		s:setText("00:20", mmss(math.ceil(math.max(0, t))))
		local npcDone = false
		for i = 2, #rows do
			if rows[i].value >= cfg.Goal then
				npcDone = true
			end
		end
		if rows[1].value >= cfg.Goal then
			result = not npcDone -- 동률은 실패
		elseif npcDone or t <= 0 then
			result = false
		end
	end
	conn:Disconnect()
	pop()
	task.wait(0.6)
	s:destroy()
	UI.hud.setHidden(false)
	return result
end

---------------------------------------------------------------- S03 정기 시험
-- 피그마 S03-01 '그림 방정식 시험지': 책·사과·클로버 값은 문제마다 무작위, 보기 2×2.
-- 문제 수는 Config.Exam.Rounds, 전체 제한 시간 Config.Exam.TimeLimit. 미응답은 오답.
-- 반환: 점수(0~100), { correct, total, unanswered, submitted }
local function makePuzzle()
	local rng = Random.new()
	local book = ({ 6, 8, 10, 12 })[rng:NextInteger(1, 4)]
	local apple = rng:NextInteger(2, 7)
	local clover = rng:NextInteger(1, 3)
	local answer = apple + clover * book
	-- 흔한 실수로 나오는 값들을 오답 보기로
	local wrong = { (apple + clover) * book, apple + clover + book, apple + 2 * clover * book, answer + book, answer - clover, answer + 5 }
	local opts, seen = { answer }, { [answer] = true }
	for _, w in ipairs(wrong) do
		if #opts >= 4 then
			break
		end
		if w > 0 and not seen[w] then
			seen[w] = true
			table.insert(opts, w)
		end
	end
	for i = #opts, 2, -1 do -- 섞기
		local j = rng:NextInteger(1, i)
		opts[i], opts[j] = opts[j], opts[i]
	end
	local correct = table.find(opts, answer)
	return { rows = { 3 * book, book + 2 * apple, apple + 4 * clover }, opts = opts, correct = correct }
end

function MG.exam()
	local cfg = Config.Exam
	local rounds = cfg.Rounds or 5
	local s = fresh("s03_exam", { displayOrder = 7 })
	local L = s.labels
	local banner = s:group({ 40, 140, 207, 108 }) -- 마마의 시작 안내 (잠시 뒤 사라짐)
	s:group({ 40, 258, 300, 55 }).set(false) -- 피그마 설명용 메모(배너 상태)
	s:setText(L[3], "")
	s:setText(L[4], "남은 시간") -- '임시값' 표시는 hideExamples가 숨겨서 다시 씀
	L[7].Size = UDim2.fromOffset(600, L[7].Size.Y.Offset) -- '· 문제 n / N'을 붙여도 한 줄로
	L[7].TextWrapped = false
	local RESULT = { L[16], L[21], L[26] } -- 줄 1~3 결과 숫자
	for _, l in ipairs(RESULT) do -- 두 자리 수도 들어가게 가운데 맞춤으로 넓힘
		local cx = l.Position.X.Offset + l.Size.X.Offset / 2
		l.Position = UDim2.fromOffset(cx - 50, l.Position.Y.Offset)
		l.Size = UDim2.fromOffset(100, l.Size.Y.Offset)
		l.TextXAlignment = Enum.TextXAlignment.Center
	end
	do -- 4번 줄 '?'를 동그라미 가운데로 (피그마 글자 상자는 위쪽 정렬이라 위로 치우침)
		local q = L[31]
		q.Position = UDim2.fromOffset(1309 - 40, 662 - 40)
		q.Size = UDim2.fromOffset(80, 80)
		q.TextXAlignment = Enum.TextXAlignment.Center
		q.TextYAlignment = Enum.TextYAlignment.Center
	end
	local NUM, ANS = { L[32], L[34], L[36], L[38] }, { L[33], L[35], L[37], L[39] }
	local numColor = NUM[1].TextColor3
	-- 보기 칸·번호 동그라미를 다시 그려 선택 상태를 표시
	local optRects, optCover, optCircle = {}, {}, {}
	for i = 1, 4 do
		local r = s:rect("AnswerOption · " .. i)
		optRects[i] = r
		optCover[i] = s:cover(r, "FFFDF5", 12, "C9B48C")
		local cx, cy = r[1] + 43, r[2] + r[4] / 2
		optCircle[i] = s:circle(cx, cy, 44, "FFFFFF", "2B2118")
		local nl = NUM[i]
		nl.Position = UDim2.fromOffset(cx - 22, cy - 22)
		nl.Size = UDim2.fromOffset(44, 44)
		nl.TextXAlignment = Enum.TextXAlignment.Center
		nl.TextYAlignment = Enum.TextYAlignment.Center
	end

	local round, picked, puzzle = 1, nil, nil
	local correct, unanswered = 0, 0
	local function render()
		s:setText(L[7], ("그레이스 필드 하우스 · 문제 %d / %d"):format(round, rounds))
		for i = 1, 3 do
			RESULT[i].Text = tostring(puzzle.rows[i])
		end
		for i = 1, 4 do
			local sel = picked == i
			ANS[i].Text = tostring(puzzle.opts[i])
			optCover[i].BackgroundColor3 = Color3.fromHex(sel and "FDEBD6" or "FFFDF5")
			optCover[i].UIStroke.Color = Color3.fromHex(sel and "E8913F" or "C9B48C")
			optCover[i].UIStroke.Thickness = sel and 2 or 1
			optCircle[i].BackgroundColor3 = sel and ORANGE or Color3.new(1, 1, 1)
			optCircle[i].UIStroke.Color = sel and ORANGE or Color3.fromHex("2B2118")
			NUM[i].TextColor3 = sel and Color3.new(1, 1, 1) or numColor
		end
		s:setText(L[41], round < rounds and "다음 문제" or "제출하기")
	end
	local done, submitted = false, false
	local function nextRound()
		if picked == nil then
			unanswered += 1
		elseif picked == puzzle.correct then
			correct += 1
		end
		if round >= rounds then
			done, submitted = true, true
			return
		end
		round += 1
		picked = nil
		puzzle = makePuzzle()
		render()
	end
	for i = 1, 4 do
		s:button(optRects[i], function()
			picked = i
			render()
		end)
	end
	s:button("Btn · 제출하기", nextRound)
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 4 then
			picked = n
			render()
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			nextRound()
		end
	end)
	local pop = EscStack.push(function() end)
	UI.hud.setHidden(true) -- 시험지 화면에 장소 칩·남은 시간이 따로 있음
	puzzle = makePuzzle()
	render()
	s:show(0.25)
	task.delay(2.5, function()
		banner.set(false)
	end)

	local t = cfg.TimeLimit
	while not done and t > 0 do
		t -= RunService.Heartbeat:Wait()
		s:setText(L[5], mmss(math.max(0, math.ceil(t))))
	end
	keyConn:Disconnect()
	pop()
	UI.hud.setHidden(false)
	if not done then -- 시간 종료: 지금 문제와 남은 문제는 미응답(오답)
		if picked == nil then
			unanswered += 1
		elseif picked == puzzle.correct then
			correct += 1
		end
		unanswered += rounds - round
	end
	s:destroy()
	return math.floor(correct / rounds * 100 + 0.5), { correct = correct, total = rounds, unanswered = unanswered, submitted = submitted }
end

---------------------------------------------------------------- S04 술래잡기
-- choice: 1(2인) 2(3~4인) 3(5~7인). 반환: "finish" / "caught" / "rest"
function MG.tag(choice, gatherPoint)
	local cfg = Config.Tag
	local roundTime = cfg.RoundTime[choice]
	local chaserName = choice == 1 and "Norman" or (cfg.Chaser or "Phil")
	local chaser = World.npc(chaserName, chaserName == "Norman" and "노먼(술래)" or "필(술래)")
	local origin = World.position(gatherPoint)
	chaser:PivotTo(CFrame.new(origin + Vector3.new(0, 2.5, 0)))

	-- 피그마 S04-02: 라운드 타이머 + 준비 카운트
	local s = fresh("s04_hud", { displayOrder = 6, dim = false })
	s:only({ { 830, 50, 262, 104 } })
	s:cover({ 846, 132, 228, 8 }, "E8DEC6", 4)
	local bar = s:fill({ 846, 132, 228, 8 }, ORANGE, nil, 4)
	local labels = { "2인", "3~4인", "5~7인" }
	local roundLabel = ("%s · %d초 라운드"):format(labels[choice], roundTime)
	s:setText("3~4인 · 50초 라운드", roundLabel)
	s:setText("00:32", mmss(roundTime))
	bar.set(1)
	s:show()

	Movement.showStamina = true
	-- 준비 카운트: 타이머 칸 윗줄에 표시 (새 피그마에는 카운트 상자가 따로 없음)
	for i = cfg.CountDown, 1, -1 do
		s:setText("3~4인 · 50초 라운드", i > 3 and ("술래가 숫자를 세는 중 · %d"):format(i) or ("%d · 준비"):format(i))
		task.wait(1)
	end
	s:setText("3~4인 · 50초 라운드", roundLabel)
	toast("objective", "여덟, 아홉, 열! 간다!", 1.5)

	-- 벤치 휴식 (선택)
	local rested = false
	local bench = World.point("S04_Bench")
	local benchPrompt
	if bench then
		benchPrompt = require(script.Parent.Interaction).prompt(bench, "벤치에서 휴식")
		benchPrompt.Triggered:Connect(function()
			rested = true
		end)
	end

	local t = roundTime
	local result = "finish"
	local wanderT, wanderDir = 0, Vector3.new(1, 0, 0)
	while t > 0 do
		local dt = RunService.Heartbeat:Wait()
		t -= dt
		s:setText("00:32", mmss(math.ceil(t)))
		bar.set(t / roundTime)
		bar.bar.BackgroundColor3 = t <= 10 and RED or ORANGE
		if rested then
			result = "rest"
			break
		end
		local r = World.root()
		if r then
			local cpos = chaser:GetPivot().Position
			local target = Vector3.new(r.Position.X, cpos.Y, r.Position.Z)
			local diff = target - cpos
			local dist = diff.Magnitude
			if dist <= cfg.CatchDistance then
				result = "caught"
				break
			end
			-- 웅크린 채 멀리 있으면 술래가 놓치고 근처를 두리번거림 (간단한 은신)
			local hidden = Movement.mode == "Crouch" and dist > 14
			-- 술래 속도는 처음엔 느리다가 끝으로 갈수록 빨라짐 (75% → 100%)
			local progress = 1 - t / roundTime
			local speed = cfg.TaggerSpeed * (0.75 + 0.25 * progress)
			if not hidden then
				local move = diff.Unit * math.min(dist, speed * dt)
				chaser:PivotTo(CFrame.lookAt(cpos + move, target))
			else
				wanderT -= dt
				if wanderT <= 0 then
					wanderT = 1.5
					local a = math.random() * math.pi * 2
					wanderDir = Vector3.new(math.cos(a), 0, math.sin(a))
				end
				local move = wanderDir * speed * 0.4 * dt
				chaser:PivotTo(CFrame.lookAt(cpos + move, cpos + move + wanderDir))
			end
		end
	end
	if benchPrompt then
		benchPrompt:Destroy()
	end
	s:destroy()
	Movement.showStamina = false
	return result
end

---------------------------------------------------------------- S05 보트 제작 (재료를 설계도 칸으로 끌어다 놓기)
-- 반환: true(완성) / false(닫기 · 재료 유지)
local MATS = {
	{ key = "milk", name = "우유팩", icon = "item_milk", slot = "Slot · 우유팩", row = { 58, 214, 299, 78 }, need = function() return Config.Craft.MilkNeeded end },
	{ key = "straw", name = "빨대", icon = "item_straw", slot = "Slot · 빨대 (놓기 대기)", row = { 58, 304, 299, 79 }, need = function() return Config.Craft.MilkNeeded end },
	{ key = "branch", name = "나뭇가지", icon = "item_twigs", slot = "Slot · 나뭇가지", row = { 58, 395, 299, 78 }, need = function() return Config.Craft.BranchNeeded end },
}
function MG.craft()
	local s = fresh("s05_craft", { displayOrder = 7 })
	local placed = {}
	local slotCover, slotIcon = {}, {}
	for i, m in ipairs(MATS) do
		local r = s:rect(m.slot)
		m.rect = r
		slotCover[i] = s:cover(r, "FFF8E9", 14, "D9C7A3")
		slotIcon[i] = s:image({ r[1] + (r[3] - 64) / 2, r[2] + 17, 64, 64 }, Config.asset("ui/inv/" .. m.icon))
	end
	local doneCover = s:cover(s:rect("Btn · 제작 완료 (비활성)"), "E8913F", 12)
	local function have(m)
		return State.item(m.key) >= m.need()
	end
	local function ready()
		return State.item("scissors") > 0 and placed[1] and placed[2] and placed[3]
	end
	local function render()
		local left = {}
		for i, m in ipairs(MATS) do
			local p = placed[i]
			slotCover[i].BackgroundColor3 = Color3.fromHex(p and "EAF3E6" or "FFF8E9")
			slotCover[i].UIStroke.Color = Color3.fromHex(p and "5E9468" or "D9C7A3")
			slotIcon[i].ImageTransparency = p and 0 or 0.55
			s:setText("우유팩 자리", m.name .. " 자리", i)
			local cnt = ("%d / %d"):format(math.min(State.item(m.key), m.need()), m.need())
			s:setText("0 / 30", p and (cnt .. " ✓ 배치됨") or (have(m) and "여기에 놓기" or ("부족 · " .. cnt)), i)
			s:setText("보유 30개", p and ("%d개 · 배치 완료"):format(m.need()) or ("보유 %d개"):format(State.item(m.key)), i)
			if not p then
				table.insert(left, m.name)
			end
		end
		doneCover.Visible = ready() and true or false
	end
	local function place(i)
		local m = MATS[i]
		if placed[i] then
			return
		end
		if not have(m) then
			toast("denied", ("%s가 부족해요 (%d / %d)"):format(m.name, State.item(m.key), m.need()))
			return
		end
		placed[i] = true
		render()
	end

	-- 끌어다 놓기: 왼쪽 재료 줄을 누른 채 설계도 칸으로. (그냥 눌러도 제자리에 놓임)
	local drag
	local function inRect(pt, r)
		return pt.X >= r[1] and pt.X <= r[1] + r[3] and pt.Y >= r[2] and pt.Y <= r[2] + r[4]
	end
	for i, m in ipairs(MATS) do
		local b = s:button(m.row, nil)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and not placed[i] then
				local ghost = s:add("ImageLabel", {
					Name = "Ghost", BackgroundTransparency = 1, Image = Config.asset("ui/inv/" .. m.icon),
					Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.15, ZIndex = 8,
				})
				local p = s:toCanvas(input.Position)
				ghost.Position = UDim2.fromOffset(p.X, p.Y)
				drag = { i = i, ghost = ghost, start = p }
			end
		end)
		s:button(m.rect, function()
			place(i)
		end)
	end
	local moveConn = UserInputService.InputChanged:Connect(function(input)
		if drag and input.UserInputType == Enum.UserInputType.MouseMovement then
			local p = s:toCanvas(input.Position)
			drag.ghost.Position = UDim2.fromOffset(p.X, p.Y)
		end
	end)
	local upConn = UserInputService.InputEnded:Connect(function(input)
		if drag and input.UserInputType == Enum.UserInputType.MouseButton1 then
			local p = s:toCanvas(input.Position)
			local d = drag
			drag = nil
			d.ghost:Destroy()
			local m = MATS[d.i]
			if inRect(p, m.rect) or (p - d.start).Magnitude < 8 then
				place(d.i)
			else
				for j, other in ipairs(MATS) do
					if j ~= d.i and inRect(p, other.rect) then
						toast("denied", ("여기는 %s 자리예요"):format(other.name))
					end
				end
			end
		end
	end)

	local ev = Instance.new("BindableEvent")
	s:button("Btn · 제작 완료 (비활성)", function()
		if ready() then
			ev:Fire(true)
		else
			toast("denied", "재료를 모두 설계도에 놓아야 해요")
		end
	end)
	s:button("Btn · 닫기", function()
		ev:Fire(false)
	end)
	local pop = EscStack.push(function()
		ev:Fire(false)
	end)
	render()
	s:show(0.25)
	local made = ev.Event:Wait()
	pop()
	moveConn:Disconnect()
	upConn:Disconnect()
	s:destroy()
	if made then
		local cfg = Config.Craft
		State.addItem("milk", -cfg.MilkNeeded)
		State.addItem("straw", -cfg.MilkNeeded)
		State.addItem("branch", -cfg.BranchNeeded)
		State.addItem("boat", 1) -- 가위는 소모하지 않음
	end
	return made
end

---------------------------------------------------------------- S06·S08 보트 이동
-- 경로(GF/BoatPath/B1, B2 ...)를 따라 자동 이동. reverse=true면 거꾸로.
-- 경로가 없으면 도착 지점(arrivePointName)으로 순간이동.
-- 우유팩 보트: 보트를 만든 뒤부터 강가(보트 길 첫 점)에 떠 있고, 타고 건너면 건너편 끝에 남음
-- 맵에 Points/Boat 모델이 있으면 그걸 쓰고, 없으면 간단한 하얀 우유팩 보트를 만듦
local boatModel = nil
local function getBoat()
	if boatModel and boatModel.Parent then
		return boatModel
	end
	local mapBoat = World.find("Points", "Boat")
	if mapBoat then
		boatModel = mapBoat
		return boatModel
	end
	local m = Instance.new("Model")
	m.Name = "GF_MilkBoat"
	local function part(name, size, offset, color)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Size = size
		p.CFrame = CFrame.new(offset)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local white, blue = Color3.fromRGB(245, 242, 232), Color3.fromRGB(120, 165, 215)
	local base = part("Base", Vector3.new(4.5, 0.8, 8), Vector3.new(0, 0, 0), white)
	part("SideL", Vector3.new(0.5, 1.2, 8), Vector3.new(-2.25, 0.9, 0), blue)
	part("SideR", Vector3.new(0.5, 1.2, 8), Vector3.new(2.25, 0.9, 0), blue)
	part("Front", Vector3.new(4.5, 1.2, 0.5), Vector3.new(0, 0.9, -4), blue)
	part("Back", Vector3.new(4.5, 1.2, 0.5), Vector3.new(0, 0.9, 4), blue)
	m.PrimaryPart = base
	m.Parent = workspace
	boatModel = m
	return m
end

-- 맵 보트(Points/Boat)는 보트를 만들기 전엔 안 보이게
local boatShown = false
local function setBoatVisible(m, on)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = on and 0 or 1
		end
	end
end
task.spawn(function()
	local m = World.waitFind("Points", "Boat", 30)
	if m and not boatShown then
		setBoatVisible(m, false)
	end
end)

-- atEnd = false: 강가(첫 점), true: 건너편(마지막 점)
function MG.showBoat(atEnd)
	boatShown = true
	setBoatVisible(getBoat(), true)
	local path = World.path("BoatPath", "B")
	if #path < 1 then
		return
	end
	local i = atEnd and #path or 1
	local j = atEnd and math.max(1, #path - 1) or math.min(#path, 2)
	local at, toward = path[i], path[j]
	local look = (toward - at).Magnitude > 0.1 and CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)) or CFrame.new(at)
	getBoat():PivotTo(look)
end

function MG.boatRide(reverse, arrivePointName)
	local r = World.root()
	local path = World.path("BoatPath", "B")
	if reverse then
		local rev = {}
		for i = #path, 1, -1 do
			table.insert(rev, path[i])
		end
		path = rev
	end
	if #path < 2 or not r then
		UI.fade(true, 0.5)
		World.teleport(World.point(arrivePointName))
		UI.fade(false, 0.5)
		return
	end
	local boat = getBoat()
	-- 육지 타는 곳에서 보트로 옮겨 탐 (짧게 어둡게)
	UI.fade(true, 0.3)
	r.Anchored = true
	local pos = path[1]
	r.CFrame = CFrame.lookAt(pos, Vector3.new(path[2].X, pos.Y, path[2].Z)) + Vector3.new(0, 3, 0)
	boat:PivotTo(CFrame.lookAt(pos, Vector3.new(path[2].X, pos.Y, path[2].Z)))
	UI.fade(false, 0.3)
	for i = 2, #path do
		local goal = path[i]
		while (goal - pos).Magnitude > 0.5 do
			local dt = RunService.Heartbeat:Wait()
			local step = math.min((goal - pos).Magnitude, Config.Boat.Speed * dt)
			pos += (goal - pos).Unit * step
			local look = CFrame.lookAt(pos, Vector3.new(goal.X, pos.Y, goal.Z))
			r.CFrame = look + Vector3.new(0, 3, 0)
			boat:PivotTo(look)
		end
	end
	UI.fade(true, 0.3)
	r.Anchored = false
	World.teleport(World.point(arrivePointName))
	UI.fade(false, 0.3)
	-- 보트는 도착한 쪽 물가에 그대로 둠 (돌아올 때 다시 탐)
end

---------------------------------------------------------------- S07 책장 추리 (피그마 S07-01)
-- 정답(B302·B308·B311)을 고를 때까지 반복. 오답이면 알림 후 다시 선택.
local BADGE_BG = {
	B301 = "AA5D4C", B302 = "6A8376", B303 = "686D75", B304 = "747D5F", B305 = "8C6BB1", B306 = "D9B44A",
	B307 = "4F6D5A", B308 = "B5543C", B309 = "7D858F", B310 = "91644C", B311 = "56596A", B312 = "AA7776",
}
local CLUES = { { "S07_Desk", "사서 책상" }, { "S07_Chart", "분류표" }, { "S07_Loan", "대출 기록" }, { "S07_Memo", "서가 옆 메모" } }

local function hasNote(id)
	for _, n in ipairs(State.notes) do
		if n.id == id then
			return true
		end
	end
	return false
end

function MG.books()
	local s = fresh("s07_shelf", { displayOrder = 7 })
	s:group({ 770, 18, 380, 80 }).set(false) -- 위쪽 타이머는 TripTimer가 따로 띄움
	s:group({ 1625, 500, 260, 160 }).set(false) -- 예시 알림
	local selected = {} -- 순서 있는 목록
	local colorOf = {}
	for _, b in ipairs(Config.Books) do
		colorOf[b[1]] = b[2]
	end
	local marks = {}
	for _, book in ipairs(Config.Books) do
		local id = book[1]
		local r = s:rect("Book · " .. id)
		local badgeR = s:rect("SelectBadge", nil) -- 자리 계산용
		for _, rc in ipairs(s.spec.rects) do
			if rc.n == "SelectBadge" and rc.p:find("Book · " .. id, 1, true) then
				badgeR = rc.r
			end
		end
		-- 그림 속 '✓ 선택' 예시를 책 색으로 덮음
		s:cover({ badgeR[1] - 2, badgeR[2] - 2, badgeR[3] + 4, badgeR[4] + 4 }, BADGE_BG[id] or "777777", 4)
		-- 표지 색 띠 (퍼즐 조건 '표지 색'을 보여 줌)
		s:cover({ r[1] + 14, r[2] + 10, r[3] - 28, 14 }, Config.BookColors[book[2]], 4, "FFFFFF")
		local mark = s:cover({ r[1] + (r[3] - 62) / 2, r[2] + r[4] - 44, 62, 24 }, "E8913F", 12)
		local t = FigmaScreen.newInstance("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "✓ 선택", TextSize = 14,
			FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold), TextColor3 = Color3.new(1, 1, 1), ZIndex = 3,
		}, mark)
		local outline = s:cover(r, "FFFFFF", 8, "E8913F")
		outline.BackgroundTransparency = 1
		outline.UIStroke.Thickness = 4
		marks[id] = { mark, outline }
		s:button(r, function()
			for i, v in ipairs(selected) do
				if v == id then
					table.remove(selected, i)
					return MG._renderBooks()
				end
			end
			if #selected >= 3 then
				toast("denied", "세 권까지만 고를 수 있어요", 2)
				return
			end
			table.insert(selected, id)
			MG._renderBooks()
		end)
	end
	-- 퍼즐 조건 (피그마 단서 노트 아래 종이)
	local paper = s:cover({ 40, 615, 232, 330 }, "FFF8EA", 10, "D9C7A3")
	FigmaScreen.newInstance("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 10) }, paper)
	FigmaScreen.newInstance("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = "암호가 숨겨진 세 권의 조건\n\n" .. table.concat(Config.BookConditions, "\n"),
		TextSize = 15, LineHeight = 1.1, TextColor3 = Color3.fromHex("5A4A35"),
		FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium), ZIndex = 3,
	}, paper)
	-- 단서 노트 상태
	for i, c in ipairs(CLUES) do
		local got = hasNote(c[1])
		s:setText(i <= 2 and "기록됨" or "미발견", got and "기록됨" or "미발견", i <= 2 and i or i - 2)
	end
	-- 선택한 책 패널
	local chips = s:rectsNamed("ColorChip")
	local chipCover = {}
	for i, r in ipairs(chips) do
		chipCover[i] = s:cover(r, "D9CFBA", 4)
		s:button({ r[1], r[2], 280, r[4] }, function()
			if selected[i] then
				table.remove(selected, i)
				MG._renderBooks()
			end
		end)
	end
	function MG._renderBooks()
		local isSel = {}
		for _, v in ipairs(selected) do
			isSel[v] = true
		end
		for id, m in pairs(marks) do
			m[1].Visible = isSel[id] == true
			m[2].Visible = isSel[id] == true
		end
		s:setText("3/3 선택됨", ("%d/3 선택됨"):format(#selected))
		for i = 1, 3 do
			local v = selected[i]
			s:setText("빈 칸", v and ("%s · %s 표지"):format(v, colorOf[v]) or "빈 칸", i)
			s:setText("× 취소", v and "× 취소" or "", i)
			if chipCover[i] then
				chipCover[i].BackgroundColor3 = v and Config.BookColors[colorOf[v]] or Color3.fromHex("D9CFBA")
			end
		end
	end
	MG._renderBooks()
	local ev = Instance.new("BindableEvent")
	s:button("Btn · 제출하기", function()
		ev:Fire()
	end)
	local function noClose()
		toast("denied", "암호가 숨겨진 책을 찾아야 해요", 2)
	end
	s:button("Btn · 책장 닫기", noClose)
	local pop = EscStack.push(noClose)
	s:show(0.25)
	while true do
		ev.Event:Wait()
		local ok = #selected == 3
		for _, id in ipairs(selected) do
			if not Config.BookAnswer[id] then
				ok = false
			end
		end
		if ok then
			break
		elseif #selected == 3 then
			toast("denied", "다시 확인해 보세요 · 이 조합은 아닌 것 같아", 3)
		else
			toast("denied", "세 권을 골라야 해요", 2)
		end
	end
	pop()
	s:destroy()
end

---------------------------------------------------------------- S07 모스부호 (피그마 S07-02)
local MORSE = {
	A = ".-", B = "-...", C = "-.-.", D = "-..", E = ".", F = "..-.", G = "--.", H = "....", I = "..", J = ".---",
	K = "-.-", L = ".-..", M = "--", N = "-.", O = "---", P = ".--.", Q = "--.-", R = ".-.", S = "...", T = "-",
	U = "..-", V = "...-", W = ".--", X = "-..-", Y = "-.--", Z = "--..",
}

local function encode(word)
	local parts = {}
	for ch in word:upper():gmatch("%a") do
		local code = MORSE[ch]:gsub("%.", "·"):gsub("%-", "−")
		table.insert(parts, code)
	end
	return table.concat(parts, "   ")
end
local ORD = { "첫 번째", "두 번째", "세 번째", "네 번째", "다섯 번째" }

-- index번째 쪽지 해독. 맞히면 true
function MG.morse(index)
	local item = Config.Morse[index]
	local total = #Config.Morse
	local s = fresh("s07_morse", { displayOrder = 7 })
	s:group({ 770, 18, 380, 80 }).set(false)
	s:setText("해독 진행 1 / 3", ("해독 진행 %d / %d"):format(index - 1, total))
	-- 단계 점 3개
	-- 새 디자인엔 Dot 사각형이 없어서 단계 숫자 글자 자리에서 원 위치를 구함
	local stepNames = { s:label("✓"), s:label("2"), s:label("3") }
	for k = 1, 3 do
		local state = k < index and "done" or k == index and "now" or "wait"
		local l = stepNames[k]
		if l then
			local tr = s.spec.texts[l:GetAttribute("Index")].r
			local cx, cy = tr[1] + tr[3] / 2, tr[2] + tr[4] / 2
			s:circle(cx, cy, 24, state == "done" and "5E9468" or state == "now" and "E8913F" or "C9BBA3")
			l.TextColor3 = Color3.new(1, 1, 1)
		end
		if l then
			l.Text = state == "done" and "✓" or tostring(k)
		end
		s:setText("쪽지 1 · 해독 완료", ("쪽지 %d · %s"):format(k, state == "done" and "해독 완료" or state == "now" and "해독 중" or "대기"), k)
	end
	s:setText("쪽지 2", ("쪽지 %d"):format(index))
	s:setText("획득한 쪽지 3개 중 두 번째", ("획득한 쪽지 %d개 중 %s"):format(total, ORD[index] or ""))
	s:setText("·−· −−· ··· / ·−−· −·", encode(item.answer))
	-- 지력 추론 보조: 지력이 높을수록 구체적인 힌트
	local lv = math.clamp(math.floor((State.stats.intellect or 0) / 20) + 1, 1, 5)
	s:setText("Lv.2 예시", ("Lv.%d"):format(lv))
	local hint = "같은 기호 묶음이 반복되는 자리를 먼저 맞춰 보세요."
	if lv >= 4 then
		hint = ("앞 두 글자는 %s 이에요. 나머지를 해독표에서 찾아보세요."):format(item.answer:sub(1, 2))
	elseif lv >= 2 then
		hint = ("첫 글자는 %s 이에요. 기호 묶음 하나가 글자 하나예요."):format(item.answer:sub(1, 1))
	end
	s:setText("같은 기호 묶음이 반복되는 자리를 먼저 맞춰 보세요.", hint)
	-- 입력칸
	local ph = s:label("해독한 글자를 입력하세요")
	if ph then
		ph.Visible = false
	end
	local box = s:add("TextBox", {
		Name = "Answer",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(240, 626),
		Size = UDim2.fromOffset(616, 46),
		Text = "",
		PlaceholderText = "해독한 글자를 입력하세요",
		PlaceholderColor3 = Color3.fromHex("A89880"),
		TextColor3 = Color3.fromHex("3B2F22"),
		TextSize = 26,
		FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		ZIndex = 7,
	})
	local wrong = 0
	local solved = Instance.new("BindableEvent")
	local function check()
		if box.Text:upper():gsub("%s", "") == item.answer then
			solved:Fire()
		else
			wrong += 1
			local msg = wrong >= Config.MorseRevealAfter and ("힌트: " .. item.answer) or "엠마(속마음) '이게 아닌가……' 다시 입력해 보자"
			toast("denied", msg, 3)
		end
	end
	s:button("Btn · 해독 완료", check)
	box.FocusLost:Connect(function(enter)
		if enter then
			check()
		end
	end)
	local function noClose()
		toast("denied", "쪽지를 끝까지 해독하자", 2)
	end
	s:button("Btn · 닫기", noClose)
	local pop = EscStack.push(noClose)
	s:show(0.25)
	task.delay(0.3, function()
		if box.Parent then
			box:CaptureFocus()
		end
	end)
	solved.Event:Wait()
	pop()
	s:destroy()
	State.addNote("MORSE_" .. index, ("모스부호 %d — %s"):format(index, item.answer), item.note)
	toast("item", "단서가 노트에 기록됐어요 (N)", 2.5)
	return true
end

return MG
