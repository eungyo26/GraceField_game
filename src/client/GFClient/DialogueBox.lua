-- DialogueBox : 피그마 'NPC 대화창 UI' (DLG-01 / DLG-02B) 구현.
-- 종이 박스(1400x248)는 PNG 3장(이미지 최대 1024px 제한 때문에 가로로 나눔), 대사·명판·선택지는 TextLabel/Frame.
-- 좌표는 피그마 1920x1080 기준, 화면 크기에 맞춰 UIScale.
--
--   DialogueBox.say("노먼", "대사")            -- 타자 효과, 클릭/E/Space로 넘김
--   DialogueBox.choose({"응", {text="(지력 부족) ...", disabled=true}}, "레이", "…너도 봤지?")
--   DialogueBox.setTense(true)                 -- 긴장 모드(회색 종이 + 밀랍 봉인)
--   DialogueBox.hide()

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local HUD = require(script.Parent.HUD)

local Dialogue = {} -- (대본 데이터는 Dialogue.lua)

local BS = "rbxasset://fonts/families/BuilderSans.json"
local W = Enum.FontWeight
-- Roblox 한글 대체 글꼴은 피그마(Noto Sans KR)보다 글자가 작게(약 70%) 그려져서, 피그마와 같은 크기로 보이게 키움
local KO = (Config.UI and Config.UI.KoreanTextBoost) or 1.35
local function ko(size)
	return math.floor(size * KO + 0.5)
end
local function c3(h)
	return Color3.fromHex(h)
end
local function A(key)
	return Config.asset("ui/dlg/" .. key)
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

---------------------------------------------------------------- 화면 (1920x1080 캔버스)
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("GF_Dialogue")
if old then
	old:Destroy()
end
local gui = new("ScreenGui", {
	Name = "GF_Dialogue",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 6,
	Enabled = false,
}, pg)
local canvas = new("Frame", {
	Name = "Canvas",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 1),
	Size = UDim2.fromOffset(1920, 1080),
}, gui)
local uiScale = new("UIScale", {}, canvas)
local function relayout()
	local v = gui.AbsoluteSize
	if v.X > 0 then
		uiScale.Scale = math.min(v.X / 1920, v.Y / 1080)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)

---------------------------------------------------------------- 대사 박스 (x260, y796, 1400x248)
local BOX_X, BOX_Y = 260, 796
local box = new("Frame", {
	Name = "DialogueBox",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(BOX_X, BOX_Y),
	Size = UDim2.fromOffset(1400, 248),
}, canvas)
-- 종이 이미지: 그림자·테이프 포함 1452x314, 박스 원점은 이미지의 (22,24)
local paper = {}
for i = 1, 3 do
	paper[i] = new("ImageLabel", {
		Name = "Paper" .. i,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-22 + (i - 1) * 484, -24),
		Size = UDim2.fromOffset(484, 314),
		ZIndex = 1,
	}, box)
end
local body = new("TextLabel", {
	Name = "Body",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	FontFace = Font.new(BS, W.Bold),
	TextSize = ko(31),
	LineHeight = 1.25,
	TextWrapped = true,
	RichText = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextColor3 = c3("2B2118"),
	Text = "",
	ZIndex = 3,
}, box)
new("UIPadding", {
	PaddingLeft = UDim.new(0, 72),
	PaddingRight = UDim.new(0, 72),
	PaddingTop = UDim.new(0, 36),
	PaddingBottom = UDim.new(0, 36),
}, body)
local nextMark = new("ImageLabel", {
	Name = "NextIndicator",
	BackgroundTransparency = 1,
	Image = A("dlg_next"),
	Position = UDim2.fromOffset(1300, 196),
	Size = UDim2.fromOffset(36, 36),
	Visible = false,
	ZIndex = 4,
}, box)
TweenService:Create(
	nextMark,
	TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = UDim2.fromOffset(1300, 200) }
):Play()

