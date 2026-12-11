-- CameraController : 2.5D 쿼터뷰 카메라
--  1) 기본: 캐릭터를 따라가는 쿼터뷰 (방향·높이 고정)
--  2) 고정 구역: GF/Zones 파트에 속성 Camera="Cam_이름" 이 있으면, 그 구역 안에서는 GF/Cameras/Cam_이름 위치로 고정
--  3) 정면 뷰: 장면에서 CameraController.setOverride(파트 또는 CFrame) 로 강제 지정

local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)
local World = require(script.Parent.World)

local UserInputService = game:GetService("UserInputService")

local Cam = {}
local distance = Config.Camera.Distance or 110

-- Pitch·Yaw·Distance로 카메라 위치(캐릭터 기준) 계산
function Cam.offset()
	local c = Config.Camera
	local p, y = math.rad(c.Pitch or 35), math.rad(c.Yaw or 45)
	local horiz = distance * math.cos(p)
	return Vector3.new(-math.sin(y) * horiz, distance * math.sin(p), math.cos(y) * horiz)
end
local camera = workspace.CurrentCamera
local override = nil
local current = nil

function Cam.setOverride(target)
	if typeof(target) == "Instance" then
		override = target.CFrame
	else
		override = target -- CFrame 또는 nil
	end
end

-- 이름으로 정면 뷰 지정. GF/Cameras 에 없으면 캐릭터 가까이에서 내려다보는 시점으로 대체
function Cam.front(camName)
	local part = World.find("Cameras", camName)
	if part then
		Cam.setOverride(part)
	else
		local r = World.root()
		if r then
			local p = r.Position
			Cam.setOverride(CFrame.lookAt(p + Vector3.new(0, 10, 12), p))
		end
	end
end

function Cam.clear()
	override = nil
end

local function zoneCamera(pos)
	local zones = World.folder("Zones")
	for _, z in ipairs(zones:GetChildren()) do
		local camName = z:GetAttribute("Camera")
		if camName and z:IsA("BasePart") and World.isInside(z, pos) then
			local part = World.find("Cameras", camName)
			if part then
				return part.CFrame
			end
		end
	end
	return nil
end

-- 가림 처리 (이 클라이언트 화면에서만 적용, 실제 파트는 그대로)
--  1) 지붕·위층: 캐릭터보다 RoofHeight 이상 위에 있는 주변 파트는 완전히 숨김
--  2) 벽: 카메라와 캐릭터 사이를 막는 파트는 WallFade 만큼 투명하게
local faded = {} -- [part] = true
local allParts = {} -- 맵의 BasePart 목록 (지붕 판정용)

