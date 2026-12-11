-- UI : 임시 UI (나중에 피그마 이미지로 교체). 글자는 모두 TextLabel.
-- 제공: 퀘스트 패널, 대화창·선택지, 안내 문구, 페이드, 타이머, 게이지, 수치 HUD, 노트, 모달 창

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)

local UI = {}
local FONT = Enum.Font.GothamMedium
local BG = Color3.fromRGB(40, 30, 24)
local PAPER = Color3.fromRGB(245, 236, 215)
local GOLD = Color3.fromRGB(214, 178, 110)

local gui = Instance.new("ScreenGui")
gui.Name = "GF_UI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
UI.gui = gui

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function corner(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
end

local function text(parent, props)
	local t = new("TextLabel", {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, parent)
	for k, v in pairs(props) do
		t[k] = v
	end
	return t
end
UI.text = text
UI.new = new
UI.corner = corner

function UI.button(parent, label, props)
	local b = new("TextButton", {
		BackgroundColor3 = GOLD,
		Font = FONT,
		Text = label,
		TextSize = 20,
		TextColor3 = BG,
		AutoButtonColor = true,
		Size = UDim2.fromOffset(160, 44),
	}, parent)
	corner(b, 8)
	for k, v in pairs(props or {}) do
		b[k] = v
	end
	return b
end

---------------------------------------------------------------- 퀘스트 패널
local quest = new("Frame", {
	Position = UDim2.fromOffset(20, 80), -- 왼쪽 위 로블록스 기본 버튼 아래로
	Size = UDim2.fromOffset(360, 60),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.15,
}, gui)
corner(quest, 10)
new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, quest)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, quest)
local questTitle = text(quest, { Size = UDim2.new(1, 0, 0, 28), TextSize = 24, TextColor3 = GOLD, Text = "", LayoutOrder = 0 })
local questLines = {}

-- UI.setQuest("탈출을 준비하자", { {id="note", text="노트 확인하기"}, ... })
function UI.setQuest(title, objectives)
	questTitle.Text = title
	for _, l in pairs(questLines) do
		l:Destroy()
	end
	questLines = {}
	for i, o in ipairs(objectives or {}) do
		local l = text(quest, { Size = UDim2.new(1, 0, 0, 24), Text = "☐ " .. o.text, LayoutOrder = i })
		l:SetAttribute("Label", o.text)
		questLines[o.id] = l
	end
	quest.Visible = title ~= ""
end

-- 목록은 그대로 두고 제목(현재 목표)만 바꾸기
function UI.setQuestTitle(title)
	questTitle.Text = title
	quest.Visible = title ~= ""
end

function UI.check(id, done)
	local l = questLines[id]
	if l then
		l.Text = (done == false and "☐ " or "☑ ") .. l:GetAttribute("Label")
		l.TextColor3 = done == false and Color3.new(1, 1, 1) or Color3.fromRGB(170, 170, 170)
	end
end

function UI.setObjectiveText(id, label)
	local l = questLines[id]
	if l then
		l:SetAttribute("Label", label)
		l.Text = string.sub(l.Text, 1, 4) .. label -- 체크 표시 유지
		l.Text = (l.Text:find("☑") and "☑ " or "☐ ") .. label
	end
end

---------------------------------------------------------------- 수치 HUD (오른쪽 위)
local hud = text(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -20, 0, 20),
	Size = UDim2.fromOffset(360, 28),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextStrokeTransparency = 0.5,
	TextSize = 18,
})
local function refreshHud()
	local s = State.stats
	hud.Text = ("지력 %d · 민첩성 %d · 의심도 %d   [N] 노트"):format(s.intellect, s.agility, s.suspicion)
end
State.Changed.Event:Connect(refreshHud)
refreshHud()

---------------------------------------------------------------- 타이머
local timerLabel = text(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -20, 0, 52),
	Size = UDim2.fromOffset(300, 36),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 28,
	TextStrokeTransparency = 0.4,
	Visible = false,
})
function UI.setTimer(seconds, prefix)
	if not seconds then
		timerLabel.Visible = false
		return
	end
	timerLabel.Visible = true
	local s = math.max(0, math.ceil(seconds))
	timerLabel.Text = ("%s%02d:%02d"):format(prefix or "", s // 60, s % 60)
	timerLabel.TextColor3 = s <= 60 and Color3.fromRGB(255, 110, 90) or Color3.new(1, 1, 1)
end

---------------------------------------------------------------- 게이지 (스태미나, 발각 위험도)
local bars = {}
local barHolder = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -230),
	Size = UDim2.fromOffset(320, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, gui)
