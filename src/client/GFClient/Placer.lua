-- Placer : 맵 배치 도구 (플레이 중 F2)
-- 엠마를 원하는 곳에 세우고 목록에서 항목을 클릭하면 그 자리에 등록된다.
-- 찍은 것은 Workspace/GF_Placed 에 실제 파트로 생긴다. 플레이 끄기 전에 Explorer에서 GF_Placed를 복사(Cmd+C)
-- → 플레이 종료 → Workspace에 붙여넣기(Cmd+V) → 저장. 게임 시작 시 World가 GF 안으로 합친다.

local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local World = require(script.Parent.World)
local UI = require(script.Parent.UI)

local Placer = {}

-- kind: point(작은 표시), door(문 크기), zone(방 크기 영역), cam(현재 카메라 시점), path(경로 점), hide(숨는 곳), npc(기존 모델 복제)
local ITEMS = {
	{ "Points", "S01_Start", "point", "아침 시작 위치 (엠마 침대 옆)" },
	{ "Points", "S01_Note", "point", "공동침실 엠마 침대 옆 노트" },
	{ "Points", "S01_Door", "door", "공동침실 문 (문 앞에서 문 쪽 보고)" },
	{ "Zones", "Z_Bedroom", "zone", "공동침실 영역 (방 가운데)" },
	{ "Points", "S05_Scissors", "point", "엠마 침대 밑 가위" },
	{ "Points", "S11_Bed", "point", "엠마 침대" },
	{ "Zones", "Z_Dining", "zone", "식당 영역" },
	{ "Points", "S02_Seat", "point", "식당 엠마 자리" },
	{ "Points", "S05_Milk", "point", "식당 우유팩" },
	{ "Cameras", "Cam_S02", "cam", "식탁 정면 뷰 (지금 카메라)" },
	{ "Zones", "Z_ExamRoom", "zone", "시험실 영역" },
	{ "Points", "S03_Seat", "point", "시험실 엠마 자리" },
	{ "Cameras", "Cam_S03", "cam", "시험 책상 정면 뷰" },
	{ "Zones", "Z_Garden", "zone", "정원 입구 영역" },
	{ "Points", "S04_Gather", "point", "정원 집결 지점" },
	{ "Points", "S04_Bench", "point", "정원 벤치" },
	{ "Points", "S05_Branch1", "point", "나뭇가지 1" },
	{ "Points", "S05_Branch2", "point", "나뭇가지 2" },
	{ "Points", "S05_Branch3", "point", "나뭇가지 3" },
	{ "Points", "S05_Norman", "point", "정원 노먼 위치" },
	{ "Points", "S05_Workbench", "point", "작업대" },
	{ "Cameras", "Cam_S05", "cam", "작업대 정면 뷰" },
	{ "Zones", "Z_Riverbank", "zone", "강가 영역" },
	{ "Points", "S06_Boat", "point", "강가 보트 타는 곳" },
	{ "Points", "S08_Landing", "point", "강가 내리는 곳 (돌아올 때)" },
	{ "Points", "S08_Norman", "point", "강가에서 기다리는 노먼" },
	{ "BoatPath", "B+", "path", "보트 경로 점 추가 (강가→도서관 순서)" },
	{ "Points", "S06_Landing", "point", "도서관 쪽 내리는 곳" },
	{ "Points", "S08_Boat", "point", "도서관 쪽 보트 타는 곳" },
	{ "Zones", "Z_Library", "zone", "도서관 영역" },
	{ "Points", "S07_Desk", "point", "사서 책상 (단서)" },
	{ "Points", "S07_Chart", "point", "도서 분류표 (단서)" },
	{ "Points", "S07_Loan", "point", "대출 기록 (단서)" },
	{ "Points", "S07_Memo", "point", "메모 (단서)" },
	{ "Zones", "Z_B300", "zone", "B300 서가 근처" },
	{ "Points", "S07_Shelf", "point", "B300 책장" },
	{ "Cameras", "Cam_S07", "cam", "책장 정면 뷰" },
	{ "Points", "S10_ToolCabinet", "point", "복도 끝 도구장" },
	{ "MamaPath", "M+", "path", "마마 순찰 경로 점 추가 (순서대로)" },
	{ "HideSpots", "H+", "hide", "숨는 곳 추가 (커튼·옷장 등)" },
	{ "Points", "Mama_S02", "point", "식당에서 마마가 설 자리 (S02)" },
	{ "Points", "Mama_S03", "point", "시험실 감독 마마 자리 (S03)" },
	{ "NPC", "Norman", "npc", "노먼 (기존 모델 복제)" },
	{ "NPC", "Mama", "npc", "마마 (기존 모델 복제)" },
	{ "NPC", "Don", "npc", "돈 (기존 모델 복제)" },
	{ "NPC", "Leo", "npc", "레오 (2D 스프라이트)" },
	{ "NPC", "Rea", "npc", "레아 (2D 스프라이트)" },
}

