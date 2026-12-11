-- Minigames : 식사 경쟁(S02), 시험(S03), 술래잡기(S04), 보트 제작(S05),
--             보트 이동(S06·S08), 책장 추리(S07), 모스부호(S07)

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)
local World = require(script.Parent.World)
local Movement = require(script.Parent.Movement)

local MG = {}
local DARK = Color3.fromRGB(50, 40, 30)

---------------------------------------------------------------- S02 아침 식사 (연타 경쟁)
-- 반환: true(엠마가 먼저 끝냄) / false
function MG.meal()
	local cfg = Config.Meal
	local f, body = UI.modal("아침 식사 — Space를 연타해서 먼저 다 먹기!", UDim2.fromOffset(700, 420))
	local rows = {}
	local names = { { "엠마", 0 } }
	for _, n in ipairs(cfg.NpcPerSec) do
		table.insert(names, { n[1], n[2] })
	end
	for i, n in ipairs(names) do
		local y = (i - 1) * 56
		UI.text(body, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(100, 40), Text = n[1], TextColor3 = DARK, ZIndex = 32 })
		local bar = UI.new("Frame", { Position = UDim2.fromOffset(110, y + 8), Size = UDim2.new(1, -110, 0, 24), BackgroundColor3 = Color3.fromRGB(210, 200, 180), ZIndex = 32 }, body)
		local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = i == 1 and Color3.fromRGB(230, 130, 50) or Color3.fromRGB(130, 130, 130), ZIndex = 33 }, bar)
		rows[i] = { fill = fill, value = 0, rate = n[2] }
	end
	local timeLabel = UI.text(body, { Position = UDim2.new(0, 0, 1, -100), Size = UDim2.fromOffset(300, 30), TextColor3 = DARK, ZIndex = 32 })
	local btn = UI.button(body, "먹기! (Space)", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(240, 54), ZIndex = 33 })

	local function press()
		rows[1].value += 1
	end
	btn.MouseButton1Click:Connect(press)
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space then
			press()
		end
	end)

	local t = cfg.Duration
	local result = nil
	while result == nil do
		local dt = RunService.Heartbeat:Wait()
		t -= dt
		for i = 2, #rows do
			rows[i].value += rows[i].rate * dt * (0.8 + math.random() * 0.4)
		end
		for _, r in ipairs(rows) do
			r.fill.Size = UDim2.fromScale(math.clamp(r.value / cfg.Goal, 0, 1), 1)
		end
		timeLabel.Text = ("남은 시간 %.1f초"):format(math.max(0, t))
		if rows[1].value >= cfg.Goal then
			result = true
			for i = 2, #rows do
				if rows[i].value >= cfg.Goal then
					result = false -- 동률은 실패
				end
			end
		else
			for i = 2, #rows do
				if rows[i].value >= cfg.Goal then
					result = false
				end
			end
		end
		if t <= 0 and result == nil then
			result = false
		end
	end
	conn:Disconnect()
	task.wait(0.5)
	f:Destroy()
	return result
end

