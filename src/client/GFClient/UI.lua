-- UI : 임시 UI (나중에 피그마 이미지로 교체). 글자는 모두 TextLabel.
-- 제공: 퀘스트 패널, 대화창·선택지, 안내 문구, 페이드, 타이머, 게이지, 수치 HUD, 노트, 모달 창

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local HUD = require(script.Parent.HUD) -- 피그마 공통 HUD (목표·스태미나·알림)

local UI = {}
local FONT = Enum.Font.GothamMedium
local BG = Color3.fromRGB(40, 30, 24)
local PAPER = Color3.fromRGB(245, 236, 215)
local GOLD = Color3.fromRGB(214, 178, 110)

local gui = Instance.new("ScreenGui")
gui.Name = "GF_UI"
gui.DisplayOrder = 10 -- 페이드·모달이 HUD·대화창 위로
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

---------------------------------------------------------------- 퀘스트 패널 → 피그마 HUD의 '현재 목표' 패널로 표시
UI.hud = HUD
local function stripGoal(t)
	return (tostring(t or ""):gsub("^%[목표%]%s*", ""))
end

-- 지금 퀘스트 상태 (정보창이 읽어 감)
UI.quest = { title = "", steps = {} }

-- UI.setQuest("[목표] 노트 확인하기", { {id="note", text="노트 확인하기"}, ... })
function UI.setQuest(title, objectives)
	UI.quest.title = stripGoal(title)
	UI.quest.steps = {}
	for i, o in ipairs(objectives or {}) do
		UI.quest.steps[i] = { id = o.id or i, text = o.text, done = o.done == true }
	end
	HUD.setObjective(stripGoal(title), objectives)
end

-- 목록은 그대로 두고 제목(현재 목표)만 바꾸기
function UI.setQuestTitle(title)
	UI.quest.title = stripGoal(title)
	HUD.setTitle(stripGoal(title))
end

local function stepOf(id)
	for _, st in ipairs(UI.quest.steps) do
		if st.id == id then
			return st
		end
	end
end

function UI.check(id, done)
	local st = stepOf(id)
	if st then
		st.done = done ~= false
	end
	HUD.check(id, done)
end

function UI.setObjectiveText(id, label)
	local st = stepOf(id)
	if st then
		st.text = label
	end
	HUD.setStepText(id, label)
end

-- (임시 수치 표시 제거: 피그마 HUD에 없음. 수치는 정보창 UI에서 표시 예정)

---------------------------------------------------------------- 타이머
local timerLabel = text(gui, { -- 임시 타이머 (상단 가운데, 피그마 타이머 HUD 적용 전까지)
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(300, 36),
	TextXAlignment = Enum.TextXAlignment.Center,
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
	if name == "스태미나" then -- 피그마 HUD의 스태미나 바 (항상 표시)
		HUD.setStamina(value, max)
		return
	end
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

---------------------------------------------------------------- 대화창 → 피그마 대화창(DialogueBox.lua)
local DialogueBox = require(script.Parent.DialogueBox)
UI.dialogue = DialogueBox

-- 한 줄 표시. speaker가 ""이면 지문(명판 숨김)
function UI.say(speaker, line)
	DialogueBox.say(speaker, line)
end

-- 여러 줄 재생: lines = { {"마마","..."}, {"","지문"} }
function UI.play(lines)
	DialogueBox.play(lines)
end

function UI.hideDialogue()
	DialogueBox.hide()
end

-- 선택지: 고른 번호 반환. 항목은 문자열 또는 {text=, disabled=true}
function UI.choose(options, speaker, prompt)
	return DialogueBox.choose(options, speaker, prompt)
end

-- 긴장 모드 (S10 등)
function UI.setTense(on)
	DialogueBox.setTense(on)
end

---------------------------------------------------------------- 인벤토리 → 피그마 인벤토리(Inventory.lua), I 키로 열기
UI.inventory = require(script.Parent.Inventory)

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
