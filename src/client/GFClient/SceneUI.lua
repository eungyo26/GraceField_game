-- SceneUI : DAY X 장면별 피그마 화면 (결과 카드·노트·야간 HUD 등). Scenes.lua·Minigames.lua가 부른다.
-- 화면 그림·글자 위치는 FigmaSpecs/<키>.lua (자동 생성), 여기서는 값만 채우고 버튼을 잇는다.

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local FigmaScreen = require(script.Parent.FigmaScreen)
local EscStack = require(script.Parent.EscStack)

local SceneUI = {}
local GREEN, ORANGE, RED = Color3.fromHex("6F9A7A"), Color3.fromHex("E8913F"), Color3.fromHex("D9573F")
local BADGE = {
	good = { "DDEBDD", "2F5A3C" },
	bad = { "F6D3CF", "8E2E2E" },
	warn = { "FBE3C4", "8A4B12" },
	plain = { "EFE6D2", "5A4A35" },
}

local cache = {}
local function screen(key, opts)
	local s = cache[key]
	if not s then
		s = FigmaScreen.new(key, opts)
		s:hideExamples()
		cache[key] = s
	end
	return s
end
SceneUI.screen = screen

local function mmss(sec)
	sec = math.max(0, math.floor(sec))
	return ("%02d:%02d"):format(sec // 60, sec % 60)
end
SceneUI.mmss = mmss

-- 화면을 띄우고 버튼(또는 Enter, escValue가 있으면 Esc) 중 하나를 기다림. 누른 버튼 쿼리를 돌려줌
function SceneUI.present(s, buttons, escValue, timeout)
	s:show(0.25)
	local ev = Instance.new("BindableEvent")
	local made = {}
	for _, q in ipairs(buttons) do
		table.insert(made, s:button(q, function()
			ev:Fire(q)
		end))
	end
	-- 결과 카드가 떠 있는 동안 Esc가 일시정지를 열지 않게 막음
	local pop = EscStack.push(function()
		if escValue ~= nil then
			ev:Fire(escValue)
		end
	end)
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			ev:Fire(buttons[1])
		end
	end)
	if timeout then
		task.delay(timeout, function()
			ev:Fire(buttons[1] or "timeout")
		end)
	end
	local res = ev.Event:Wait()
	keyConn:Disconnect()
	pop()
	for _, b in ipairs(made) do
		if b then
			b:Destroy()
		end
	end
	ev:Destroy()
	s:hide()
	return res
end

-- 알약 모양 배지를 다시 칠함 (그림의 예시 색 대신)
local function badge(s, rect, label, text, kind)
	local c = BADGE[kind] or BADGE.plain
	local f = s:cover(rect, c[1], rect[4] / 2)
	f.Name = "Badge"
	if label then
		label.Text = text
		label.TextColor3 = Color3.fromHex(c[2])
		label.Visible = true
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Position = UDim2.fromOffset(rect[1], label.Position.Y.Offset)
		label.Size = UDim2.fromOffset(rect[3], label.Size.Y.Offset)
	end
	return f
end

---------------------------------------------------------------- S01 아침 노트
function SceneUI.morningNote()
	local s = screen("s01_note", { displayOrder = 8 })
	local milk = State.item("milk")
	local need = Config.Craft.MilkNeeded
	s:setText("Meta", ("%d / %d개"):format(milk, need), 1)
	s:setText("28", tostring(milk))
	s:setText("/ 30개", ("/ %d개"):format(need))
	-- 우유팩을 다 모으면 '우유팩 모으기' 체크 칸에 ✓ 표시
	if not s._milkCheck then
		local item = s:rectsNamed("dx/ChecklistItem")[1]
		if item then
			local box = s:cover({ item[1] + 24, item[2] + 31, 37, 37 }, "5E9468", 8, "3F5E3A")
			FigmaScreen.newInstance("TextLabel", {
				BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "✓", TextScaled = true,
				Font = Enum.Font.GothamBold, TextColor3 = Color3.new(1, 1, 1), ZIndex = 3,
			}, box)
			s._milkCheck = box
		end
	end
	if s._milkCheck then
		s._milkCheck.Visible = milk >= need
	end
	SceneUI.present(s, { "Btn · 닫기 (Esc)" }, "Btn · 닫기 (Esc)")
end