---------------------------------------------------------------- 명판 (박스 좌상단 모서리, 박스 왼쪽에서 56px, 위로 28px)
local SPEAKER = { -- 피그마 dlg/NamePlate 변형: 배경, 테두리, 글자
	Emma = { "E8913F", "C9752A", "FFFFFF" },
	Norman = { "DCEAF3", "9FBFD6", "2F4A5E" },
	Ray = { "2F3A57", "1F2840", "FFFFFF" },
	Isabella = { "5B4256", "43303F", "FFFFFF" },
	Child = { "6F9A7A", "557D60", "FFFFFF" },
}
local function speakerStyle(name)
	if name:find("^엠마") then
		return SPEAKER.Emma
	elseif name:find("^노먼") then
		return SPEAKER.Norman
	elseif name:find("^레이") or name:find("^레아") then
		return SPEAKER.Ray
	elseif name:find("^마마") or name:find("^이사벨라") then
		return SPEAKER.Isabella
	end
	return SPEAKER.Child
end
local plate = new("Frame", {
	Name = "NamePlate",
	Position = UDim2.fromOffset(56, -28),
	Size = UDim2.fromOffset(0, 51),
	AutomaticSize = Enum.AutomaticSize.X,
	ZIndex = 5,
}, box)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, plate)
local plateStroke = new("UIStroke", { Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plate)
new("UIPadding", { PaddingLeft = UDim.new(0, 25), PaddingRight = UDim.new(0, 26) }, plate)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, plate)
local dot = new("Frame", { Name = "Dot", Size = UDim2.fromOffset(9, 9), LayoutOrder = 1, ZIndex = 6 }, plate)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
local plateName = new("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(0, 32),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = Font.new(BS, W.Bold),
	TextSize = ko(27),
	LayoutOrder = 2,
	ZIndex = 6,
}, plate)

local tense = false -- 긴장 모드 (아래 '모드'에서 바꿈)
---------------------------------------------------------------- 캐릭터 입식 그림 (피그마 '대화 에셋')
-- 말하는 NPC는 밝게, 같은 대화에 나온 다른 NPC·엠마가 말할 때는 어둡게. 엠마(플레이어)는 그림 없음.
-- 처음 나온 NPC는 왼쪽, 두 번째는 오른쪽(선택지 패널이 오른쪽에 뜨므로). 대화가 끝나면 비움.
local PORTRAIT = { -- 이름 앞부분 → 그림 키, 원본 크기
	{ "^마마", "mama", 683, 969 },
	{ "^이사벨라", "mama", 683, 969 },
	{ "^노먼", "norman", 453, 880 },
	{ "^레오", "leo", 484, 925 },
	{ "^레이", "leo", 484, 925 },
	{ "^레아", "rea", 442, 904 },
	{ "^필", "phil", 428, 795 },
}
local P_SCALE = 0.78 -- 그림 크기 (원본 대비)
local P_SLOTS = { 470, 1450 } -- 그림 가운데 x
local DIM = Color3.fromRGB(120, 120, 120) -- 피그마 inactive 버전과 비슷한 어둡기
-- 바로 앞에서 말하지 않으면(멀리서 부르는 목소리 등) 그림을 안 띄움:
--   대본 줄에 far = true 를 넣거나, 맵에 그 NPC 모델이 있고 엠마와 NEAR_STUDS보다 멀면 숨김
local NEAR_STUDS = 45
local NPC_MODEL_NAMES = {
	mama = { "Mama", "마마", "Isabella", "이자벨라" },
	norman = { "Norman", "노먼" },
	leo = { "Leo", "레오" },
	rea = { "Rea", "Lea", "레아" },
	phil = { "Phil", "필" },
}
local function isFar(key)
	-- 2D 그림 NPC면: 화면에 보이면 가까움, 장면에 없으면(숨김) 멀리서 들리는 목소리
	local okN, Npc = pcall(require, script.Parent.NpcSprites)
	if okN and Npc.isShown then
		local shown = Npc.isShown(key)
		if shown ~= nil then
			return not shown
		end
	end
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local names = {}
	for _, n in ipairs(NPC_MODEL_NAMES[key] or {}) do
		names[n] = true
	end
	local nearest
	for _, m in ipairs(workspace:GetDescendants()) do
		if names[m.Name] and m:IsA("Model") and m ~= char then
			local d = (m:GetPivot().Position - hrp.Position).Magnitude
			if not nearest or d < nearest then
				nearest = d
			end
		end
	end
	return nearest ~= nil and nearest > NEAR_STUDS -- 모델이 없으면 앞에 있다고 봄