new("UIListLayout", { Padding = UDim.new(0, 6) }, barHolder)

function UI.setBar(name, value, max, visible, color)
	local b = bars[name]
	if not b then
		local f = new("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = BG, BackgroundTransparency = 0.2 }, barHolder)
		corner(f, 6)
		local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color or GOLD }, f)
		corner(fill, 6)
		local lab = text(f, { Size = UDim2.fromScale(1, 1), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
		b = { frame = f, fill = fill, label = lab }
		bars[name] = b
	end
	b.frame.Visible = visible ~= false
	b.fill.Size = UDim2.fromScale(math.clamp(value / max, 0, 1), 1)
	if color then
		b.fill.BackgroundColor3 = color
	end
	b.label.Text = ("%s %d"):format(name, math.floor(value))
end

---------------------------------------------------------------- 안내 문구 / 페이드
local toast = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 90),
	Size = UDim2.fromOffset(700, 40),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 24,
	TextStrokeTransparency = 0.3,
	Visible = false,
})
local toastId = 0
function UI.toast(msg, duration)
	toastId += 1
	local my = toastId
	toast.Text = msg
	toast.Visible = true
	task.delay(duration or 2.5, function()
		if toastId == my then
			toast.Visible = false
		end
	end)
end

local fade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50 }, gui)
local fadeText = text(fade, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 40, TextTransparency = 1, ZIndex = 51 })
function UI.fade(toBlack, t, caption)
	fadeText.Text = caption or ""
	local goal = toBlack and 0 or 1
	TweenService:Create(fade, TweenInfo.new(t or 1), { BackgroundTransparency = goal }):Play()
	TweenService:Create(fadeText, TweenInfo.new(t or 1), { TextTransparency = goal }):Play()
	task.wait(t or 1)
end

---------------------------------------------------------------- 대화창
local dlg = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -30),
	Size = UDim2.fromOffset(900, 170),
	BackgroundColor3 = PAPER,
	Visible = false,
	ZIndex = 10,
}, gui)
corner(dlg, 12)
new("UIStroke", { Color = GOLD, Thickness = 3 }, dlg)
local nameTag = new("Frame", { Position = UDim2.fromOffset(30, -22), Size = UDim2.fromOffset(180, 40), BackgroundColor3 = BG, ZIndex = 11 }, dlg)
corner(nameTag, 8)
local nameLabel = text(nameTag, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, TextColor3 = PAPER, ZIndex = 12 })
local lineLabel = text(dlg, {
	Position = UDim2.fromOffset(40, 36),
	Size = UDim2.new(1, -80, 1, -60),
	TextColor3 = Color3.fromRGB(50, 40, 30),
	TextSize = 24,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 11,
})
local nextMark = text(dlg, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -10), Size = UDim2.fromOffset(30, 30), Text = "▼", TextColor3 = BG, ZIndex = 11 })

local advance = Instance.new("BindableEvent")
local waitingAdvance = false
UserInputService.InputBegan:Connect(function(input, gp)
	if not waitingAdvance then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
		advance:Fire()
	end
end)

-- 한 줄 표시. speaker가 ""이면 지문(이름표 숨김)
function UI.say(speaker, line)
	dlg.Visible = true
	nameTag.Visible = speaker ~= nil and speaker ~= ""
	nameLabel.Text = speaker or ""
	lineLabel.TextColor3 = (speaker == nil or speaker == "") and Color3.fromRGB(110, 95, 80) or Color3.fromRGB(50, 40, 30)
	lineLabel.Text = line
	lineLabel.MaxVisibleGraphemes = 0
	nextMark.Visible = false
	waitingAdvance = true
	-- 타자 효과 (누르면 즉시 전체 표시)
	local skipped = false
	local conn = advance.Event:Connect(function()
		skipped = true
	end)
	local n = utf8.len(line) or #line
	for i = 1, n do
		if skipped then
			break
		end
		lineLabel.MaxVisibleGraphemes = i
		task.wait(0.025)
	end
	conn:Disconnect()
	lineLabel.MaxVisibleGraphemes = -1
	nextMark.Visible = true
	task.wait(0.1)
	advance.Event:Wait()
	waitingAdvance = false
end

-- 여러 줄 재생: lines = { {"마마","..."}, {"","지문"} }
function UI.play(lines)
	for _, l in ipairs(lines) do
		UI.say(l[1], l[2])
	end
	dlg.Visible = false