---------------------------------------------------------------- S02 식사 결과
function SceneUI.mealResult(win, before, after)
	local s = screen("s02_result", { displayOrder = 8 })
	s:setText("단독 1등!", win and "단독 1등!" or "아쉬워요!")
	s:setText("엠마가 가장 먼저 다 먹었어요", win and "엠마가 가장 먼저 다 먹었어요" or "다른 아이가 먼저 다 먹었어요")
	s:setText("우유팩 · 빨대 2세트 획득", ("우유팩 · 빨대 %d세트 획득"):format(after - before))
	s:setText("28", tostring(before))
	s:setText("30", tostring(after))
	s:setText("모은 우유팩 30 / 30개", ("모은 우유팩 %d / %d개"):format(after, Config.Craft.MilkNeeded))
	SceneUI.present(s, { "Btn · 확인" })
end

---------------------------------------------------------------- S03 시험 결과
-- r = { score, correct, total, unanswered, submitted, intBefore, intAfter }
function SceneUI.examResult(r)
	local s = screen("s03_result", { displayOrder = 8 })
	if not SceneUI._examFill then
		s:cover({ 776, 738, 330, 10 }, "EADFC8", 5)
		SceneUI._examFill = s:fill({ 776, 738, 330, 10 }, GREEN, nil, 5)
	end
	s:setText("82", tostring(r.score))
	s:setText("값", ("%d / %d"):format(r.correct, r.total), 1)
	s:setText("값", tostring(r.unanswered), 2)
	s:setText("값", r.submitted and "제출 완료" or "시간 종료", 3)
	local lv0 = math.clamp(math.floor(r.intBefore / 20) + 1, 1, 5)
	local lv1 = math.clamp(math.floor(r.intAfter / 20) + 1, 1, 5)
	s:setText("Level", lv0 == lv1 and ("Lv. %d"):format(lv1) or ("Lv. %d → Lv. %d"):format(lv0, lv1))
	s:setText("UP!", lv1 > lv0 and "UP!" or "유지")
	SceneUI._examFill.set(r.intAfter / 100, 0.6)
	SceneUI.present(s, { "Btn · 확인" })
end

---------------------------------------------------------------- S04 술래잡기 참여 선택 (1~4)
function SceneUI.tagChoice()
	local s = screen("s04_join", { displayOrder = 8 })
	local cards = { "Choice 1", "Choice 2", "Choice 3", "Choice 5" }
	if not s._unhover then
		-- 그림에는 2번 선택지가 '마우스 올림' 상태로 구워져 있어서 1번 칸 그림으로 덮음
		s._unhover = s:patch(s:rect("Choice 2"), 0, -80)
	end
	local hl = s:cover({ 0, 0, 0, 0 }, "FDF0D6", 8, ORANGE)
	hl.BackgroundTransparency = 0.45
	hl.Visible = false
	local bar = s:cover({ 15, 19, 4, 30 }, ORANGE, 2)
	bar.Parent = hl
	bar.Position = UDim2.fromOffset(15, 19)
	local function highlight(i)
		local r = s:rect(cards[i])
		hl.Position = UDim2.fromOffset(r[1], r[2])
		hl.Size = UDim2.fromOffset(r[3], r[4])
		hl.Visible = true
	end
	local picked = 1
	highlight(picked)
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= 4 then
			picked = n
			highlight(n)
		end
	end)
	local hovers = {}
	for i, c in ipairs(cards) do
		local r = s:rect(c)
		local b = FigmaScreen.newInstance("TextButton", {
			BackgroundTransparency = 1, Text = "", ZIndex = 6,
			Position = UDim2.fromOffset(r[1], r[2]), Size = UDim2.fromOffset(r[3], r[4]),
		}, s.canvas)
		b.MouseEnter:Connect(function()
			picked = i
			highlight(i)
		end)
		hovers[i] = b
	end
	s:show(0.25)
	local ev = Instance.new("BindableEvent")
	for i, b in ipairs(hovers) do
		b.Activated:Connect(function()
			ev:Fire(i)
		end)
	end
	local enter = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			ev:Fire(picked)
		end
	end)
	local pop = EscStack.push(function() end)
	local choice = ev.Event:Wait()
	pop()
	keyConn:Disconnect()
	enter:Disconnect()
	for _, b in ipairs(hovers) do
		b:Destroy()
	end
	hl:Destroy()
	s:hide()
	return choice
end