---------------------------------------------------------------- S03 정기 시험
-- 반환: 점수(0~100)
function MG.exam()
	local cfg = Config.Exam
	local qs = cfg.Questions
	local answers = {}
	local idx = 1
	local f, body = UI.modal("정기 시험", UDim2.fromOffset(860, 560))
	local header = UI.text(body, { Size = UDim2.new(1, 0, 0, 30), TextColor3 = DARK, ZIndex = 32 })
	local qLabel = UI.text(body, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 70), TextSize = 24, TextColor3 = DARK, ZIndex = 32 })
	local optBtns = {}
	for i = 1, 4 do
		optBtns[i] = UI.button(body, "", { Position = UDim2.fromOffset(0, 110 + (i - 1) * 58), Size = UDim2.new(1, 0, 0, 50), ZIndex = 33 })
	end
	local prev = UI.button(body, "◀ 이전", { Position = UDim2.new(0, 0, 1, -50), ZIndex = 33 })
	local nextB = UI.button(body, "다음 ▶", { Position = UDim2.new(0, 170, 1, -50), ZIndex = 33 })
	local submit = UI.button(body, "제출", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -50), ZIndex = 33, BackgroundColor3 = Color3.fromRGB(200, 90, 60), TextColor3 = Color3.new(1, 1, 1) })

	local function render()
		local q = qs[idx]
		local answered = 0
		for k in pairs(answers) do
			answered += 1
		end
		qLabel.Text = ("%d. %s"):format(idx, q.q)
		for i = 1, 4 do
			optBtns[i].Text = q.a[i] or ""
			optBtns[i].Visible = q.a[i] ~= nil
			optBtns[i].BackgroundColor3 = answers[idx] == i and Color3.fromRGB(230, 130, 50) or Color3.fromRGB(214, 178, 110)
		end
		header.Text = ("문항 %d / %d   (답한 문항 %d)"):format(idx, #qs, answered)
	end
	for i = 1, 4 do
		optBtns[i].MouseButton1Click:Connect(function()
			answers[idx] = i
			render()
		end)
	end
	prev.MouseButton1Click:Connect(function()
		idx = math.max(1, idx - 1)
		render()
	end)
	nextB.MouseButton1Click:Connect(function()
		idx = math.min(#qs, idx + 1)
		render()
	end)
	local done = false
	submit.MouseButton1Click:Connect(function()
		done = true
	end)
	-- 키보드: 1~4 답 고르기, ←/→ 문항 이동
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 4 and qs[idx].a[n] then
			answers[idx] = n
			render()
		elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
			idx = math.min(#qs, idx + 1)
			render()
		elseif input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
			idx = math.max(1, idx - 1)
			render()
		end
	end)
	render()

	local t = cfg.TimeLimit
	while not done and t > 0 do
		t -= RunService.Heartbeat:Wait()
		UI.setTimer(t, "시험 ")
	end
	UI.setTimer(nil)
	keyConn:Disconnect()
	local correct = 0
	for i, q in ipairs(qs) do
		if answers[i] == q.correct then
			correct += 1 -- 미응답은 오답
		end
	end
	f:Destroy()
	return math.floor(correct / #qs * 100 + 0.5)
end

---------------------------------------------------------------- S04 술래잡기
-- choice: 1(2인) 2(3~4인) 3(5~7인). 반환: "finish" / "caught" / "rest"
function MG.tag(choice, gatherPoint)
	local cfg = Config.Tag
	local roundTime = cfg.RoundTime[choice]
	local chaser = World.npc(choice == 1 and "Norman" or "Don", choice == 1 and "노먼(술래)" or "돈(술래)")
	local origin = World.position(gatherPoint)
	chaser:PivotTo(CFrame.new(origin + Vector3.new(0, 2.5, 0)))

	Movement.showStamina = true
	for i = cfg.CountDown, 1, -1 do
		UI.toast(("술래가 숫자를 세는 중… %d"):format(i), 1)
		task.wait(1)
	end
	UI.toast("여덟, 아홉, 열! 간다!", 1.5)

	-- 벤치 휴식 (선택)
	local rested = false
	local bench = World.point("S04_Bench")
	local benchPrompt
	if bench then
		benchPrompt = require(script.Parent.Interaction).prompt(bench, "쉬기")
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
		UI.setTimer(t, "술래잡기 ")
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
	UI.setTimer(nil)
	Movement.showStamina = false
	return result
end

---------------------------------------------------------------- S05 보트 제작
function MG.craft()
	local cfg = Config.Craft
	local f, body = UI.modal("보트 만들기", UDim2.fromOffset(600, 380))
	local lines = {
		("우유팩  %d / %d"):format(State.item("milk"), cfg.MilkNeeded),
		("빨대  %d / %d"):format(State.item("straw"), cfg.MilkNeeded),
		("나뭇가지  %d / %d"):format(State.item("branch"), cfg.BranchNeeded),
		("가위  %s"):format(State.item("scissors") > 0 and "있음" or "없음"),
	}
	UI.text(body, { Size = UDim2.new(1, 0, 0, 200), Text = table.concat(lines, "\n"), TextSize = 24, TextColor3 = DARK, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 32 })
	local ok = State.item("milk") >= cfg.MilkNeeded and State.item("branch") >= cfg.BranchNeeded and State.item("scissors") > 0
	local b = UI.button(body, ok and "만들기" or "재료 부족", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), ZIndex = 33 })
	local closed = Instance.new("BindableEvent")
	b.MouseButton1Click:Connect(function()
		closed:Fire(ok)
	end)
	local made = closed.Event:Wait()
	f:Destroy()
	if made then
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
	local boat = World.find("Points", "Boat")
	local tempBoat = nil
	if not boat and #path >= 2 then
		-- 보트 모델이 없으면 임시 갈색 판 보트
		tempBoat = Instance.new("Part")
		tempBoat.Name = "GF_TempBoat"
		tempBoat.Anchored, tempBoat.CanCollide, tempBoat.CanQuery = true, false, false
		tempBoat.Size = Vector3.new(4, 1, 7)
		tempBoat.Color = Color3.fromRGB(240, 235, 220)
		tempBoat.Material = Enum.Material.SmoothPlastic
		tempBoat.Parent = workspace.CurrentCamera
		boat = tempBoat
	end
	if #path < 2 or not r then
		UI.fade(true, 0.5)
		World.teleport(World.point(arrivePointName))
		UI.fade(false, 0.5)
		return
	end
	r.Anchored = true
	local pos = path[1]
	for i = 2, #path do
		local goal = path[i]
		while (goal - pos).Magnitude > 0.5 do
			local dt = RunService.Heartbeat:Wait()
			local step = math.min((goal - pos).Magnitude, Config.Boat.Speed * dt)
			pos += (goal - pos).Unit * step
			local look = CFrame.lookAt(pos, Vector3.new(goal.X, pos.Y, goal.Z))
			r.CFrame = look + Vector3.new(0, 3, 0)
			if boat then
				boat:PivotTo(look)
			end
		end
	end
	r.Anchored = false
	if tempBoat then
		tempBoat:Destroy()
	end
	World.teleport(World.point(arrivePointName))
end

---------------------------------------------------------------- S07 책장 추리
-- 정답(B302·B308·B311)을 고를 때까지 반복. 오답이면 혼잣말 후 다시 선택.
function MG.books()
	local f, body = UI.modal("B300번대 책장 — 암호가 숨겨진 세 권을 고르세요", UDim2.fromOffset(960, 600))
	UI.text(body, {
		Size = UDim2.new(1, 0, 0, 130),
		Text = table.concat(Config.BookConditions, "\n"),
		TextSize = 17,
		TextColor3 = DARK,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 32,
	})
	local selected = {}
	local btns = {}
	local shelfNames = { "상단", "중단", "하단" }
	for i, book in ipairs(Config.Books) do
		local row = math.floor((i - 1) / 4)
		local col = (i - 1) % 4
		if col == 0 then
			UI.text(body, { Position = UDim2.fromOffset(0, 150 + row * 80), Size = UDim2.fromOffset(60, 64), Text = shelfNames[row + 1], TextColor3 = DARK, ZIndex = 32 })
		end
		local b = UI.button(body, ("%s\n%s"):format(book[1], book[2]), {
			Position = UDim2.fromOffset(70 + col * 200, 150 + row * 80),
			Size = UDim2.fromOffset(185, 64),
			BackgroundColor3 = Config.BookColors[book[2]],
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 33,
		})
		local stroke = UI.new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		btns[book[1]] = stroke
		b.MouseButton1Click:Connect(function()
			if selected[book[1]] then
				selected[book[1]] = nil
			else
				local n = 0
				for _ in pairs(selected) do
					n += 1
				end
				if n >= 3 then
					return
				end
				selected[book[1]] = true
			end
			for id, s in pairs(btns) do
				s.Thickness = selected[id] and 5 or 0
			end
		end)
	end
	local submit = UI.button(body, "제출", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), ZIndex = 33 })
	local tries = Instance.new("BindableEvent")
	submit.MouseButton1Click:Connect(function()
		tries:Fire()
	end)
	while true do
		tries.Event:Wait()
		local n, ok = 0, true
		for id in pairs(selected) do
			n += 1
			if not Config.BookAnswer[id] then
				ok = false
			end
		end
		if n == 3 and ok then
			break
		elseif n == 3 then
			UI.toast("엠마(속마음) '이 조합은 아닌 것 같아. 다시 확인해 보자.'", 3)
		else
			UI.toast("세 권을 골라야 해.", 2)
		end
	end
	f:Destroy()
