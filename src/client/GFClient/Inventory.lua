-- Inventory : 피그마 '인벤토리 UI' (INV-01 / INV-02) 구현. I 키로 열고 Esc·I·닫기 버튼으로 닫는다.
-- 고정 그림(표지·종이·제목·라벨)은 PNG 12장(이미지 최대 1024px라 나눔), 바뀌는 글자·칸·버튼은 코드로 그림.
-- 좌표는 피그마 1920x1080 기준, 화면 크기에 맞춰 UIScale.
--
-- 지원: 카테고리 탭(전체/재료/도구/단서), 소지품 칸(2칸 아이템 포함), 꾹 눌러 상세 팝업,
--       끌어다 퀵슬롯 등록(HUD 퀵슬롯과 공유), 레시피·필요 재료·완성품 미리보기·조합 버튼 상태.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local HUD = require(script.Parent.HUD)

local Inventory = {}

local BS = "rbxasset://fonts/families/BuilderSans.json"
local W = Enum.FontWeight
local KO = (Config.UI and Config.UI.KoreanTextBoost) or 1.35
local function ko(size)
	return math.floor(size * KO + 0.5)
end
local function c3(h)
	return Color3.fromHex(h)
end
local function A(key)
	return Config.asset("ui/inv/" .. key)
end
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function img(parent, name, key, x, y, w, h, z)
	return new("ImageLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Image = key and A(key) or "",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		ZIndex = z or 2,
	}, parent)
end
local function txt(parent, name, text, x, y, w, h, size, weight, color, props)
	local t = new("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Text = text,
		FontFace = Font.new(BS, weight),
		TextSize = size,
		TextColor3 = c3(color),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		ZIndex = 4,
	}, parent)
	for k, v in pairs(props or {}) do
		t[k] = v
	end
	return t
end

---------------------------------------------------------------- 아이템 정의 (게임 State.items 키 기준)
local CAT = { all = "전체", material = "재료", tool = "도구", clue = "단서" }
local ITEMS = {
	{ key = "milk", name = "우유팩", icon = "item_milk", cat = "material", desc = "침대 밑에 모아 둔 빈 우유팩. 30개를 이어 붙이면 강을 건널 보트가 된다.", source = "식당 · 정원", use = "우유팩 보트 재료" },
	{ key = "straw", name = "빨대", icon = "item_straw", cat = "material", desc = "우유팩과 함께 모아 둔 빨대. 우유팩끼리 단단히 연결할 때 쓴다.", source = "식당", use = "우유팩 보트 재료" },
	{ key = "branch", name = "나뭇가지", icon = "item_twigs", cat = "material", span = 2, desc = "정원에서 주운 곧은 나뭇가지. 보트의 뼈대와 노가 된다.", source = "정원 · 숲", use = "우유팩 보트 재료" },
	{ key = "scissors", name = "가위", icon = "item_scissors", cat = "tool", desc = "도서관에서 빌린 가위. 반납 기한이 이틀 지났다. 우유팩을 자를 때 필요하다.", source = "도서관 (대출)", use = "보트 제작 도구 · 밤에 반납" },
	{ key = "boat", name = "우유팩 보트", icon = "item_boat", cat = "tool", desc = "우유팩 30개와 빨대, 나뭇가지로 만든 작은 보트. 강을 건너 도서관에 갈 수 있다.", source = "작업실 (제작)", use = "강 건너기" },
}
local BY_KEY = {}
for _, it in ipairs(ITEMS) do
	BY_KEY[it.key] = it
end

local function craftCfg()
	return Config.Craft or { MilkNeeded = 30, BranchNeeded = 3 }
end
local RECIPES = {
	{
		name = "우유팩 보트",
		icon = "item_boat",
		preview = "item_boat",
		desc = "모아 둔 우유팩으로 만드는 이동 수단. 강을 건너 도서관에 갈 때 쓴다. (가위 필요)",
		materials = function()
			local c = craftCfg()
			return {
				{ name = "우유팩 · 빨대 세트", icon = "item_milk", have = math.min(State.item("milk"), State.item("straw")), need = c.MilkNeeded },
				{ name = "나뭇가지", icon = "item_twigs", have = State.item("branch"), need = c.BranchNeeded },
			}
		end,
		ready = function()
			return State.item("scissors") > 0
		end,
		done = function()
			return State.item("boat") > 0
		end,
	},
	{ locked = true },
}