---------------------------------------------------------------- S04 술래잡기 결과
function SceneUI.tagResult(choice, result)
	local s = screen("s04_result", { displayOrder = 8 })
	local titles = { finish = "끝까지 잡히지 않았어요!", caught = "술래에게 잡혔어요", rest = "벤치에서 쉬었어요" }
	s:setText("끝까지 잡히지 않았어요!", titles[result] or "")
	local labels = { "2인", "3~4인", "5~7인" }
	s:setText("값", ("%s · %d초 라운드"):format(labels[choice] or "", Config.Tag.RoundTime[choice] or 0), 1)
	s:setText("값", choice == 1 and "해당 없음 (2인)" or "없음", 2)
	local grow = (result == "finish" and choice ~= 1) or result == "caught"
	s:setText("값", grow and "적용됨" or "변화 없음", 3)
	-- 정렬 보정: 제목 가운데, 값은 오른쪽 끝(피그마 x 1286)에 맞춤
	local title = s:label("끝까지 잡히지 않았어요!")
	if title then
		title.Position = UDim2.fromOffset(560, title.Position.Y.Offset)
		title.Size = UDim2.fromOffset(800, title.Size.Y.Offset)
		title.TextXAlignment = Enum.TextXAlignment.Center
	end
	for i = 1, 3 do
		local v = s:label("값", i)
		if v then
			v.TextWrapped = false
			v.Position = UDim2.fromOffset(1286 - 420, v.Position.Y.Offset)
			v.Size = UDim2.fromOffset(420, v.Size.Y.Offset)
			v.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	SceneUI.present(s, { "Btn · 확인" })
end

---------------------------------------------------------------- S05 재료 모으기 HUD (오른쪽 위)
function SceneUI.collectHud()
	local s = cache.collect
	local api = {}
	if not s then
		s = FigmaScreen.new("s05_done", { name = "GF_FX_collect", displayOrder = 6, dim = false })
		s:only({ { 1636, 196, 240, 135 } }):hideExamples("29개면")
		s:clipArt(Config.UI.CollectClip or { 1626, 196, 255, 128 }) -- 예시 캡션·토스트가 같이 구워진 부분 잘라냄
		cache.collect = s
		local boxes = {}
		for i, y in ipairs({ 237, 263, 289 }) do
			boxes[i] = s:cover({ 1641, y, 18, 18 }, "E8DEC6", 4, "4A3B2C")
		end
		s.boxes = boxes
	end
	function api.update()
		local need = Config.Craft
		local b, m, sc = State.item("branch"), State.item("milk"), State.item("scissors") > 0
		s:setText("2 / 3", ("%d / %d"):format(b, need.BranchNeeded))
		s:setText("30 / 30", ("%d / %d"):format(m, need.MilkNeeded))
		s:setText("미완료", sc and "챙김" or "미완료")
		local done = { b >= need.BranchNeeded, m >= need.MilkNeeded, sc }
		-- 피그마 체크 글자는 줄 순서가 섞여 있어서 쓰지 않고, 상자마다 직접 ✓ 를 그림
		for _, l in ipairs({ s:label("Text", 1), s:label("✓"), s:label("Text", 2) }) do
			if l then
				l.Visible = false
			end
		end
		for i = 1, 3 do
			local box = s.boxes[i]
			box.BackgroundColor3 = Color3.fromHex(done[i] and "5E9468" or "E8DEC6")
			local mark = box:FindFirstChild("GF_Check")
			if not mark then
				mark = Instance.new("TextLabel")
				mark.Name = "GF_Check"
				mark.BackgroundTransparency = 1
				mark.Size = UDim2.fromScale(1, 1)
				mark.Font = Enum.Font.GothamBold
				mark.TextScaled = true
				mark.TextColor3 = Color3.new(1, 1, 1)
				mark.Text = "✓"
				mark.ZIndex = box.ZIndex + 1
				mark.Parent = box
			end
			mark.Visible = done[i]
		end
	end
	-- HUD가 1.5배라 D-day 카드와 겹침 → 패널 위쪽이 카드 밑(+12px)에 오도록 화면을 아래로 밂
	local function placeBelowDDay()
		local HUD = require(script.Parent.HUD)
		local c = s.canvas
		c.Position = UDim2.fromScale(0.5, 0.5)
		local sc = s.uiScale and s.uiScale.Scale or 1
		local panelTop = c.AbsolutePosition.Y + 196 * sc
		local want = HUD.ddayBottom() + 12
		if want > panelTop then
			c.Position = UDim2.new(0.5, 0, 0.5, want - panelTop)
		end
	end
	function api.show()
		api.update()
		require(script.Parent.HUD).suppressObjective(true) -- 같은 자리의 목표 패널과 겹치지 않게
		s:show()
		task.defer(placeBelowDDay)
		if not s._ddayConn then
			s._ddayConn = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				task.defer(placeBelowDDay)
			end)
		end
	end
	function api.hide()
		require(script.Parent.HUD).suppressObjective(false)
		s:hide()
	end
	return api