end

function UI.hideDialogue()
	dlg.Visible = false
end

-- 선택지: 버튼 목록을 보여주고 고른 번호를 반환
function UI.choose(options, speaker, prompt)
	dlg.Visible = true
	nameTag.Visible = speaker ~= nil
	nameLabel.Text = speaker or ""
	lineLabel.Text = prompt or ""
	lineLabel.MaxVisibleGraphemes = -1
	nextMark.Visible = false
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -220),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 20,
	}, gui)
	new("UIListLayout", { Padding = UDim.new(0, 8) }, holder)
	local picked = Instance.new("BindableEvent")
	for i, opt in ipairs(options) do
		local b = UI.button(holder, ("%d. %s"):format(i, opt), { Size = UDim2.new(1, 0, 0, 48), ZIndex = 21, BackgroundColor3 = BG, TextColor3 = PAPER })
		b.MouseButton1Click:Connect(function()
			picked:Fire(i)
		end)
	end
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= #options then
			picked:Fire(n)
		end
	end)
	local i = picked.Event:Wait()
	keyConn:Disconnect()
	holder:Destroy()
	dlg.Visible = false
	return i
end

---------------------------------------------------------------- 모달 창 (미니게임·노트 공용)
function UI.modal(title, size)
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = size or UDim2.fromOffset(820, 560),
		BackgroundColor3 = PAPER,
		ZIndex = 30,
	}, gui)
	corner(f, 12)
	new("UIStroke", { Color = GOLD, Thickness = 3 }, f)
	text(f, { Position = UDim2.fromOffset(24, 12), Size = UDim2.new(1, -48, 0, 36), Text = title, TextSize = 28, TextColor3 = BG, ZIndex = 31 })
	local body = new("Frame", { Position = UDim2.fromOffset(24, 56), Size = UDim2.new(1, -48, 1, -72), BackgroundTransparency = 1, ZIndex = 31 }, f)
	return f, body
end

---------------------------------------------------------------- 노트 (N 키)
local noteOpen = nil
function UI.toggleNote()
	if noteOpen then
		noteOpen:Destroy()
		noteOpen = nil
		return
	end
	local f, body = UI.modal("EMMA'S NOTE", UDim2.fromOffset(720, 600))
	local sc = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -50),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		ZIndex = 32,
	}, body)
	new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, sc)
	-- 맨 위: 소지품 (인벤토리)
	do
		local it = State.items
		local inv = ("우유팩 %d · 빨대 %d · 나뭇가지 %d · 가위 %s · 보트 %s"):format(
			it.milk or 0, it.straw or 0, it.branch or 0, (it.scissors or 0) > 0 and "있음" or "없음", (it.boat or 0) > 0 and "완성" or "없음")
		local block = new("Frame", { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(235, 222, 195), LayoutOrder = 0, ZIndex = 32 }, sc)
		corner(block, 8)
		new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, block)
		new("UIListLayout", { Padding = UDim.new(0, 2) }, block)
		text(block, { Size = UDim2.new(1, 0, 0, 22), Text = "소지품", TextSize = 18, TextColor3 = Color3.fromRGB(140, 90, 40), ZIndex = 33 })
		text(block, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = inv, TextSize = 17, TextColor3 = Color3.fromRGB(50, 40, 30), ZIndex = 33 })
	end
	-- 최근 기록이 위로
	for i = #State.notes, 1, -1 do
		local n = State.notes[i]
		local block = new("Frame", { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = #State.notes - i + 1, ZIndex = 32 }, sc)
		new("UIListLayout", { Padding = UDim.new(0, 4) }, block)
		text(block, { Size = UDim2.new(1, 0, 0, 26), Text = n.title, TextSize = 22, TextColor3 = Color3.fromRGB(140, 90, 40), ZIndex = 33 })
		text(block, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = n.body, TextSize = 18, TextColor3 = Color3.fromRGB(50, 40, 30), ZIndex = 33 })
	end
	local close = UI.button(body, "닫기 (N)", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), ZIndex = 33 })
	close.MouseButton1Click:Connect(UI.toggleNote)
	noteOpen = f
	UI.NoteOpened:Fire()
end
UI.NoteOpened = Instance.new("BindableEvent")
function UI.isNoteOpen()
	return noteOpen ~= nil
end

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.KeyCode == Enum.KeyCode.N then
		UI.toggleNote()
	end
end)

return UI