end

---------------------------------------------------------------- S07 모스부호
local MORSE = {
	A = ".-", B = "-...", C = "-.-.", D = "-..", E = ".", F = "..-.", G = "--.", H = "....", I = "..", J = ".---",
	K = "-.-", L = ".-..", M = "--", N = "-.", O = "---", P = ".--.", Q = "--.-", R = ".-.", S = "...", T = "-",
	U = "..-", V = "...-", W = ".--", X = "-..-", Y = "-.--", Z = "--..",
}

local function encode(word)
	local parts = {}
	for ch in word:upper():gmatch("%a") do
		table.insert(parts, MORSE[ch])
	end
	return table.concat(parts, "  /  ")
end

local function chartText()
	local keys = {}
	for k in pairs(MORSE) do
		table.insert(keys, k)
	end
	table.sort(keys)
	local out = {}
	for i, k in ipairs(keys) do
		table.insert(out, ("%s %s"):format(k, MORSE[k]))
		if i % 6 == 0 then
			table.insert(out, "\n")
		else
			table.insert(out, "     ")
		end
	end
	return table.concat(out)
end

-- index번째 쪽지 해독. 맞히면 true
function MG.morse(index)
	local item = Config.Morse[index]
	local f, body = UI.modal(("암호 쪽지 %d / %d"):format(index, #Config.Morse), UDim2.fromOffset(860, 560))
	UI.text(body, { Size = UDim2.new(1, 0, 0, 50), Text = encode(item.answer), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = DARK, ZIndex = 32 })
	UI.text(body, { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 200), Text = "해독표\n" .. chartText(), TextSize = 17, TextColor3 = DARK, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 32 })
	local box = UI.new("TextBox", {
		Position = UDim2.new(0, 0, 1, -110),
		Size = UDim2.new(1, -180, 0, 50),
		PlaceholderText = "해독한 영어 단어 입력",
		Text = "",
		Font = Enum.Font.GothamMedium,
		TextSize = 24,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClearTextOnFocus = false,
		ZIndex = 33,
	}, body)
	local hint = UI.text(body, { Position = UDim2.new(0, 0, 1, -50), Size = UDim2.new(1, -180, 0, 40), TextColor3 = Color3.fromRGB(160, 60, 40), ZIndex = 32 })
	local ok = UI.button(body, "확인", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -110), ZIndex = 33 })
	local wrong = 0
	local solved = Instance.new("BindableEvent")
	local function check()
		if box.Text:upper():gsub("%s", "") == item.answer then
			solved:Fire()
		else
			wrong += 1
			hint.Text = "다시 해 보자."
			if wrong >= Config.MorseRevealAfter then
				hint.Text = "힌트: " .. item.answer
			end
		end
	end
	ok.MouseButton1Click:Connect(check)
	box.FocusLost:Connect(function(enter)
		if enter then
			check()
		end
	end)
	solved.Event:Wait()
	f:Destroy()
	State.addNote("MORSE_" .. index, ("모스부호 %d — %s"):format(index, item.answer), item.note)
	UI.toast("엠마의 노트에 기록되었다. (N)", 2)
	return true
end

return MG