end

---------------------------------------------------------------- S05 보트 완성
function SceneUI.boatDone()
	local s = cache.boatDone
	if not s then
		s = FigmaScreen.new("s05_done", { name = "GF_FX_boatDone", displayOrder = 8 })
		s:only({ { 580, 150, 760, 705 } }):hideExamples()
		cache.boatDone = s
	end
	s:setText("차감 · 우유팩 30 · 빨대 · 나뭇가지 3", ("차감 · 우유팩 %d · 빨대 · 나뭇가지 %d"):format(Config.Craft.MilkNeeded, Config.Craft.BranchNeeded))
	SceneUI.present(s, { "Btn · 확인" })
end

---------------------------------------------------------------- S08 복귀 판정
function SceneUI.judge(late, elapsed)
	local key = late and "s08_late" or "s08_ontime"
	local s = cache[key]
	if not s then
		s = FigmaScreen.new(key, { displayOrder = 8 })
		s:only({ { 690, 345, 540, 310 }, { 860, 845, 200, 40 } }):hideExamples()
		cache[key] = s
	end
	local text = ("왕복 기록 %s  ·  %d초"):format(mmss(elapsed), math.floor(elapsed))
	s:setText(late and "왕복 기록 11:24 (예시)" or "왕복 기록 09:12 (예시)", text)
	if late then
		s:setText("마마의 의심도 ▲ (복귀 지연 1회 반영)", "마마의 의심도 ▲  (복귀 지연 1회 반영)")
	end
	SceneUI.present(s, { late and "JudgeCard · 지연 복귀" or "JudgeCard · 정시 복귀" }, nil, 4)
end

---------------------------------------------------------------- S09 소등
-- E(또는 클릭)를 누르면 닫힘
function SceneUI.lightsOut()
	local s = cache.lights
	if not s then
		s = FigmaScreen.new("s09_lights", { displayOrder = 8 })
		s:hideExamples("키 배치")
		s.objective = s:group({ 1515, 160, 380, 80 }) -- 새 목표 알림 (가위를 챙기면 나타남)
		cache.lights = s
	end
	s.objective.set(false)
	for _, l in ipairs(s.labels) do
		l.TextTransparency = 1
	end
	s:show()
	for _, l in ipairs(s.labels) do
		TweenService:Create(l, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
	end
	local ev = Instance.new("BindableEvent")
	local conn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
			ev:Fire()
		end
	end)
	local pop = EscStack.push(function() end)
	task.wait(0.8)
	ev.Event:Wait()
	conn:Disconnect()
	pop()
	s.objective.set(true)
	task.wait(1.2)
	s:hide()
end

