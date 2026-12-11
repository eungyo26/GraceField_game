-- Placer : 맵 배치 도구 (플레이 중 F2)
-- 엠마를 원하는 곳에 세우고 목록에서 항목을 클릭하면 그 자리에 등록된다.
-- 다 찍은 뒤 [코드 만들기] → 나온 코드를 복사 → 플레이 종료 → Studio 명령 모음(Command Bar)에 붙여넣고 Enter
-- → Workspace/GF 아래에 실제 파트가 만들어져 저장된다.

local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local World = require(script.Parent.World)
local UI = require(script.Parent.UI)

local Placer = {}

-- kind: point(작은 표시), door(문 크기), zone(방 크기 영역), cam(현재 카메라 시점), path(경로 점), hide(숨는 곳), npc(기존 모델 복제)
local ITEMS = {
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
	{ "NPC", "Norman", "npc", "노먼 (기존 모델 복제)" },
	{ "NPC", "Mama", "npc", "마마 (기존 모델 복제)" },
	{ "NPC", "Don", "npc", "돈 (기존 모델 복제)" },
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
makeBtn.Text = "코드 만들기 (0개)"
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
	makeBtn.Text = ("코드 만들기 (%d개)"):format(#placed)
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

	-- 화면에 미리보기 표시
	local prev = Instance.new("Part")
	prev.Name = "GF_PlacerPreview"
	prev.Anchored, prev.CanCollide, prev.CanQuery, prev.CanTouch = true, false, false, false
	prev.Material = Enum.Material.Neon
	prev.Color = kind == "zone" and Color3.fromRGB(80, 160, 255) or Color3.fromRGB(120, 255, 120)
	prev.Transparency = kind == "zone" and 0.8 or 0.3
	prev.Size = size or Vector3.new(2, 5, 2)
	prev.CFrame = cf
	prev.Parent = workspace.CurrentCamera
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

---------------------------------------------------------------- 코드 생성
local function fmtCF(cf)
	local c = { cf:GetComponents() }
	for i, v in ipairs(c) do
		c[i] = ("%.3f"):format(v)
	end
	return "CFrame.new(" .. table.concat(c, ",") .. ")"
end

local function fmtV3(v)
	return ("Vector3.new(%.2f,%.2f,%.2f)"):format(v.X, v.Y, v.Z)
end

local HEADER = [[local gf=workspace:FindFirstChild("GF") or Instance.new("Folder",workspace) gf.Name="GF" ]]
	.. [[local function F(n) local f=gf:FindFirstChild(n) or Instance.new("Folder",gf) f.Name=n return f end ]]
	.. [[local function P(fo,n,cf,s,t) local f=F(fo) local o=f:FindFirstChild(n) if o then o:Destroy() end local p=Instance.new("Part") p.Name=n p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=t==true p.Transparency=1 p.Size=s p.CFrame=cf p.Parent=f return p end ]]
	.. [[local function N(n,cf) local f=F("NPC") local o=f:FindFirstChild(n) if o then o:Destroy() end local src=nil for _,d in ipairs(workspace:GetChildren()) do if d.Name==n and d:IsA("Model") then src=d break end end local m if src then m=src:Clone() for _,d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored=true end if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end end if not m.PrimaryPart then m.PrimaryPart=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart",true) end local _,sz=m:GetBoundingBox() m:PivotTo(cf*CFrame.new(0,sz.Y/2,0)) else m=Instance.new("Model") local p=Instance.new("Part",m) p.Name="Body" p.Anchored=true p.Size=Vector3.new(2,5,2) p.CFrame=cf*CFrame.new(0,2.5,0) m.PrimaryPart=p end m.Name=n m.Parent=f end ]]

local function buildCode()
	local lines = { HEADER }
	for _, e in ipairs(placed) do
		if e.kind == "npc" then
			table.insert(lines, ('N("%s",%s)'):format(e.name, fmtCF(e.cf)))
		else
			-- 문은 닿음 감지(Touched)가 필요해서 CanTouch를 켠다
			local touch = e.kind == "door" and ",true" or ""
			table.insert(lines, ('P("%s","%s",%s,%s%s)'):format(e.folder, e.name, fmtCF(e.cf), fmtV3(e.size), touch))
		end
	end
	table.insert(lines, 'print("[GF] 배치 ' .. #placed .. '개 완료")')
	return table.concat(lines, " ")
end

local codeFrame
makeBtn.MouseButton1Click:Connect(function()
	if codeFrame then
		codeFrame:Destroy()
	end
	codeFrame = Instance.new("Frame")
	codeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	codeFrame.Position = UDim2.fromScale(0.45, 0.5)
	codeFrame.Size = UDim2.fromScale(0.5, 0.6)
	codeFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	codeFrame.Parent = gui
	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, -20, 0, 60)
	info.Position = UDim2.fromOffset(10, 6)
	info.BackgroundTransparency = 1
	info.TextColor3 = Color3.fromRGB(255, 220, 150)
	info.TextWrapped = true
	info.TextSize = 15
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.Text = "아래 글상자 클릭 → Cmd+A → Cmd+C 로 복사\n플레이 종료 후 View → Command Bar 에 붙여넣고 Enter (닫기: 이 창 밖 아무 데나 F2)"
	info.Parent = codeFrame
	local box = Instance.new("TextBox")
	box.Position = UDim2.fromOffset(10, 70)
	box.Size = UDim2.new(1, -20, 1, -80)
	box.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	box.TextColor3 = Color3.new(0.85, 1, 0.85)
	box.TextWrapped = true
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextSize = 12
	box.Font = Enum.Font.Code
	box.Text = buildCode()
	box.Parent = codeFrame
	print("[GF] 배치 코드:\n" .. box.Text)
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