local SIZES = {
	point = Vector3.new(2, 2, 2),
	door = Vector3.new(6, 10, 1),
	zone = Vector3.new(30, 14, 30),
	cam = Vector3.new(1, 1, 1),
	path = Vector3.new(2, 2, 2),
	hide = Vector3.new(6, 8, 6),
}

local placed = {} -- 순서대로 { folder, name, kind, cf, size }
local placedByKey = {}
local counters = { BoatPath = 0, MamaPath = 0, HideSpots = 0 }
local prefixes = { BoatPath = "B", MamaPath = "M", HideSpots = "H" }

local function existing(folder, name)
	local f = workspace:FindFirstChild("GF") and workspace.GF:FindFirstChild(folder)
	local x = f and f:FindFirstChild(name)
	if x and not x:GetAttribute("GF_Placeholder") then
		return x
	end
	return nil
end

-- 기존 경로 점 개수부터 이어서 번호 매기기
for folder, prefix in pairs(prefixes) do
	local i = 1
	while existing(folder, prefix .. i) do
		i += 1
	end
	counters[folder] = i - 1
end

---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "GF_Placer"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -16, 0, 70)
panel.Size = UDim2.new(0, 380, 1, -90)
panel.BackgroundColor3 = Color3.fromRGB(25, 22, 20)
panel.BackgroundTransparency = 0.1
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 54)
title.Position = UDim2.fromOffset(10, 6)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.fromRGB(255, 220, 150)
title.TextWrapped = true
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextSize = 15
title.Font = Enum.Font.GothamMedium
title.Text = "배치 도구 (F2 닫기)\n엠마를 그 자리에 세우고 항목 클릭 = 등록"
title.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(10, 64)
list.Size = UDim2.new(1, -20, 1, -124)
list.BackgroundTransparency = 1
list.ScrollBarThickness = 6
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
local layout = Instance.new("UIListLayout", list)
layout.Padding = UDim.new(0, 4)

local makeBtn = Instance.new("TextButton")
makeBtn.AnchorPoint = Vector2.new(0, 1)
makeBtn.Position = UDim2.new(0, 10, 1, -10)
makeBtn.Size = UDim2.new(1, -20, 0, 44)
makeBtn.BackgroundColor3 = Color3.fromRGB(200, 150, 70)
makeBtn.TextColor3 = Color3.new(1, 1, 1)
makeBtn.TextSize = 18
makeBtn.Font = Enum.Font.GothamBold
makeBtn.Text = "저장하는 법 (0개)"
makeBtn.Parent = panel
Instance.new("UICorner", makeBtn).CornerRadius = UDim.new(0, 8)

local rows = {}

local function refreshRow(item, btn)
	local folder, name, kind, desc = item[1], item[2], item[3], item[4]
	local mark
	if kind == "path" or kind == "hide" then
		mark = ("[%d개]"):format(counters[folder])
	elseif placedByKey[folder .. "/" .. name] then
		mark = "✔ 새로"
	elseif existing(folder, name) then
		mark = "✔ 있음"
	else
		mark = "□"
	end
	btn.Text = ("%s  %s\n      %s"):format(mark, name, desc)
	btn.BackgroundColor3 = mark:sub(1, 3) == "✔" and Color3.fromRGB(50, 80, 50) or Color3.fromRGB(55, 48, 42)
end

