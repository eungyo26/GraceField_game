-- HUD : 피그마 '공통 HUD (SYS-01)' 디자인을 그대로 옮긴 화면 UI.
-- 이미지(패널·아이콘·고정 글자)는 assets/ui/hud/*.png, 바뀌는 글자는 TextLabel.
-- 배치·간격은 피그마 1920x1080 값 그대로, 크기는 Config.UI.HudScale 배(기본 1.5).
--
-- 사용 예
--   HUD.setScene("S01")                       -- 장면 코드, 시간대 칩, Day·시각
--   HUD.setObjective("식당으로 이동하기", {{id="a", text="노트 확인하기"}})
--   HUD.check("a", true) / HUD.setStepText("a", "새 문구")
--   HUD.setStamina(70, 100) / HUD.toast("objective"|"item"|"denied", "문구", 3)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)

local HUD = {}

local UIcfg = Config.UI or {}
local SCALE = UIcfg.HudScale or 1.5
local BS = "rbxasset://fonts/families/BuilderSans.json"
local SERIF = "rbxasset://fonts/families/Merriweather.json"
local W = Enum.FontWeight

local function A(key)
	return Config.asset("ui/hud/" .. key)
end
local function c3(h)
	return Color3.fromHex(h)
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function img(parent, name, key, x, y, w, h, props)
	local i = new("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Image = A(key),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
	}, parent)
	for k, v in pairs(props or {}) do
		i[k] = v
	end
	return i
end
-- 9-slice: 이미지는 2배로 뽑았으므로 SliceScale 0.5
local function slice(i, rect)
	i.ScaleType = Enum.ScaleType.Slice
	i.SliceCenter = rect
	i.SliceScale = 0.5
end
local function sq(px)
	return Rect.new(px, px, 96 - px, 96 - px)
end
local function txt(parent, name, text, x, y, w, h, size, weight, color, family)
	return new("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Text = text,
		FontFace = Font.new(family or BS, weight),
		TextSize = size,
		TextColor3 = c3(color),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
	}, parent)
end
local function frame(parent, name, w, h, props)
	local f = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromOffset(w, h) }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	return f
end
local function list(parent, padding, halign, valign)
	return new("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
	}, parent)
end

---------------------------------------------------------------- 화면
-- 중복 생성 방지 (스크립트 재실행 시 이전 HUD가 겹쳐 숫자가 두 번 그려지던 문제)
local old = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("GF_HUD")
if old then
	old:Destroy()
end
local gui = new("ScreenGui", {
	Name = "GF_HUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 5,
}, Players.LocalPlayer:WaitForChild("PlayerGui"))
HUD.gui = gui

-- 모서리 묶음: 여백은 피그마 화면 비율 그대로, 안의 요소는 SCALE 배
local corners = {}
local function corner(name, ax, ay, mx, my)
	local f = frame(gui, name, 0, 0, { AnchorPoint = Vector2.new(ax, ay), AutomaticSize = Enum.AutomaticSize.XY })
	f:SetAttribute("MX", mx)
	f:SetAttribute("MY", my)
	new("UIScale", { Name = "Scale" }, f)
	table.insert(corners, f)
	return f
end
local TL = corner("TopLeft", 0, 0, 24, 76)
local TR = corner("TopRight", 1, 0, -40, 28)
local BL = corner("BottomLeft", 0, 1, 40, -32)
local BR = corner("BottomRight", 1, 1, -40, -40)
local TC = corner("TopCenter", 0.5, 0, 0, 28)
list(TR, 0, Enum.HorizontalAlignment.Right)
list(BL, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
list(BR, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
list(TC, 10, Enum.HorizontalAlignment.Center)
-- 알림(경고·아이템)은 미니게임 화면보다 위에 보이도록 별도 화면에 둠
do
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local oldTop = pg:FindFirstChild("GF_HUDTop")
	if oldTop then
		oldTop:Destroy()
	end
	local top = new("ScreenGui", {
		Name = "GF_HUDTop",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20,
	}, pg)
	TC.Parent = top
	BR.Parent = top
end

local function relayout()
	local v = gui.AbsoluteSize
	if v.X == 0 then
		return
	end
	local base = math.min(v.X / 1920, v.Y / 1080)
	for _, f in ipairs(corners) do
		f.Position = UDim2.new(f.AnchorPoint.X, f:GetAttribute("MX") * base, f.AnchorPoint.Y, f:GetAttribute("MY") * base)
		f.Scale.Scale = base * SCALE
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)

---------------------------------------------------------------- 시간대·장소 칩 (좌상단)
local PILL_W = { morning = 59, forenoon = 59, noon = 46.5, afternoon = 58, evening = 56.5, night = 44.5 }
local PILL_H = { morning = 27.5, forenoon = 27.5, noon = 27.5, afternoon = 25.5, evening = 25.5, night = 25.5 }
local chip = img(TL, "TimePlaceChip", "chip_panel", 0, 0, 0, 40, { AutomaticSize = Enum.AutomaticSize.X })
slice(chip, sq(16))
local pill = img(chip, "Pill", "chip_pill_morning", 6, 6, PILL_W.morning, PILL_H.morning)
local place = txt(chip, "Place", "", 6 + PILL_W.morning + 10, 10, 0, 20, 17, W.Medium, "2e241c")
place.AutomaticSize = Enum.AutomaticSize.X
new("UIPadding", { PaddingRight = UDim.new(0, 15) }, chip)

---------------------------------------------------------------- D-day 카드 (우상단)
local ddayWrap = frame(TR, "DDayWrap", 195, 139, { LayoutOrder = 1 }) -- 카드 127 + 목표 패널까지 간격 12
-- 카드 본체 194.5x129.5 (테두리 포함), 그림은 그림자 여백(좌우 10, 위 5)까지 포함해 214.5x149.5
local dday = frame(ddayWrap, "DDay", 194.5, 129.5)
dday.Position = UDim2.fromOffset(0.5, 0)
img(dday, "Bg", "hud_dday_bg", -10, -5, 214.5, 149.5, { ZIndex = 0 })
local ddayText = txt(dday, "DDay", "D-12", 19, 30, 160, 55, 38, W.Bold, "2e241c", SERIF)
local dayTime = txt(dday, "DayTime", "", 51, 90, 140, 18, 15, W.Medium, "2e241c")

---------------------------------------------------------------- 현재 목표 패널
-- 피그마 표기 "팝업": 목표가 바뀌거나 체크될 때 나타났다가 OBJ_SHOW초 뒤 사라짐. Tab으로 다시 보기.
local OBJ_SHOW = 6
local objWrap = new("CanvasGroup", {
	Name = "ObjectiveWrap",
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(240, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 2,
	Visible = false,
	GroupTransparency = 1,
}, TR)
local obj = img(objWrap, "Objective", "obj_panel_default", 0, 0, 240, 0, { AutomaticSize = Enum.AutomaticSize.Y })
slice(obj, sq(24))
new("UIPadding", {
	PaddingTop = UDim.new(0, 14),
	PaddingBottom = UDim.new(0, 16),
	PaddingLeft = UDim.new(0, 16),
	PaddingRight = UDim.new(0, 16),
}, obj)
list(obj, 8)
local head = frame(obj, "Header", 208, 18, { LayoutOrder = 1 })
img(head, "Caption", "obj_header", 0, -1, 70, 20)
local badge = img(head, "UpdatedBadge", "obj_badge_updated", 76, -1, 35.5, 20.5, { Visible = false })
local sceneLabel = txt(head, "Scene", "", 148, 0, 60, 18, 12, W.Medium, "6e5b49")
sceneLabel.TextXAlignment = Enum.TextXAlignment.Right
local title = txt(obj, "Title", "", 0, 0, 208, 22, 18, W.Bold, "2e241c")
title.LayoutOrder = 2
title.TextWrapped = true
title.AutomaticSize = Enum.AutomaticSize.Y
local steps = frame(obj, "Steps", 208, 0, { LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.Y })
list(steps, 6)

local stepRows = {}
local popId = 0
local function hasObjective()
	return title.Text ~= "" or next(stepRows) ~= nil
end
local objSuppressed = false -- 장면 전용 패널(S05 재료 모으기 등)이 같은 자리를 쓰는 동안 목표 패널을 숨김
local function popObjective()
	if objSuppressed or not hasObjective() then
		objWrap.Visible = false
		return
	end
	popId += 1
	local my = popId
	objWrap.Visible = true
	TweenService:Create(objWrap, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
	if UIcfg.ObjectiveAlwaysOn ~= false then
		return -- 목표 패널은 계속 보이게 (사용자 요청)
	end
	task.delay(OBJ_SHOW, function()
		if popId ~= my then
			return
		end
		local tw = TweenService:Create(objWrap, TweenInfo.new(0.4), { GroupTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		if popId == my then
			objWrap.Visible = false
		end
	end)
end
HUD.popObjective = popObjective
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.Tab then
		popObjective()
	end
end)

local objGap = frame(TR, "Gap", 10, 10, { LayoutOrder = 3 })
local toastStack = frame(TR, "ToastStack", 0, 0, { LayoutOrder = 4, AutomaticSize = Enum.AutomaticSize.XY })
list(toastStack, 10, Enum.HorizontalAlignment.Right)

---------------------------------------------------------------- 퀵슬롯 + 스태미나 (좌하단)
local qs = frame(BL, "QuickSlots", 224, 88, { LayoutOrder = 1 })
local slotItems = {}
for i, d in ipairs({ { 0, 0, 88 }, { 98, 30, 58 }, { 166, 30, 58 } }) do
	local s = img(qs, "Slot" .. i, "hud_slot" .. i .. "_bg", d[1], d[2], d[3], d[3])
	slotItems[i] = img(s, "Item", "hud_slot" .. i .. "_item", 0, 0, d[3], d[3])
end
local stamina = frame(BL, "Stamina", 331, 44.5, { LayoutOrder = 2 })
img(stamina, "Bg", "hud_stamina_bg", -10, -5, 351, 64.5, { ZIndex = 0 })
local fill = new("Frame", {
	Name = "Fill",
	BackgroundColor3 = c3("6e9b63"),
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(104.5, 13),
	Size = UDim2.fromOffset(173, 11.5),
}, stamina)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)
local staminaValue = txt(stamina, "Value", "100", 287, 10, 30, 18, 14, W.Bold, "2e241c")

---------------------------------------------------------------- 알림 템플릿
local DECO_W = { objective = 106, item = 117, denied = 142 }
local function makeToast(kind, message)
	local t = img(nil, "Toast_" .. kind, "toast_" .. kind .. "_panel", 0, 0, 0, 56, { AutomaticSize = Enum.AutomaticSize.X })
	slice(t, sq(20))
	img(t, "Deco", "toast_" .. kind .. "_deco", 0, 0, DECO_W[kind], 56)
	local m = txt(t, "Message", message, 56, 27, 0, 19, 16, W.Bold, "2e241c")
	m.AutomaticSize = Enum.AutomaticSize.X
	new("UIPadding", { PaddingRight = UDim.new(0, 19) }, t)
	return t
end

---------------------------------------------------------------- API
local function timeKey(hour)
	if hour < 10 then
		return "morning", "아침"
	elseif hour < 12 then
		return "forenoon", "오전"
	elseif hour < 14 then
		return "noon", "낮"
	elseif hour < 17 then
		return "afternoon", "오후"
	elseif hour < 20 then
		return "evening", "저녁"
	end
	return "night", "밤"
end

function HUD.setPlace(key, placeName)
	pill.Image = A("chip_pill_" .. key)
	pill.Size = UDim2.fromOffset(PILL_W[key] or 57.5, PILL_H[key] or 27.5)
	place.Position = UDim2.fromOffset(6 + (PILL_W[key] or 57.5) + 10, 10)
	place.Text = placeName or ""
	HUD._placeKey = key
	HUD._syncPlaceAttr()
end

local KEY_LABEL = { morning = "아침", forenoon = "오전", noon = "낮", afternoon = "오후", evening = "저녁", night = "밤" }
function HUD._syncPlaceAttr()
	local t = KEY_LABEL[HUD._placeKey or ""]
	script.Parent:SetAttribute("GF_PlaceText", t and (place.Text ~= "" and (place.Text .. " · " .. t) or t) or place.Text)
end

function HUD.setDDay(n)
	ddayText.Text = "D-" .. tostring(n)
end

-- 흐르는 시계 (Atmosphere가 계속 부름): Day 시각·시간대 칩만 바꿈
local lastMinute = -1
function HUD.setHour(hour)
	local h = math.floor(hour)
	local m = math.floor((hour - h) * 60)
	if h * 60 + m == lastMinute then
		return
	end
	lastMinute = h * 60 + m
	local key, label = timeKey(hour)
	dayTime.Text = ("Day %d · %s %02d:%02d"):format(UIcfg.Day or 1, label, h % 24, m)
	if pill.Image ~= A("chip_pill_" .. key) then
		HUD.setPlace(key, place.Text)
	end
end

-- 장면 코드로 시간대 칩·Day 시각·목표 패널 장면 표시를 한 번에
function HUD.setScene(scene)
	sceneLabel.Text = scene or ""
	local hour = (Config.Clock or {})[scene]
	if hour then
		local key, label = timeKey(hour)
		local h = math.floor(hour)
		local m = math.floor((hour - h) * 60 + 0.5)
		dayTime.Text = ("Day %d · %s %02d:%02d"):format(UIcfg.Day or 1, label, h, m)
		HUD.setPlace(key, place.Text)
	end
	local p = (UIcfg.PlaceByScene or {})[scene]
	if p then
		place.Text = p
	end
	HUD._syncPlaceAttr()
end

local function styleStep(row, done)
	-- 미완료 칸은 피그마처럼 진한 테두리 네모 (뽑은 그림은 테두리가 흐려서 코드로 그림)
	row.Check.Image = done and A("obj_check_done") or ""
	row.Check.BackgroundTransparency = done and 1 or 0
	row.Check.UIStroke.Enabled = not done
	row.Text.TextColor3 = done and c3("3f5e3a") or c3("6e5b49")
	row.Text.FontFace = Font.new(BS, done and W.Regular or W.Medium)
end

local flashId = 0
local function flashUpdated()
	flashId += 1
	local my = flashId
	badge.Visible = true
	obj.Image = A("obj_panel_updated")
	task.delay(2, function()
		if flashId == my then
			badge.Visible = false
			obj.Image = A("obj_panel_default")
		end
	end)
end

-- 목표 제목 + 단계 목록 (단계: { {id=, text=, done=} })
function HUD.setObjective(titleText, stepList)
	title.Text = titleText or ""
	for _, r in pairs(stepRows) do
		r:Destroy()
	end
	stepRows = {}
	for i, s in ipairs(stepList or {}) do
		local row = frame(steps, "Step", 208, 18, { LayoutOrder = i })
		local chk = img(row, "Check", "obj_check_todo", 1, 1, 16, 16, { BackgroundColor3 = c3("fffdf7") })
		new("UICorner", { CornerRadius = UDim.new(0, 4) }, chk)
		new("UIStroke", { Color = c3("4a3b2c"), Thickness = 1.5 }, chk)
		local t = txt(row, "Text", s.text, 26, 0, 182, 18, 14, W.Medium, "6e5b49")
		t.TextTruncate = Enum.TextTruncate.AtEnd
		styleStep(row, s.done)
		stepRows[s.id or i] = row
	end
	flashUpdated()
	popObjective()
end

-- 단계는 그대로 두고 제목만 바꿈 (바뀌면 '갱신' 표시 + 목표 갱신 알림)
function HUD.setTitle(titleText)
	local changed = title.Text ~= titleText
	title.Text = titleText or ""
	if changed and title.Text ~= "" then
		flashUpdated()
		popObjective()
		HUD.toast("objective", title.Text, 3)
	end
end

function HUD.check(id, done)
	local row = stepRows[id]
	if row then
		styleStep(row, done ~= false)
		popObjective()
	end
end

function HUD.setStepText(id, text)
	local row = stepRows[id]
	if row then
		row.Text.Text = text
	end
end

function HUD.setStamina(value, max)
	max = max or 100
	local v = math.clamp(value / max, 0, 1)
	fill.Size = UDim2.fromOffset(173 * v, 11.5)
	fill.Visible = v > 0
	staminaValue.Text = tostring(math.floor(value + 0.5))
end

-- 인벤토리 아이콘(여백 없는 그림)으로 바꿀 때는 칸 안쪽 62% 크기로 가운데 맞춤
function HUD.setSlotItem(slot, image)
	local it = slotItems[slot]
	if it then
		it.Image = image or ""
		it.AnchorPoint = Vector2.new(0.5, 0.5)
		it.Position = UDim2.fromScale(0.5, 0.5)
		it.Size = UDim2.fromScale(0.62, 0.62)
		it.ScaleType = Enum.ScaleType.Fit
	end
end

-- kind: "objective"(목표 갱신, 우측 목표 아래) / "item"(아이템 획득, 우하단) / "denied"(출입 제한, 상단 중앙)
function HUD.toast(kind, message, duration)
	local stack = kind == "item" and BR or kind == "denied" and TC or toastStack
	if kind == "denied" then
		for _, c in ipairs(stack:GetChildren()) do
			if c:IsA("ImageLabel") then
				c:Destroy()
			end
		end
	end
	local t = makeToast(kind, message)
	t.LayoutOrder = -os.clock() * 1000 // 1
	t.Parent = stack
	local live = {}
	for _, c in ipairs(stack:GetChildren()) do
		if c:IsA("ImageLabel") then
			table.insert(live, c)
		end
	end
	if #live > 3 then
		table.sort(live, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		live[1]:Destroy()
	end
	task.delay(duration or 3, function()
		if not t.Parent then
			return
		end
		local info = TweenInfo.new(0.3)
		for _, d in ipairs(t:GetDescendants()) do
			if d:IsA("ImageLabel") then
				TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
			elseif d:IsA("TextLabel") then
				TweenService:Create(d, info, { TextTransparency = 1 }):Play()
			end
		end
		TweenService:Create(t, info, { ImageTransparency = 1 }):Play()
		task.wait(0.3)
		t:Destroy()
	end)
end

function HUD.suppressObjective(on)
	objSuppressed = on
	popId += 1 -- 진행 중인 팝업 취소
	if on then
		objWrap.Visible = false
		objWrap.GroupTransparency = 1
	end
	-- 알림(토스트)이 장면 패널 아래로 내려가게 자리 비워 둠
	objGap.Size = UDim2.fromOffset(10, on and (Config.UI.SceneHudGap or 150) or 10)
end

-- D-day 카드 아래쪽 끝(화면 픽셀). 다른 패널을 그 밑에 두려고 씀
function HUD.ddayBottom()
	return dday.AbsolutePosition.Y + dday.AbsoluteSize.Y
end

-- 대화창이 열려 있는 동안 퀵슬롯·스태미나 숨김 (피그마 대화창 구현 노트 9)
function HUD.setDialogueOpen(isOpen)
	BL.Visible = not isOpen
end

-- 자체 장소 칩·타이머가 있는 전체 화면(시험지 등)이 떠 있는 동안 HUD 전체를 숨김
function HUD.setHidden(hidden)
	gui.Enabled = not hidden
end

HUD.setDDay(UIcfg.DDay or 12)
HUD.setScene("S01")
relayout()

return HUD