---------------------------------------------------------------- S10 야간 HUD
function SceneUI.stealthHud()
	local s = cache.stealth
	if not s then
		s = FigmaScreen.new("s10_hud", { displayOrder = 6, dim = false })
		-- 오른쪽 위 마마 감지·발소리 패널 + 왼쪽 아래 상태 배지 + 가운데 아래 행동 게이지 + 키 안내
		s:only({ { 1700, 165, 181, 156 }, { 40, 847, 126, 43 }, { 1317, 1012, 579, 44 }, { 720, 800, 480, 100 } })
		s:hideExamples("키 배치")
		s.action = s:group({ 720, 800, 480, 100 })
		s.trackCover = s:cover({ 742, 864, 436, 12 }, "E8DEC6", 6) -- 그림 속 64% 예시 채움을 가림
		s.fill = s:fill({ 742, 864, 436, 12 }, ORANGE, nil, 6)
		s.segs = {}
		for i, x in ipairs({ 1752, 1791, 1830 }) do
			s.segs[i] = s:cover({ x, 230, 35, 6 }, "E8DEC6", 3)
		end
		s.bars = {}
		for i = 1, 5 do
			local r = s:rect("Bar" .. i)
			if r then
				s.bars[i] = s:cover(r, "E8DEC6", 2)
			end
		end
		s:anchorToCorners() -- 공통 HUD(1.5배, 모서리 기준)와 같은 배치
		cache.stealth = s
	end
	local api = {}
	local STAGE = { "평온", "경계", "수색", "발각 직전" }
	local OFF = Color3.fromHex("E8DEC6")
	function api.stage(n)
		s:setText("State", STAGE[n + 1] or "")
		for i = 1, 3 do
			s.segs[i].BackgroundColor3 = i <= n and (n >= 3 and RED or ORANGE) or OFF
		end
	end
	function api.move(mode, noiseLevel)
		local names = { Run = "달리기", Walk = "걷는 중", Crouch = "웅크리기", Idle = "멈춤", Hidden = "숨는 중" }
		cache.moveName = names[mode] or mode
		s:setText("Move", cache.moveName)
		s:setText("웅크리기", cache.moveName, 1)
		for i, bar in pairs(s.bars) do
			bar.BackgroundColor3 = i <= (noiseLevel or 0) and ((noiseLevel or 0) >= 4 and RED or Color3.fromHex("4a3b2c")) or OFF
		end
	end
	local holdId = 0
	function api.action(on, duration)
		holdId += 1
		s.action.set(on)
		s.trackCover.Visible = on
		s.fill.frame.Visible = on
		if on then
			s.fill.set(0)
			s.fill.set(1, duration)
		end
	end
	function api.show()
		api.action(false)
		api.stage(0)
		api.move("Idle", 0)
		require(script.Parent.HUD).suppressObjective(true) -- 피그마 S10엔 목표 패널 없이 감지·소음 패널만
		s:show()
	end
	function api.hide()
		require(script.Parent.HUD).suppressObjective(false)
		s:hide()
	end
	return api
end

-- 발각 알림 배너 (반납 뒤에 들켰을 때)
function SceneUI.spotted(duration)
	local s = cache.spotted
	if not s then
		s = FigmaScreen.new("s10_spotted", { displayOrder = 8, dim = false })
		-- 배너만 그림에서 잘라 쓰고, 나머지(감지·소음 패널, 상태 배지)는 잠입 HUD를 발각 상태로 보여 줌
		local t = s:label("마마에게 발각됐어요!")
		local tb = t and Vector2.new(t.Position.X.Offset, t.Position.Y.Offset) or Vector2.new(756, 167)
		local B = { tb.X - 90, tb.Y - 32, 920, 104 }
		s:clipArt(B)
		for _, it in ipairs(s.items) do
			local b = it.box
			local inter = b[1] < B[1] + B[3] and b[1] + b[3] > B[1] and b[2] < B[2] + B[4] and b[2] + b[4] > B[2]
			local cx, cy = b[1] + b[3] / 2, b[2] + b[4] / 2
			local inside = cx > B[1] and cx < B[1] + B[3] and cy > B[2] and cy < B[2] + B[4]
			local keep = it.inst:IsA("ImageLabel") and inter or inside
			it.cut = not keep
			it.inst.Visible = keep and it.base
		end
		-- 붉은 화면 테두리 느낌
		local tint = Instance.new("Frame")
		tint.Name = "RedTint"
		tint.BackgroundColor3 = Color3.fromHex("8E2B22")
		tint.BackgroundTransparency = 0.78
		tint.BorderSizePixel = 0
		tint.Size = UDim2.fromScale(1, 1)
		tint.ZIndex = 0
		tint.Parent = s.gui
		cache.spotted = s
	end
	local hud = SceneUI.stealthHud()
	hud.show()
	hud.stage(3)
	hud.move("Run", 5)
	s:show(0.2)
	task.wait(duration or 3)
	s:hide()
	hud.hide()
end

-- 현장 게임오버: "retry" / "pause"
function SceneUI.gameOver()
	local s = screen("s10_over", { displayOrder = 8 })
	while true do
		local r = SceneUI.present(s, { "Btn · 다시 시도 (Primary)", "Btn · 일시정지 메뉴 (Secondary)" })
		if r == "Btn · 다시 시도 (Primary)" then
			return "retry"
		end
		local Pause = require(script.Parent.Pause)
		Pause.open()
		while Pause.isOpen() do
			task.wait(0.1)
		end
	end
end