local function refreshAll()
	for _, r in ipairs(rows) do
		refreshRow(r.item, r.btn)
	end
	makeBtn.Text = ("저장하는 법 (%d개 찍음)"):format(#placed)
end

local function footCFrame()
	local r = World.root()
	if not r then
		return nil
	end
	local hum = r.Parent:FindFirstChildOfClass("Humanoid")
	local footY = r.Position.Y - r.Size.Y / 2 - (hum and hum.HipHeight or 2)
	local look = r.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	local p = Vector3.new(r.Position.X, footY, r.Position.Z)
	return CFrame.lookAt(p, p + look)
end

local function add(item)
	local folder, name, kind = item[1], item[2], item[3]
	local base = footCFrame()
	if not base then
		return
	end
	local size = SIZES[kind]
	local cf
	if kind == "cam" then
		cf = workspace.CurrentCamera.CFrame
	elseif kind == "npc" then
		cf = base
	else
		cf = base * CFrame.new(0, size.Y / 2, 0)
	end
	if kind == "path" or kind == "hide" then
		counters[folder] += 1
		name = prefixes[folder] .. counters[folder]
	end
	local key = folder .. "/" .. name
	if placedByKey[key] then
		for i, p in ipairs(placed) do
			if p.key == key then
				table.remove(placed, i)
				break
			end
		end
	end
	local entry = { key = key, folder = folder, name = name, kind = kind, cf = cf, size = size }
	table.insert(placed, entry)
	placedByKey[key] = entry

	-- 실제 파트를 Workspace/GF_Placed 에 만든다 (플레이 끝나기 전에 Explorer에서 복사)
	local out = workspace:FindFirstChild("GF_Placed")
	if not out then
		out = Instance.new("Folder")
		out.Name = "GF_Placed"
		out.Parent = workspace
	end
	local sub = out:FindFirstChild(folder)
	if not sub then
		sub = Instance.new("Folder")
		sub.Name = folder
		sub.Parent = out
	end
	local old = sub:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if kind == "npc" then
		local src
		for _, d in ipairs(workspace:GetChildren()) do
			if d.Name == name and d:IsA("Model") then
				src = d
				break
			end
		end
		local m
		if src then
			src.Archivable = true
			m = src:Clone()
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
				elseif d:IsA("Script") or d:IsA("LocalScript") then
					d:Destroy()
				end
			end
			if not m.PrimaryPart then
				m.PrimaryPart = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart", true)
			end
			local _, sz = m:GetBoundingBox()
			m:PivotTo(cf * CFrame.new(0, sz.Y / 2, 0))
		else
			m = Instance.new("Model")
			local p = Instance.new("Part")
			p.Name = "Body"
			p.Anchored = true
			p.Size = Vector3.new(2, 5, 2)
			p.Color = Color3.fromRGB(200, 60, 60)
			p.CFrame = cf * CFrame.new(0, 2.5, 0)
			p.Parent = m
			m.PrimaryPart = p
		end
		m.Name = name
		m.Parent = sub
	else
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = kind == "door" -- 문은 닿음 감지 필요
		p.Material = Enum.Material.Neon
		p.Color = (kind == "zone" or kind == "hide") and Color3.fromRGB(80, 160, 255) or Color3.fromRGB(120, 255, 120)
		p.Transparency = (kind == "zone" or kind == "hide") and 0.8 or 0.3
		p.Size = size
		p.CFrame = cf
		p.Parent = sub
	end
	UI.toast("등록: " .. key)
	refreshAll()
end

for _, item in ipairs(ITEMS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 46)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextSize = 14
	b.Font = Enum.Font.Gotham
	b.AutoButtonColor = true
	b.Parent = list
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	Instance.new("UIPadding", b).PaddingLeft = UDim.new(0, 8)
	b.MouseButton1Click:Connect(function()
		add(item)
	end)
	table.insert(rows, { item = item, btn = b })
end
refreshAll()

---------------------------------------------------------------- 저장 안내
local codeFrame
makeBtn.MouseButton1Click:Connect(function()
	if codeFrame then
		codeFrame:Destroy()
	end
	codeFrame = Instance.new("TextLabel")
	codeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	codeFrame.Position = UDim2.fromScale(0.45, 0.5)
	codeFrame.Size = UDim2.fromOffset(560, 230)
	codeFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	codeFrame.TextColor3 = Color3.fromRGB(255, 230, 170)
	codeFrame.TextWrapped = true
	codeFrame.TextSize = 17
	codeFrame.Font = Enum.Font.GothamMedium
	codeFrame.Text = "저장하는 법 (플레이 끄기 전에!)\n\n1. 오른쪽 Explorer → Workspace → GF_Placed 폴더 클릭\n2. Cmd+C (복사)\n3. 플레이 종료\n4. Explorer에서 Workspace 클릭 → Cmd+V (붙여넣기)\n5. Cmd+S 로 저장\n\n(F2로 닫기)"
	codeFrame.Parent = gui
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if input.KeyCode == Enum.KeyCode.F2 then
		gui.Enabled = not gui.Enabled
		if not gui.Enabled and codeFrame then
			codeFrame:Destroy()
			codeFrame = nil
		end
		refreshAll()
	end
end)

function Placer.open()
	gui.Enabled = true
	refreshAll()
end

return Placer