end
local portraitLayer = new("Frame", {
	Name = "Portraits",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 0, -- 대사 박스 뒤
}, canvas)
local cast = {} -- { key=, img=, slot= }
-- 그림이 떠 있는 동안 뒤 배경(3D 화면)을 흐리게. BlurEffect는 GUI는 안 흐림
local BLUR_SIZE = 14
local blur = workspace.CurrentCamera:FindFirstChild("GF_DialogueBlur") or new("BlurEffect", {
	Name = "GF_DialogueBlur",
	Size = 0,
	Enabled = false,
}, workspace.CurrentCamera)
local blurOn = false
local function setBlur(on)
	if blurOn == on then
		return
	end
	blurOn = on
	if on then
		blur.Enabled = true
	end
	local tw = TweenService:Create(blur, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = on and BLUR_SIZE or 0 })
	tw:Play()
	if not on then
		tw.Completed:Connect(function()
			if not blurOn then
				blur.Enabled = false
			end
		end)
	end
end
local function portraitFor(name)
	for _, p in ipairs(PORTRAIT) do
		if name:find(p[1]) then
			return p
		end
	end
end
local function clearCast()
	for _, c in ipairs(cast) do
		c.img:Destroy()
	end
	cast = {}
	setBlur(false)
end
local function updateCast(name, far)
	local p = portraitFor(name)
	if p and (far or isFar(p[2])) then
		p = nil -- 그림 없이 (다른 NPC 그림은 어둡게)
	end
	local active
	if p then
		for _, c in ipairs(cast) do
			if c.key == p[2] then
				active = c
			end
		end
		if not active then
			local slot = #cast + 1
			if slot > #P_SLOTS then -- 세 번째 NPC: 가장 오래 말 안 한 쪽 자리를 바꿈
				table.sort(cast, function(a, b)
					return a.t < b.t
				end)
				slot = cast[1].slot
				cast[1].img:Destroy()
				table.remove(cast, 1)
			end
			local w, h = math.floor(p[3] * P_SCALE), math.floor(p[4] * P_SCALE)
			local img = new("ImageLabel", {
				Name = p[2],
				BackgroundTransparency = 1,
				Image = Config.asset("ui/portrait/" .. p[2]),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(P_SLOTS[slot], 1080 + 24),
				Size = UDim2.fromOffset(w, h),
				ImageTransparency = 1,
				ZIndex = 0,
			}, portraitLayer)
			TweenService:Create(img, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				ImageTransparency = 0,
				Position = UDim2.fromOffset(P_SLOTS[slot], 1080),
			}):Play()
			active = { key = p[2], img = img, slot = slot, t = 0, w = w, h = h }
			table.insert(cast, active)
		end
		active.t = os.clock()
	end
	-- 혼자 말할 땐 그림을 대사창 가운데 위에 크게, 둘이면 양옆
	local solo = #cast == 1
	for _, c in ipairs(cast) do
		local x = solo and 960 or P_SLOTS[c.slot]
		local k = solo and (Config.UI.PortraitSoloScale or 1.25) or 1
		TweenService:Create(c.img, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Position = UDim2.fromOffset(x, 1080),
			Size = UDim2.fromOffset(math.floor(c.w * k), math.floor(c.h * k)),
		}):Play()
	end
	for _, c in ipairs(cast) do
		local on = c == active
		-- 노먼은 긴장 모드에서 걱정하는 표정
		if c.key == "norman" then
			c.img.Image = Config.asset(tense and "ui/portrait/norman_worried" or "ui/portrait/norman")
		end
		TweenService:Create(c.img, TweenInfo.new(0.15), { ImageColor3 = on and Color3.new(1, 1, 1) or DIM }):Play()
		c.img.ZIndex = on and 1 or 0
	end
	setBlur(#cast > 0)
end

local function setSpeaker(name, far)
	name = name or ""
	updateCast(name, far)
	plate.Visible = name ~= ""
	if name == "" then
		return
	end
	local s = speakerStyle(name)
	plate.BackgroundColor3 = c3(s[1])
	plateStroke.Color = c3(s[2])
	dot.BackgroundColor3 = c3(s[3])
	plateName.TextColor3 = c3(s[3])
	plateName.Text = name
end

---------------------------------------------------------------- 모드 (일상 / 긴장)
local function applyMode()
	local key = tense and "dlg_box_tense_" or "dlg_box_normal_"
	for i = 1, 3 do
		paper[i].Image = A(key .. i)
	end
end
function Dialogue.setTense(on)
	tense = on and true or false
	applyMode()
end
applyMode()

---------------------------------------------------------------- 열기/닫기 (대화 중엔 퀵슬롯·스태미나 숨김)
local function open()
	if not gui.Enabled then
		relayout()
		gui.Enabled = true
		if HUD.setDialogueOpen then
			HUD.setDialogueOpen(true)
		end
	end
end
function Dialogue.hide()
	gui.Enabled = false
	clearCast()
	nextMark.Visible = false
	if HUD.setDialogueOpen then
		HUD.setDialogueOpen(false)
	end
end

---------------------------------------------------------------- 입력
local advance = Instance.new("BindableEvent")
local waiting = false
UserInputService.InputBegan:Connect(function(input)
	if not waiting then
		return
	end
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
		advance:Fire()
	end
end)

---------------------------------------------------------------- 대사
-- speaker가 ""/nil이면 지문(명판 없음, 글자 색 옅게)
-- far: 바로 앞에서 말하지 않음 (그림 안 띄움)
function Dialogue.say(speaker, line, far)
	open()
	setSpeaker(speaker, far)
	local narration = speaker == nil or speaker == ""
	body.TextColor3 = narration and c3("6E5F50") or c3(tense and "241A1F" or "2B2118")
	body.Text = line
	body.MaxVisibleGraphemes = 0
	nextMark.Visible = false
	waiting = true
	local skipped = false
	local conn = advance.Event:Connect(function()
		skipped = true
	end)
	local plain = body.ContentText
	local n = utf8.len(plain) or #plain
	local perChar = tense and 0.05 or 0.03
	local i = 0
	for _, code in utf8.codes(plain) do
		if skipped then
			break
		end
		i += 1
		body.MaxVisibleGraphemes = i
		task.wait((tense and code == 0x2026) and 0.25 or perChar) -- 긴장 모드: '…'에서 잠깐 멈춤
	end
	conn:Disconnect()
	body.MaxVisibleGraphemes = -1
	nextMark.Visible = true
	task.wait(0.1)
	advance.Event:Wait()
	nextMark.Visible = false
	waiting = false
	return n
end

function Dialogue.play(lines)
	for _, l in ipairs(lines) do
		Dialogue.say(l[1], l[2], l.far)
	end
	Dialogue.hide()
end

---------------------------------------------------------------- 선택지 (DLG-02B 반투명 패널, 박스 오른쪽 끝에 맞춰 박스 위 28px)
local BTN = { -- 상태별: 배경, 배경 불투명도, 테두리, 테두리 불투명도, 두께, 왼쪽 막대 색(없으면 숨김)
	Default = { "2B3D35", 0.80, "FFF8EA", 0.35, 1 },
	Hover = { "3E5549", 0.88, "E8913F", 1, 1.5, "E8913F" },
	Pressed = { "1F2D27", 0.92, "E8913F", 1, 1.5, "E8913F" },
	Selected = { "51704A", 0.85, "CFE3A6", 1, 1.8, "CFE3A6" },
	Disabled = { "2B3D35", 0.55, "FFF8EA", 0.18, 1 },
}
local function styleButton(b, state)
	local s = BTN[state]
	b.BackgroundColor3 = c3(s[1])
	b.BackgroundTransparency = 1 - s[2]
	b.UIStroke.Color = c3(s[3])
	b.UIStroke.Transparency = 1 - s[4]
	b.UIStroke.Thickness = s[5]
	b.HoverBar.Visible = s[6] ~= nil
	if s[6] then
		b.HoverBar.BackgroundColor3 = c3(s[6])
	end
	local fade = state == "Disabled" and 0.3 or 0
	b.Label.TextTransparency = fade
	b.Bullet.ImageTransparency = fade
end

-- options: 문자열 또는 { text=, disabled=true }. 고른 번호 반환.
function Dialogue.choose(options, speaker, prompt, title)
	open()
	setSpeaker(speaker)
	body.TextColor3 = c3(tense and "241A1F" or "2B2118")
	body.Text = prompt or ""
	body.MaxVisibleGraphemes = -1
	nextMark.Visible = false

	local panel = new("Frame", {
		Name = "ChoicePanel",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromOffset(BOX_X + 1400, BOX_Y - 28),
		Size = UDim2.fromOffset(506, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = c3("2B3D35"),
		BackgroundTransparency = 0.28,
		ZIndex = 10,
	}, canvas)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)
	new("UIStroke", { Color = c3("FFF8EA"), Transparency = 0.65, Thickness = 1 }, panel)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 23),
		PaddingRight = UDim.new(0, 23),
		PaddingTop = UDim.new(0, 27),
		PaddingBottom = UDim.new(0, 25),
	}, panel)
	new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 39),
		FontFace = Font.new(BS, W.Medium),
		TextSize = ko(27),
		TextColor3 = c3("F6C48F"),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title or "어떻게 대답할까?",
		LayoutOrder = 0,
		ZIndex = 11,
	}, panel)

	local picked = Instance.new("BindableEvent")
	local buttons = {}
	for i, opt in ipairs(options) do
		local text = type(opt) == "table" and opt.text or opt
		local disabled = type(opt) == "table" and opt.disabled or false
		local b = new("TextButton", {
			Name = "Choice" .. i,
			Text = "",
			AutoButtonColor = false,
			Active = not disabled,
			Size = UDim2.fromOffset(460, 68),
			LayoutOrder = i,
			ZIndex = 11,
		}, panel)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local bar = new("Frame", { Name = "HoverBar", Position = UDim2.fromOffset(15, 19), Size = UDim2.fromOffset(4, 30), ZIndex = 12 }, b)
		new("UICorner", { CornerRadius = UDim.new(0, 2) }, bar)
		new("ImageLabel", {
			Name = "Bullet",
			BackgroundTransparency = 1,
			Image = A("dlg_bullet"),
			Position = UDim2.fromOffset(31, 22),
			Size = UDim2.fromOffset(24, 24),
			ZIndex = 12,
		}, b)
		new("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(67, 0),
			Size = UDim2.new(1, -86, 1, 0),
			FontFace = Font.new(BS, W.Bold),
			TextSize = ko(22),
			TextColor3 = c3("FFFFFF"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = text,
			ZIndex = 12,
		}, b)
		local state = disabled and "Disabled" or "Default"
		styleButton(b, state)
		if not disabled then
			b.MouseEnter:Connect(function()
				styleButton(b, "Hover")
			end)
			b.MouseLeave:Connect(function()
				styleButton(b, "Default")
			end)
			b.MouseButton1Down:Connect(function()
				styleButton(b, "Pressed")
			end)
			b.Activated:Connect(function()
				picked:Fire(i)
			end)
		end
		buttons[i] = { button = b, disabled = disabled }
	end
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = input.KeyCode.Value - Enum.KeyCode.One.Value + 1
		if n >= 1 and n <= #options and not buttons[n].disabled then
			picked:Fire(n)
		end
	end)
	local i = picked.Event:Wait()
	keyConn:Disconnect()
	styleButton(buttons[i].button, "Selected")
	task.wait(0.2)
	panel:Destroy()
	Dialogue.hide()
	return i
end

relayout()
return Dialogue