---------------------------------------------------------------- 화면
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("GF_Inventory")
if old then
	old:Destroy()
end
local gui = new("ScreenGui", {
	Name = "GF_Inventory",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 8,
	Enabled = false,
}, pg)
new("Frame", { -- 뒤 화면 어둡게 (#2B3D35, 투명도 0.58)
	Name = "Dim",
	BackgroundColor3 = c3("2B3D35"),
	BackgroundTransparency = 0.58,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Active = true,
}, gui)
local canvas = new("Frame", {
	Name = "Canvas",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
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

-- 배경 (표지·종이·고정 글자): 1728x1034, 화면 (162,22)부터 4x3 조각
do
	local colW = { 432, 432, 432, 432 }
	local rowH = { 345, 345, 344 }
	local y = 22
	for r = 1, 3 do
		local x = 162
		for c = 1, 4 do
			img(canvas, "Bg" .. r .. c, ("inv_bg_%d%d"):format(r, c), x, y, colW[c], rowH[r], 1)
			x += colW[c]
		end
		y += rowH[r]
	end
	img(canvas, "Shortcuts1", "inv_shortcuts_1", 1211.5, 1014, 320, 60, 1)
	img(canvas, "Shortcuts2", "inv_shortcuts_2", 1531.5, 1014, 320.5, 60, 1)
	-- 그림 속 'Esc' 키를 X로 덮어씀 (Esc는 로블록스 메뉴 키)
	local keyCover = new("Frame", {
		Name = "CloseKeyCover",
		BackgroundColor3 = c3("fffdf7"),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1531.5 + 139, 1014 + 25),
		Size = UDim2.fromOffset(25, 14),
		ZIndex = 2,
	}, canvas)
	txt(keyCover, "Key", "X", 0, 0, 25, 14, ko(18), W.Bold, "2b2118", { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
end

local BOOK_X, BOOK_Y = 196, 92
local LP = Vector2.new(224, 114) -- 왼쪽 페이지 원점
local RP = Vector2.new(1026, 114) -- 오른쪽 페이지 원점

local capacity = txt(canvas, "Capacity", "", LP.X + 553, LP.Y + 78, 160, 19, ko(16), W.Medium, "4a3d2f")

---------------------------------------------------------------- 카테고리 탭
local currentCat = "all"
local tabs = {}
local refresh -- 아래에서 정의
for i, k in ipairs({ "all", "material", "tool", "clue" }) do
	local b = new("ImageButton", {
		Name = "Tab_" .. k,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.fromOffset(200, 80),
		ZIndex = 3,
	}, canvas)
	b:SetAttribute("Y", BOOK_Y + 120 + (i - 1) * 72)
	b.Activated:Connect(function()
		currentCat = k
		refresh()
	end)
	tabs[k] = b
end
local function styleTabs()
	for k, b in pairs(tabs) do
		local sel = k == currentCat
		b.Image = A("tab_" .. k .. (sel and "_selected" or "_default"))
		b.Position = UDim2.fromOffset(BOOK_X + (sel and -164 or -150) - 10, b:GetAttribute("Y") - 10)
	end
end

---------------------------------------------------------------- 소지품 칸 (6열 x 4줄, 마지막 줄 잠김)
local GRID = Vector2.new(LP.X + 48, LP.Y + 128)
local COLS, ROWS, OPEN_ROWS, STEP = 6, 4, 3, 114
local cellLayer = new("Frame", { Name = "Cells", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, canvas)
local itemLayer = new("Frame", { Name = "Items", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, canvas)
local function cellPos(i) -- 0부터
	local col, row = i % COLS, i // COLS
	return GRID.X + col * STEP, GRID.Y + row * STEP
end
for i = 0, COLS * ROWS - 1 do
	local x, y = cellPos(i)
	img(cellLayer, "Cell" .. i, (i // COLS) >= OPEN_ROWS and "slot_locked" or "slot_empty", x - 10, y - 10, 120, 120, 2)
end

---------------------------------------------------------------- 상세 팝업 (꾹 누름)
local popup = img(canvas, "DetailPopup", "inv_popup", 0, 0, 500, 370, 20)
popup.Visible = false
-- 팝업 그림 500x370: 본체는 (40,10)부터 440x331, 왼쪽은 꼬리 자리. 칩 배경·라벨·안내 문구는 그림에 포함
local popIcon = img(popup, "Icon", nil, 76, 44, 68, 68, 21)
local popCat = txt(popup, "Category", "", 168, 42, 44, 22, ko(13), W.Bold, "4f7a4c", { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 21 })
local popName = txt(popup, "Name", "", 168, 70, 284, 43, ko(30), W.Bold, "4a3a2c", { ZIndex = 21 })
local popDesc = txt(popup, "Desc", "", 68, 148, 384, 52, ko(16), W.Regular, "5a4a3a", { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21 })
local popSource = txt(popup, "Source", "", 164, 226, 270, 18, ko(15), W.Medium, "4a3a2c", { ZIndex = 21 })
local popUse = txt(popup, "Use", "", 164, 250, 270, 18, ko(15), W.Medium, "4a3a2c", { ZIndex = 21 })

local function showPopup(it, slotX, slotY, slotW)
	popIcon.Image = A(it.icon)
	if it.span then
		popIcon.Size = UDim2.fromOffset(68, 34)
		popIcon.Position = UDim2.fromOffset(76, 61)
	else
		popIcon.Size = UDim2.fromOffset(68, 68)
		popIcon.Position = UDim2.fromOffset(76, 44)
	end
	popCat.Text = CAT[it.cat]
	popName.Text = it.name
	popDesc.Text = it.desc
	popSource.Text = it.source
	popUse.Text = it.use
	-- 꼬리 끝(이미지 x20, y67)이 칸 오른쪽 가운데에 오도록, 화면 밖으로 나가지 않게
	local x = math.clamp(slotX + slotW + 4 - 20, 0, 1920 - 500)
	local y = math.clamp(slotY + 50 - 67, 0, 1080 - 370)
	popup.Position = UDim2.fromOffset(x, y)
	popup.Visible = true
end
local function hidePopup()
	popup.Visible = false
end

---------------------------------------------------------------- 퀵슬롯 (HUD와 공유)
local quick = { nil, nil, nil } -- 아이템 key
local quickCells = {}
for i = 1, 3 do
	local x, y = LP.X + 88 + (i - 1) * 174, LP.Y + 712
	local cell = img(canvas, "Quick" .. i, "slot_empty", x - 10, y - 10, 120, 120, 2)
	local icon = img(cell, "Icon", nil, 28, 26, 64, 64, 3)
	local count = txt(cell, "Count", "", 54, 76, 48, 32, 22, W.Regular, "4a3a2c", { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
	quickCells[i] = { frame = cell, icon = icon, count = count, x = x, y = y }
end
local function refreshQuick()
	for i = 1, 3 do
		local key = quick[i]
		local it = key and BY_KEY[key]
		local n = key and State.item(key) or 0
		if it and n <= 0 then
			quick[i], it = nil, nil
		end
		local q = quickCells[i]
		q.frame.Image = A(it and "slot_filled" or "slot_empty")
		q.icon.Image = it and A(it.icon) or ""
		q.icon.Size = it and it.span and UDim2.fromOffset(64, 32) or UDim2.fromOffset(64, 64)
		q.icon.Position = it and it.span and UDim2.fromOffset(28, 42) or UDim2.fromOffset(28, 26)
		q.count.Text = it and ("×" .. n) or ""
	end
end
-- HUD 퀵슬롯에도 표시 (등록한 칸만 바꿈. 처음엔 피그마 샘플 그림 유지)
local function pushQuickToHud(i)
	local key = quick[i]
	if key and BY_KEY[key] then
		HUD.setSlotItem(i, A(BY_KEY[key].icon))
	end
end

---------------------------------------------------------------- 아이템 칸 (누르기·끌기)
local drag -- { it=, ghost=, start=Vector2 }
local function canvasPoint(screenPos)
	local s = uiScale.Scale
	local o = canvas.AbsolutePosition
	return (screenPos - o) / s
end

local function makeItemButton(it, n, x, y)
	local w = it.span and 212 or 100
	local b = new("ImageButton", {
		Name = it.key,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Image = A(it.span and "span2x1" or "slot_filled"),
		Position = UDim2.fromOffset(x - 10, y - 10),
		Size = UDim2.fromOffset(w + 20, 120),
		ZIndex = 3,
	}, itemLayer)
	if it.span then
		img(b, "Icon", it.icon, 52, 28, 128, 64, 4)
		txt(b, "Count", "×" .. n, 166, 76, 48, 32, 22, W.Regular, "4a3a2c", { TextXAlignment = Enum.TextXAlignment.Right })
	else
		img(b, "Icon", it.icon, 28, 26, 64, 64, 4)
		txt(b, "Count", "×" .. n, 54, 76, 48, 32, 22, W.Regular, "4a3a2c", { TextXAlignment = Enum.TextXAlignment.Right })
	end
	local hoverImg = it.span and "span2x1" or "slot_hover"
	b.MouseEnter:Connect(function()
		b.Image = A(hoverImg)
	end)
	b.MouseLeave:Connect(function()
		b.Image = A(it.span and "span2x1" or "slot_filled")
	end)
	-- 꾹 누르기(0.35초) = 상세, 누른 채 움직이면 끌기
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local start = Vector2.new(input.Position.X, input.Position.Y)
		local pressId = {}
		drag = { it = it, start = start, id = pressId, moved = false }
		task.delay(0.35, function()
			if drag and drag.id == pressId and not drag.moved then
				showPopup(it, x, y, w)
			end
		end)
	end)
	return b
end

UserInputService.InputChanged:Connect(function(input)
	if not drag or input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end
	local p = Vector2.new(input.Position.X, input.Position.Y)
	if not drag.moved and (p - drag.start).Magnitude > 8 then
		drag.moved = true
		hidePopup()
		drag.ghost = img(canvas, "DragGhost", drag.it.icon, 0, 0, drag.it.span and 96 or 64, drag.it.span and 48 or 64, 30)
		drag.ghost.AnchorPoint = Vector2.new(0.5, 0.5)
		drag.ghost.ImageTransparency = 0.15
	end
	if drag.ghost then
		local c = canvasPoint(p)
		drag.ghost.Position = UDim2.fromOffset(c.X, c.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if not drag or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	local d = drag
	drag = nil
	hidePopup()
	if d.ghost then
		local c = canvasPoint(Vector2.new(input.Position.X, input.Position.Y))
		for i, q in ipairs(quickCells) do
			if c.X >= q.x and c.X <= q.x + 100 and c.Y >= q.y and c.Y <= q.y + 100 then
				for j = 1, 3 do -- 같은 아이템이 다른 칸에 있으면 비움
					if quick[j] == d.it.key then
						quick[j] = nil
					end
				end
				quick[i] = d.it.key
				pushQuickToHud(i)
				refreshQuick()
				break
			end
		end
		d.ghost:Destroy()
	end
end)

---------------------------------------------------------------- 조합 페이지
local recipeLayer = new("Frame", { Name = "Recipes", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, canvas)
local preview = img(canvas, "Preview", nil, RP.X + 424, RP.Y + 168, 288, 198, 3)
preview.ScaleType = Enum.ScaleType.Fit
local resultName = txt(canvas, "ResultName", "", RP.X + 410, RP.Y + 466, 330, 41, ko(28), W.Bold, "4a3a2c")
local resultDesc = txt(canvas, "ResultDesc", "", RP.X + 410, RP.Y + 508, 316, 78, ko(16), W.Regular, "5a4a3a", { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.2 })
local materialLayer = new("Frame", { Name = "Materials", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, canvas)
local craftBtn = new("ImageButton", {
	Name = "CraftButton",
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Image = A("craft_disabled"),
	Position = UDim2.fromOffset(RP.X + 242 - 10, RP.Y + 656 - 10),
	Size = UDim2.fromOffset(340, 88),
	ZIndex = 3,
}, canvas)
local craftLabel = txt(craftBtn, "Label", "", 0, 10, 340, 64, ko(20), W.Bold, "8a7a66", { TextXAlignment = Enum.TextXAlignment.Center, Visible = false })

local selectedRecipe = 1
local craftEnabled = false
local function recipeState(r)
	if r.locked then
		return "locked"
	end
	local enough = r.ready()
	for _, m in ipairs(r.materials()) do
		if m.have < m.need then
			enough = false
		end
	end
	return enough and "ok" or "short"
end

local function drawRecipes()
	recipeLayer:ClearAllChildren()
	for i, r in ipairs(RECIPES) do
		local x, y = RP.X + 72, RP.Y + 180 + (i - 1) * 85
		local st = recipeState(r)
		local sel = i == selectedRecipe and not r.locked
		local key = r.locked and "recipe_locked" or (sel and "recipe_selected" or "recipe_default")
		local b = new("ImageButton", {
			Name = "Recipe" .. i,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Image = A(key),
			Position = UDim2.fromOffset(x - 10, y - 10),
			Size = UDim2.fromOffset(320, sel and 93 or 91),
			ZIndex = 3,
		}, recipeLayer)
		if not r.locked then
			img(b, "Icon", r.icon, 28, 26, 40, 40, 4).ScaleType = Enum.ScaleType.Fit
			local status = r.done() and "이미 만들었어요" or (st == "ok" and "만들 수 있어요" or "재료가 부족해요")
			txt(b, "Name", r.name, 84, 23, 220, 20, ko(17), W.Bold, "4a3a2c")
			txt(b, "Status", status, 84, 45, 220, 22, ko(16), W.Regular, st == "ok" and (sel and "5e8a5a" or "7a9a6e") or "a08a6b")
			b.MouseEnter:Connect(function()
				if not sel then
					b.Image = A("recipe_hover")
				end
			end)
			b.MouseLeave:Connect(function()
				b.Image = A(key)
			end)
			b.Activated:Connect(function()
				selectedRecipe = i
				refresh()
			end)
		else
			txt(b, "Name", "???", 84, 23, 220, 20, ko(17), W.Bold, "a8977e")
			txt(b, "Status", "아직 모르는 레시피", 84, 45, 220, 22, ko(16), W.Regular, "a8977e")
		end
	end
end

local function drawRecipeDetail()
	materialLayer:ClearAllChildren()
	local r = RECIPES[selectedRecipe]
	preview.Image = A(r.preview)
	resultName.Text = r.name
	resultDesc.Text = r.desc
	for i, m in ipairs(r.materials()) do
		local x, y = RP.X + 72, RP.Y + 482 + (i - 1) * 76
		local enough = m.have >= m.need
		local row = img(materialLayer, "Material" .. i, enough and "material_enough" or "material_short", x - 10, y - 10, 350, 91, 3)
		img(row, "Icon", m.icon, 24, 24, 44, 44, 4).ScaleType = Enum.ScaleType.Fit
		txt(row, "Name", m.name, 84, 36, 170, 20, ko(17), W.Medium, "4a3a2c")
		txt(row, "Amount", ("%d / %d"):format(math.min(m.have, 999), m.need), 220, 28, 105, 35, 24, W.Regular, enough and "5e8a5a" or "c0533f", { TextXAlignment = Enum.TextXAlignment.Right })
	end
	local st = recipeState(r)
	craftEnabled = st == "ok" and not r.done()
	craftBtn.Image = A(craftEnabled and "craft_default" or "craft_disabled")
	-- 비활성 그림에는 '조합하기'가 그려져 있음. 상황별 문구가 필요하면 그 위에 덮어 씀
	craftLabel.Visible = false
end

craftBtn.MouseEnter:Connect(function()
	if craftEnabled then
		craftBtn.Image = A("craft_hover")
	end
end)
craftBtn.MouseLeave:Connect(function()
	craftBtn.Image = A(craftEnabled and "craft_default" or "craft_disabled")
end)
craftBtn.MouseButton1Down:Connect(function()
	if craftEnabled then
		craftBtn.Image = A("craft_pressed")
	end
end)
craftBtn.Activated:Connect(function()
	if not craftEnabled then
		return
	end
	craftBtn.Image = A("craft_default")
	-- 실제 제작은 S05 작업대 미니게임에서 진행 (장면 흐름 유지)
	HUD.toast("objective", "작업실 작업대에서 보트를 조립할 수 있어요", 3)
end)

---------------------------------------------------------------- 갱신
function refresh()
	styleTabs()
	itemLayer:ClearAllChildren()
	hidePopup()
	local used = {}
	local count = 0
	local slot = 0
	local function nextFree(span)
		while slot < COLS * OPEN_ROWS do
			local col = slot % COLS
			if not used[slot] and (span == 1 or (col < COLS - 1 and not used[slot + 1])) then
				return slot
			end
			slot += 1
		end
		return nil
	end
	for _, it in ipairs(ITEMS) do
		local n = State.item(it.key)
		if n > 0 then
			count += it.span or 1
			if currentCat == "all" or currentCat == it.cat then
				local span = it.span or 1
				local s = nextFree(span)
				if s then
					for k = 0, span - 1 do
						used[s + k] = true
					end
					local x, y = cellPos(s)
					makeItemButton(it, n, x, y)
				end
			end
		end
	end
	capacity.Text = ("가방 %d / %d칸"):format(count, COLS * OPEN_ROWS)
	refreshQuick()
	drawRecipes()
	drawRecipeDetail()
end

---------------------------------------------------------------- 열기 / 닫기
local closeBtn = new("TextButton", { -- 닫기(X)는 배경 그림에 있음, 투명 버튼만 덮음
	Name = "Close",
	BackgroundTransparency = 1,
	Text = "",
	Position = UDim2.fromOffset(BOOK_X + 1630, BOOK_Y - 18),
	Size = UDim2.fromOffset(44, 44),
	ZIndex = 5,
}, canvas)
for i, name in ipairs({ "지도", "정보" }) do -- 상단 탭 → 기록장(Book.lua)의 지도·정보 화면
	local b = new("TextButton", {
		Name = "TopTab_" .. name,
		BackgroundTransparency = 1,
		Text = "",
		Position = UDim2.fromOffset(BOOK_X + 742 + (i - 1) * 186, BOOK_Y - 46),
		Size = UDim2.fromOffset(176, 64),
		ZIndex = 5,
	}, canvas)
	b.Activated:Connect(function()
		Inventory.close()
		require(script.Parent.Book).open(name)
	end)
end

local isOpen = false
local stateConn
local popEsc
function Inventory.isOpen()
	return isOpen
end
function Inventory.close()
	if not isOpen then
		return
	end
	isOpen = false
	gui.Enabled = false
	hidePopup()
	if popEsc then
		popEsc()
		popEsc = nil
	end
	if stateConn then
		stateConn:Disconnect()
		stateConn = nil
	end
	require(script.Parent.Movement).unlock()
end
function Inventory.open()
	if isOpen then
		return
	end
	local Movement = require(script.Parent.Movement)
	if Movement.isLocked() then -- 대화·미니게임 중에는 열지 않음
		return
	end
	isOpen = true
	Movement.lock()
	popEsc = require(script.Parent.EscStack).push(Inventory.close)
	relayout()
	refresh()
	gui.Enabled = true
	stateConn = State.Changed.Event:Connect(refresh)
end
function Inventory.toggle()
	if isOpen then
		Inventory.close()
	else
		Inventory.open()
	end
end
closeBtn.Activated:Connect(Inventory.close)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.I and not processed then
		Inventory.toggle()
	end
end)

---------------------------------------------------------------- 퀵슬롯 1·2·3 키
-- 칸에 아이템을 끌어다 놓았으면 그 아이템 안내, 비어 있으면 기본 그림대로:
-- 1 연필 = 노트, 2 책 = 기록장(정보), 3 랜턴 = 불 켜기/끄기
local lantern = nil
local function toggleLantern()
	local char = game:GetService("Players").LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	if lantern and lantern.Parent then
		lantern:Destroy()
		lantern = nil
		HUD.toast("item", "랜턴을 껐다", 1.5)
		return
	end
	lantern = Instance.new("PointLight")
	lantern.Name = "GF_Lantern"
	lantern.Color = Color3.fromRGB(255, 200, 130)
	lantern.Brightness = 2
	lantern.Range = 18
	lantern.Shadows = true
	lantern.Parent = hrp
	HUD.toast("item", "랜턴을 켰다", 1.5)
end

local SLOT_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
UserInputService.InputBegan:Connect(function(input, processed)
	local i = SLOT_KEYS[input.KeyCode]
	if not i or processed or UserInputService:GetFocusedTextBox() then
		return
	end
	-- 대화·선택지·미니게임·다른 창이 열려 있으면 숫자키는 그쪽 것
	local EscStack = require(script.Parent.EscStack)
	if EscStack.count() > 0 or require(script.Parent.Movement).isLocked() or Inventory.isOpen and Inventory.isOpen() then
		return
	end
	local key = quick[i]
	local it = key and BY_KEY[key]
	if it then
		HUD.toast("item", it.name .. " · " .. it.use, 2)
	elseif i == 1 then
		-- 아침 노트를 읽은 뒤엔 피그마 아침 노트(S01-01)를 다시 펼침, 그 전엔 간단 노트
		if State.flag("S01_NOTE_READ") then
			local Movement = require(script.Parent.Movement)
			task.spawn(function()
				Movement.lock()
				require(script.Parent.SceneUI).morningNote()
				Movement.unlock()
			end)
		else
			require(script.Parent.UI).toggleNote()
		end
	elseif i == 2 then
		local Book = require(script.Parent.Book)
		if Book.isOpen() then
			Book.close()
		else
			Book.open("정보")
		end
	elseif i == 3 then
		toggleLantern()
	end
end)

relayout()
return Inventory
