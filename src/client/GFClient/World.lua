-- World : 맵에서 이름으로 파트를 찾는다. 없으면 스폰 근처에 임시 블록을 만들어
-- 맵이 덜 만들어져도 하루 흐름 전체를 테스트할 수 있게 한다.
--
-- 맵 구조 (Workspace)
--   GF/Points   : 상호작용·위치 파트 (이름 = ID, 예: S01_Note)
--   GF/Zones    : 투명 영역 파트 (예: Z_Dining). 속성 Camera="Cam_xxx"가 있으면 고정 카메라 구역
--   GF/Cameras  : 카메라 위치 파트 (파트 앞면(LookVector)이 보는 방향)
--   GF/BoatPath : 보트 경로 파트 B1, B2, ... (출발 강가 → 도서관 쪽)
--   GF/MamaPath : 마마 순찰 경로 파트 M1, M2, ...
--   GF/HideSpots: 숨을 수 있는 영역 파트 (웅크린 채 안에 있으면 시야 차단)
--   GF/NPC      : NPC 모델 (Norman, Mama, Don 등)

local Players = game:GetService("Players")

local World = {}
local root = workspace:FindFirstChild("GF")
local placeholderCount = 0

-- 배치 도구로 찍어서 붙여넣은 GF_Placed 폴더들을 GF 안으로 합친다 (이 클라이언트에서만)
-- StreamingEnabled 라서 멀리 있는 파트는 시작할 때 아직 없다 → 나중에 들어오는 것도 계속 합친다
-- (GF_Placed 를 ModelStreamingMode=Persistent 인 Model 로 두면 처음부터 다 들어온다)
local function mergePlaced()
	local Config = require(script.Parent.Config)
	local function getRoot()
		if not root then
			root = workspace:FindFirstChild("GF") or Instance.new("Folder")
			root.Name = "GF"
			root.Parent = workspace
		end
		return root
	end
	local function mergeItem(sub, item)
		local r = getRoot()
		local dest = r:FindFirstChild(sub.Name)
		if not dest then
			dest = Instance.new("Folder")
			dest.Name = sub.Name
			dest.Parent = r
		end
		local old = dest:FindFirstChild(item.Name)
		if old and old ~= item then
			old:Destroy()
		end
		if item:IsA("BasePart") and not Config.PlaceMode then
			item.Transparency = 1
		end
		item.Parent = dest
	end
	local function watchSub(sub)
		if not sub:IsA("Folder") then
			return
		end
		for _, item in ipairs(sub:GetChildren()) do
			mergeItem(sub, item)
		end
		sub.ChildAdded:Connect(function(item)
			task.defer(mergeItem, sub, item)
		end)
	end
	local function watchTop(top)
		if not ((top:IsA("Folder") or top:IsA("Model")) and top.Name:sub(1, 9) == "GF_Placed") then
			return
		end
		getRoot()
		for _, sub in ipairs(top:GetChildren()) do
			watchSub(sub)
		end
		top.ChildAdded:Connect(watchSub)
	end
	for _, top in ipairs(workspace:GetChildren()) do
		watchTop(top)
	end
	workspace.ChildAdded:Connect(watchTop)
end
mergePlaced()
	local Config = require(script.Parent.Config)
	for _, top in ipairs(workspace:GetChildren()) do
		if top:IsA("Folder") and top.Name:sub(1, 9) == "GF_Placed" then
			if not root then
				root = Instance.new("Folder")
				root.Name = "GF"
				root.Parent = workspace
			end
			for _, sub in ipairs(top:GetChildren()) do
				local dest = root:FindFirstChild(sub.Name)
				if not dest then
					dest = Instance.new("Folder")
					dest.Name = sub.Name
					dest.Parent = root
				end
				for _, item in ipairs(sub:GetChildren()) do
					local old = dest:FindFirstChild(item.Name)
					if old then
						old:Destroy()
					end
					if item:IsA("BasePart") and not Config.PlaceMode then
						item.Transparency = 1
					end
					item.Parent = dest
				end
			end
		end
	end
end
mergePlaced()

local function ensureFolder(name)
	if not root then
		root = Instance.new("Folder")
		root.Name = "GF"
		root.Parent = workspace
	end
	local f = root:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
	end
	return f
end

