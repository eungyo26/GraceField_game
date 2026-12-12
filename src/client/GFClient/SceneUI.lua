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
	local left = need - milk
	s:setText("두 칸이 비어 있어요 · 아침 식사 때 더 받을 수 있어요",
		left > 0 and ("%d칸이 비어 있어요 · 아침 식사 때 더 받을 수 있어요"):format(left) or "다 모았어요!")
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
		SceneUI._examFill = s:fill({ 776, 693, 330, 10 }, GREEN, nil, 5)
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
	local cards = { "TagChoiceCard · 2인", "TagChoiceCard · 3~4인", "TagChoiceCard · 5~7인", "TagChoiceCard · 생략" }
	local hl = s:cover({ 0, 0, 0, 0 }, "FFFFFF", 14, ORANGE)
	hl.BackgroundTransparency = 1
	hl.Visible = false
	local function highlight(i)
		local r = s:rect(cards[i])
		hl.Position = UDim2.fromOffset(r[1], r[2])
		hl.Size = UDim2.fromOffset(r[3], r[4])
		hl.Visible = true
	end
	for i = 1, 4 do
		local times = Config.Tag.RoundTime[i]
		if times then
			s:setText("Time", ("%d초"):format(times), i)
		end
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
	SceneUI.present(s, { "Btn · 확인" })
end

---------------------------------------------------------------- S05 재료 모으기 HUD (오른쪽 위)
function SceneUI.collectHud()
	local s = cache.collect
	local api = {}
	if not s then
		s = FigmaScreen.new("s05_done", { name = "GF_FX_collect", displayOrder = 6, dim = false })
		s:only({ { 1636, 196, 240, 135 } }):hideExamples("29개면")
		s:clipArt(Config.UI.CollectClip or { 1636, 198, 240, 108 }) -- 예시 캡션·토스트가 같이 구워진 부분 잘라냄
		cache.collect = s
		local boxes = {}
		for i, y in ipairs({ 232, 256, 280 }) do
			boxes[i] = s:cover({ 1641, y, 19, 18 }, "2B3D34", 4, "D9CFBA")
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
			box.BackgroundColor3 = Color3.fromHex(done[i] and "5E9468" or "2B3D34")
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
	function api.show()
		api.update()
		require(script.Parent.HUD).suppressObjective(true) -- 같은 자리의 목표 패널과 겹치지 않게
		s:show()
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
	s:setText(late and "왕복 기록 11:24 · 684초 (예시)" or "왕복 기록 09:12 · 552초 (예시)", text)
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
		s.objective = s:group({ 1520, 160, 370, 60 })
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
		s:only({ { 1700, 165, 181, 146 }, { 40, 847, 126, 43 }, { 1317, 1012, 579, 44 }, { 720, 800, 480, 123 } })
		s:hideExamples("키 배치")
		s.action = s:group({ 720, 800, 480, 123 })
		s.segs = {}
		for i, x in ipairs({ 1753, 1792, 1831 }) do
			s.segs[i] = s:cover({ x, 225, 35, 5 }, "5D646B", 2)
		end
		s.bars = {}
		for i = 1, 5 do
			local r = s:rect("Bar" .. i)
			s.bars[i] = s:cover(r, "5D646B", 2)
		end
		s.fill = s:fill({ 742, 864, 436, 12 }, ORANGE, nil, 6)
		cache.stealth = s
	end
	local api = {}
	local STAGE = { "평온", "경계", "수색", "발각 직전" }
	function api.stage(n)
		s:setText("State", STAGE[n + 1] or "")
		for i = 1, 3 do
			local on = i <= n
			s.segs[i].BackgroundColor3 = on and (n >= 3 and RED or ORANGE) or Color3.fromHex("5D646B")
		end
	end
	function api.move(mode, noiseLevel)
		local names = { Run = "달리기", Walk = "걷는 중", Crouch = "웅크리기", Idle = "멈춤", Hidden = "숨는 중" }
		local n = names[mode] or mode
		s:setText("Move", n)
		s:setText("웅크리기", n, 1)
		for i = 1, 5 do
			s.bars[i].BackgroundColor3 = i <= noiseLevel and (noiseLevel >= 4 and RED or GREEN) or Color3.fromHex("5D646B")
		end
	end
	local holdId = 0
	function api.action(on, duration)
		holdId += 1
		s.action.set(on)
		s.fill.frame.Visible = on
		if on then
			s:setText("E 길게 누르기 · 진행 64% (임시값)", "E 길게 누르기")
			s.fill.set(0)
			s.fill.set(1, duration)
		end
	end
	function api.show()
		api.action(false)
		api.stage(0)
		api.move("Idle", 0)
		s:show()
	end
	function api.hide()
		s:hide()
	end
	return api
end

-- 발각 알림 배너 (반납 뒤에 들켰을 때)
function SceneUI.spotted(duration)
	local s = cache.spotted
	if not s then
		s = FigmaScreen.new("s10_spotted", { displayOrder = 8, dim = false })
		s:only({ { 680, 150, 580, 95 } }):hideExamples()
		cache.spotted = s
	end
	s:setText("Detail", "반납 완료 후 발각 · 두 결과가 모두 기록돼요")
	s:show(0.2)
	task.wait(duration or 3)
	s:hide()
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
		s.cases = s:group({ 1030, 485, 670, 290 })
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