local function isCharacterPart(p)
	local m = p:FindFirstAncestorOfClass("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return true
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	return false
end

local roofNamed = {} -- 이름으로 지붕 판정된 파트
local function hasRoofName(d)
	local names = Config.Camera.RoofNames or {}
	local x = d
	while x and x ~= workspace do
		local n = string.lower(x.Name)
		for _, key in ipairs(names) do
			if string.find(n, string.lower(key), 1, true) then
				return true
			end
		end
		x = x.Parent
	end
	return false
end

local function track(d)
	if d:IsA("BasePart") and not d:IsA("Terrain") and not d:IsDescendantOf(workspace.CurrentCamera) and not isCharacterPart(d) then
		allParts[d] = true
		if hasRoofName(d) then
			roofNamed[d] = true
		end
	end
end

local function buildPartList()
	for _, d in ipairs(workspace:GetDescendants()) do
		track(d)
	end
	workspace.DescendantAdded:Connect(track)
	workspace.DescendantRemoving:Connect(function(d)
		allParts[d] = nil
		roofNamed[d] = nil
		faded[d] = nil
	end)
end

local roofSet = {}
local lastRoofCheck = 0

local function updateRoofs(r)
	local cfg = Config.Camera
	local footY = r.Position.Y - 3
	local rx, rz = r.Position.X, r.Position.Z
	local radius = cfg.RoofRadius or 70
	local set = {}
	-- 실내 판정: 머리 위로 쏜 광선이 천장(파트)에 맞으면 실내
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { r.Parent }
	local up = workspace:Raycast(r.Position, Vector3.new(0, 60, 0), params)
	local indoors = up ~= nil and up.Instance ~= workspace.Terrain
	-- 카메라 쪽 방향 (수평)
	local off = Cam.offset()
	local camDir = Vector3.new(off.X, 0, off.Z).Unit
	local wallR = cfg.IndoorWallRadius or 30
	for part in pairs(allParts) do
		local pos = part.Position
		local dx, dz = pos.X - rx, pos.Z - rz
		if dx * dx + dz * dz < radius * radius then
			-- 회전까지 반영한 실제 높이 범위로 판정
			local cf, sz = part.CFrame, part.Size
			local hy = (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) / 2
			local bottom, center = pos.Y - hy, pos.Y
			local h = cfg.RoofHeight or 8
			if (indoors and roofNamed[part] and center > footY + 2) or bottom > footY + h or center > footY + h + 8 then
				set[part] = 1
			elseif indoors and hy * 2 > 4 and dx * dx + dz * dz < wallR * wallR and pos.Y + hy > footY + 4 then
				-- 실내: 캐릭터보다 카메라 쪽에 있는 키 큰 벽은 숨김 (단면 뷰)
				local toPart = Vector3.new(dx, 0, dz)
				if toPart:Dot(camDir) > 1.5 then
					set[part] = 1
				end
			end
		end
	end
	roofSet = set
end

-- 파트와 거기 붙은 텍스처·데칼을 같이 투명하게 (텍스처는 따로 해 줘야 사라짐)
local function setFade(part, v)
	part.LocalTransparencyModifier = v
	for _, c in ipairs(part:GetChildren()) do
		if c:IsA("Decal") then -- Texture도 Decal 계열
			c.LocalTransparencyModifier = v
		end
	end
end

local function updateOcclusion(camPos, r)
	local now = {}
	-- 지붕은 0.2초마다 다시 계산
	if os.clock() - lastRoofCheck > 0.2 then
		lastRoofCheck = os.clock()
		updateRoofs(r)
	end
	for part, v in pairs(roofSet) do
		now[part] = v
	end
	-- 카메라~캐릭터 사이 벽
	local targets = { r.Position, r.Position + Vector3.new(0, 2.5, 0) }
	local ok, parts = pcall(function()
		return camera:GetPartsObscuringTarget(targets, { r.Parent })
	end)
	if ok and parts then
		for _, part in ipairs(parts) do
			if not now[part] and part:IsA("BasePart") and not isCharacterPart(part) then
				now[part] = Config.Camera.WallFade or 0.85
			end
		end
	end
	for part, v in pairs(now) do
		if part.LocalTransparencyModifier ~= v then
			setFade(part, v)
		end
	end
	for part in pairs(faded) do
		if not now[part] and part.Parent then
			setFade(part, 0)
		end
	end
	faded = now
end

function Cam.start()
	-- 마우스 휠로 거리 조절
	UserInputService.InputChanged:Connect(function(input, gp)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not gp then
			local c = Config.Camera
			distance = math.clamp(distance - input.Position.Z * 8, c.MinDistance or 70, c.MaxDistance or 160)
		end
	end)
	buildPartList()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.Camera.FOV
	RunService:BindToRenderStep("GF_Camera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		camera.CameraType = Enum.CameraType.Scriptable
		local r = World.root()
		if not r then
			return
		end
		local goal = override or zoneCamera(r.Position)
		if not goal then
			local target = r.Position + Vector3.new(0, (Config.Camera.LookHeight or 2) - 3, 0)
			goal = CFrame.lookAt(target + Cam.offset(), target)
		end
		if not current then
			current = goal
		end
		current = current:Lerp(goal, math.clamp(dt * Config.Camera.Smooth, 0, 1))
		camera.CFrame = current
		updateOcclusion(current.Position, r)
	end)
end

return Cam