local function spawnOrigin()
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return spawn.Position
	end
	return Vector3.new(0, 3, 0)
end

local function label(part, text)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 40)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = true
	bb.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 0.4
	t.BackgroundColor3 = Color3.new(0, 0, 0)
	t.TextColor3 = Color3.new(1, 1, 0.6)
	t.TextScaled = true
	t.Text = "(임시) " .. text
	t.Parent = bb
end

local function makePlaceholder(folderName, name, isZone)
	placeholderCount += 1
	local i = placeholderCount
	local pos = spawnOrigin() + Vector3.new(((i - 1) % 6) * 10 + 12, 0, math.floor((i - 1) / 6) * 10 + 12)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Material = Enum.Material.Neon
	p.Color = isZone and Color3.fromRGB(80, 160, 255) or Color3.fromRGB(255, 200, 60)
	p.Transparency = isZone and 0.6 or 0.2
	p.Size = isZone and Vector3.new(8, 6, 8) or Vector3.new(2, 2, 2)
	p.Position = pos + Vector3.new(0, isZone and 0 or 1, 0)
	p.CanQuery = false
	p:SetAttribute("GF_Placeholder", true)
	p.Parent = ensureFolder(folderName)
	label(p, name)
	warn(("[World] %s/%s 이(가) 맵에 없어 임시 블록을 만들었습니다."):format(folderName, name))
	return p
end

function World.folder(name)
	return ensureFolder(name)
end

-- 상호작용 지점 (Points)
function World.point(name)
	local f = ensureFolder("Points")
	return f:FindFirstChild(name) or makePlaceholder("Points", name, false)
end

-- 있으면 반환, 없으면 nil (임시 블록 생성 안 함)
function World.find(folderName, name)
	return root and root:FindFirstChild(folderName) and root[folderName]:FindFirstChild(name)
end

-- 스트리밍으로 늦게 들어오는 지점을 잠깐 기다린다 (없으면 nil)
function World.waitFind(folderName, name, timeout)
	local t0 = os.clock()
	repeat
		local inst = World.find(folderName, name)
		if inst then
			return inst
		end
		task.wait(0.2)
	until os.clock() - t0 > (timeout or 5)
	return nil
end

function World.zone(name)
	local f = ensureFolder("Zones")
	return f:FindFirstChild(name) or makePlaceholder("Zones", name, true)
end

function World.position(inst)
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return inst.Position
end

function World.isInside(part, pos)
	local p = part.CFrame:PointToObjectSpace(pos)
	local s = part.Size / 2
	return math.abs(p.X) <= s.X and math.abs(p.Y) <= s.Y + 4 and math.abs(p.Z) <= s.Z
end

function World.root()
	local char = Players.LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

-- 캐릭터가 영역에 들어갈 때까지 대기
function World.waitZone(name)
	local z = World.zone(name)
	while true do
		local r = World.root()
		if r and World.isInside(z, r.Position) then
			return
		end
		task.wait(0.15)
	end
end

-- 순서대로 이름 붙은 경로 파트 (B1, B2 ...) 위치 목록
function World.path(folderName, prefix)
	local f = ensureFolder(folderName)
	local list = {}
	local i = 1
	while f:FindFirstChild(prefix .. i) do
		table.insert(list, f[prefix .. i].Position)
		i += 1
	end
	return list
end

-- NPC 모델 (없으면 기둥 모양 임시 블록)
function World.npc(name, displayName)
	local f = ensureFolder("NPC")
	local m = f:FindFirstChild(name)
	if m then
		return m
	end
	local model = Instance.new("Model")
	model.Name = name
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Anchored = true
	p.CanCollide = false
	p.Size = Vector3.new(2, 5, 2)
	p.Color = Color3.fromRGB(200, 60, 60)
	p.Position = spawnOrigin() + Vector3.new(-12, 2.5, -12)
	p.Parent = model
	model.PrimaryPart = p
	model:SetAttribute("GF_Placeholder", true)
	model.Parent = f
	label(p, displayName or name)
	warn("[World] NPC/" .. name .. " 이(가) 없어 임시 블록을 만들었습니다.")
	return model
end

function World.teleport(inst)
	local r = World.root()
	if r then
		r.CFrame = CFrame.new(World.position(inst) + Vector3.new(0, 3, 0))
	end
end

return World