---------------------------------------------------------------- S11 하루 결과 노트
function SceneUI.dayResult()
	local s = cache.dayResult
	local r = State.results
	if not s then
		s = screen("s11_result", { displayOrder = 8 })
		s.cases = s:group({ 1030, 485, 670, 290 }, true) -- 오른쪽 '밤의 기록' 카드 배경은 남김
		cache.dayResult = s
	end
	s.cases.set(false)
	local subs = s:labelsMatching("82점 · 지력 반영 (예시)")
	local badges = s:rects("Badge1")
	local badgeLabels = {
		s:label("예시"), s:label("반납 완료", 1), s:label("반납 완료", 2), s:label("반납 완료", 3), s:label("발각됨", 1),
	}
	-- Badges/Badge1 글자 이름: 1 예시, 2~4 '반납 완료'(이름), 5 '발각됨'
	local choiceText = { "2인", "3~4인", "5~7인" }
	local tag = r.tag or "미참여"
	subs[1].Text = ("%s점 · S03 정기 시험 결과"):format(tostring(r.exam or "-"))
	subs[2].Text = r.tagChoice and ("%s 참여 · %s"):format(choiceText[r.tagChoice] or "", tag) or "탈출 준비를 먼저 했어요"
	subs[3].Text = ("책장 조사 · 쪽지 %d개 획득 · 모스부호 해독"):format(r.morse or 0)
	subs[4].Text = "복도 끝 공용 도구장 아래 칸"
	subs[5].Text = r.caught and (r.scissorsReturned and "반납을 마친 뒤 복도에서 발각 · 침실로 강제 복귀" or "반납 전에 발각") or "들키지 않고 침실로 돌아왔어요"
	for _, l in ipairs(subs) do
		l.Visible = true
	end
	local examKind = (r.exam or 0) >= 90 and "good" or (r.exam or 0) >= 70 and "plain" or "warn"
	badge(s, badges[1], badgeLabels[1], (r.exam or 0) >= 90 and "우수" or (r.exam or 0) >= 70 and "보통" or "아쉬움", examKind)
	badge(s, badges[2], badgeLabels[2], tag, (tag == "완주" and "good") or (tag == "잡힘" and "warn") or "plain")
	local late = r.returnTime == "지연"
	badge(s, badges[3], badgeLabels[3], late and "지연 복귀" or "정시 복귀", late and "warn" or "good")
	badge(s, badges[4], badgeLabels[4], r.scissorsReturned and "반납 완료" or "반납 실패", r.scissorsReturned and "good" or "bad")
	badge(s, badges[5], badgeLabels[5], r.caught and "발각됨" or "들키지 않음", r.caught and "bad" or "good")

	-- 오른쪽: 밤의 기록 카드
	local returned, caught = r.scissorsReturned, r.caught
	s:setText("동시 기록", (returned and caught) and "동시 기록" or "밤의 결과")
	s:setText("두 결과를 함께 표시해요", (returned and caught) and "두 결과를 함께 표시해요" or "S10 결과")
	badge(s, s:rect("Badge · 반납 완료"), s:label("반납 완료", 4), returned and "반납 완료" or "반납 실패", returned and "good" or "bad")
	badge(s, s:rect("Badge · 발각됨"), s:label("발각됨", 2), caught and "발각됨" or "들키지 않음", caught and "bad" or "good")
	local desc
	if returned and caught then
		desc = "가위를 도구장에 돌려놓은 뒤 마마에게 발각돼서, 반납 완료와 발각을 모두 노트에 남겼어요."
	elseif returned then
		desc = "마마에게 들키지 않고 가위를 도구장에 돌려놓았어요. 아무도 눈치채지 못했어요."
	else
		desc = "가위를 돌려놓지 못했어요. 내일 다시 기회를 찾아야 해요."
	end
	s:setText("가위를 도구장에 돌려놓은 뒤 마마에게 발각돼서, 반납 완료와 발각을 모두 노트에 남겼어요.", desc)
	badge(s, s:rect("Badge · 강제 복귀"), s:label("지연 복귀", 1), caught and "강제 복귀" or "정상 복귀", caught and "warn" or "good")
	SceneUI.present(s, { "Btn · 하루 마무리하기 (Primary)" })
end

function SceneUI.dayEnd()
	local s = screen("s11_end", { displayOrder = 8 })
	local r = SceneUI.present(s, { "Btn · 계속하기 (Primary)", "Btn · 타이틀로 (Secondary)" })
	return r
end

return SceneUI
