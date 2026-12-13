-- CameraController : 2.5D 쿼터뷰 카메라
--  1) 기본: 캐릭터를 따라가는 쿼터뷰 (방향·높이 고정)
--  2) 고정 구역: GF/Zones 파트에 속성 Camera="Cam_이름" 이 있으면, 그 구역 안에서는 GF/Cameras/Cam_이름 위치로 고정
--  3) 정면 뷰: 장면에서 CameraController.setOverride(파트 또는 CFrame) 로 강제 지정

local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)
local World = require(script.Parent.World)

local UserInputService = game:GetService("UserInputService")

local Cam = {}
-- 현재 카메라 방향(도). 실내 = Config.Camera.Yaw(쿼터뷰), 실외 = OutdoorYaw(정면)로 부드럽게 바뀜
Cam.yaw = Config.Camera.Yaw or 45
local distance = Config.Camera.Distance or 110

-- Pitch·Yaw·Distance로 카메라 위치(캐릭터 기준) 계산
function Cam.offset()
	local c = Config.Camera
	local p, y = math.rad(c.Pitch or 35), math.rad(Cam.yaw or c.Yaw or 45)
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
local treeNamed = {} -- 이름으로 나무·잎 판정된 파트 (실외에서 가까우면 반투명)
local TREE_KEYS = { "tree", "leaf", "leaves", "bark", "canopy", "bush", "foliage", "grove", "oak", "woodland", "나무" }
local function hasTreeName(d)
	local x = d
	for _ = 1, 4 do
		if not x or x == workspace then
			break
		end
		local n = string.lower(x.Name)
		for _, key in ipairs(TREE_KEYS) do
			if string.find(n, key, 1, true) then
				return true
			end
		end
		x = x.Parent
	end
	return false
end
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

-- 카메라 판정에서 빼는 것: 호수 투명벽, 마커 모음
local function ignoredRoot(d)
	local b = workspace:FindFirstChild("GF_LakeBarrier")
	local g = workspace:FindFirstChild("GF_Placed")
	return (b and d:IsDescendantOf(b)) or (g and d:IsDescendantOf(g))
end

local function track(d)
	if d:IsA("BasePart") and not d:IsA("Terrain") and not d:IsDescendantOf(workspace.CurrentCamera) and not isCharacterPart(d) and not ignoredRoot(d) then
		allParts[d] = true
		if hasRoofName(d) then
			roofNamed[d] = true
		end
		if hasTreeName(d) then
			treeNamed[d] = true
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
		treeNamed[d] = nil
		faded[d] = nil
	end)
end

local roofSet = {}
local roomCut = {} -- 지금 방에서 엠마를 가려서 숨긴 벽들
local roomCutFor = nil
local propSize = {} -- 모델 → 크기 (캐시)
local lastRoofCheck = 0

-- 단면 뷰에서도 숨기지 않을 벽 (Config.Camera.KeepWalls = { "모델이름/파트이름", ... })
local keepCache = {}
local function keepWall(part)
	local v = keepCache[part]
	if v == nil then
		v = false
		local key = (part.Parent and part.Parent.Name or "") .. "/" .. part.Name
		for _, k in ipairs(Config.Camera.KeepWalls or {}) do
			if k == key then
				v = true
				break
			end
		end
		keepCache[part] = v
	end
	return v
end

local function updateRoofs(r)
	local cfg = Config.Camera
	local hum = r.Parent and r.Parent:FindFirstChildOfClass("Humanoid")
	local footY = r.Position.Y - r.Size.Y / 2 - (hum and hum.HipHeight or 2)
	local rx, rz = r.Position.X, r.Position.Z
	local radius = cfg.RoofRadius or 120
	local set = {}
	-- 실내 판정: 머리 위 여러 지점으로 쏜 광선 중 하나라도 '보이는' 파트(천장)에 맞으면 실내
	-- (투명한 파트·호수 벽·마커·나무는 무시하고 계속 위로)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { r.Parent, workspace.CurrentCamera }
	for _, n in ipairs({ "GF_LakeBarrier", "GF_Placed" }) do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	params.FilterDescendantsInstances = ignore
	local function solidCast(origin, dir)
		for _ = 1, 6 do
			local hit = workspace:Raycast(origin, dir, params)
			if not hit or hit.Instance == workspace.Terrain then
				return nil
			end
			local part = hit.Instance
			if part.Transparency < 0.9 and not treeNamed[part] and not isCharacterPart(part) then
				return hit
			end
			params:AddToFilter(part)
		end
		return nil
	end
	local indoors = false
	local offsets = { Vector3.zero }
	for x = -6, 6, 3 do
		for z = -6, 6, 3 do
			table.insert(offsets, Vector3.new(x, 0, z))
		end
	end
	local ceiling = nil
	for _, o in ipairs(offsets) do
		local hit = solidCast(r.Position + o, Vector3.new(0, Config.Camera.CeilingRayLength or 150, 0))
		if hit then
			indoors = true
			ceiling = ceiling or (o.Magnitude < 0.1 and hit.Instance) or nil
			if ceiling then
				break
			end
		end
	end
	-- 천장이 안 잡히는 건물(예: 도서관)도 있으니, 사방이 벽으로 막혀 있으면 실내로 봄
	if not indoors then
		local hits = 0
		for _, d in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
			if solidCast(Vector3.new(r.Position.X, footY + 6, r.Position.Z), d * (cfg.EnclosedRayLength or 40)) then
				hits += 1
			end
		end
		if hits >= 4 then
			indoors = true
		end
	end
	-- 문턱처럼 천장·벽 판정이 잠깐 끊기는 곳: 마지막 실내 위치 근처면 실내 유지 (지붕에 가려지지 않게)
	if indoors then
		Cam.lastIndoorPos = r.Position
	elseif Cam.lastIndoorPos then
		local d = r.Position - Cam.lastIndoorPos
		if Vector3.new(d.X, 0, d.Z).Magnitude < (cfg.IndoorStickyDist or 10) and math.abs(d.Y) < 6 then
			indoors = true
		else
			Cam.lastIndoorPos = nil
		end
	end
	-- 지금 들어간 방의 범위(수평 상자): 허리·머리 위 높이에서 네 방향으로 벽까지 거리
	-- 방 안에 있는 동안은 상자를 유지해서 걸을 때 깜빡이지 않게
	local room = Cam.room
	local px, pz = r.Position.X, r.Position.Z
	if not indoors then
		room = nil
	elseif not room or px < room.minX + 0.5 or px > room.maxX - 0.5 or pz < room.minZ + 0.5 or pz > room.maxZ - 0.5 then
		local reachMax = cfg.RoomRayLength or 60
		local dists = {}
		for i, d in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
			-- 가구에 걸리지 않게 문 위 높이부터 쏘고, 안 맞으면 조금 낮게
			local best = reachMax
			for _, hgt in ipairs(cfg.RoomRayHeights or { 8.5, 6 }) do
				local hit = solidCast(Vector3.new(px, footY + hgt, pz), d * reachMax)
				if hit then
					best = (hit.Position - Vector3.new(px, footY + hgt, pz)).Magnitude
					break
				end
			end
			dists[i] = best
		end
		room = { maxX = px + dists[1], minX = px - dists[2], maxZ = pz + dists[3], minZ = pz - dists[4] }
		-- 머리 위 천장 파트가 방 하나 크기면 그 범위를 방으로 씀 (칸막이에 속아 방을 작게 잡지 않게)
		if ceiling then
			local ccf, csz = ceiling.CFrame, ceiling.Size
			local chx = (math.abs(ccf.RightVector.X) * csz.X + math.abs(ccf.UpVector.X) * csz.Y + math.abs(ccf.LookVector.X) * csz.Z) / 2
			local chz = (math.abs(ccf.RightVector.Z) * csz.X + math.abs(ccf.UpVector.Z) * csz.Y + math.abs(ccf.LookVector.Z) * csz.Z) / 2
			local big = math.max(chx, chz) * 2
			if big <= (cfg.RoomMaxSize or 150) and math.min(chx, chz) * 2 >= 6 then
				room = { minX = ccf.Position.X - chx, maxX = ccf.Position.X + chx, minZ = ccf.Position.Z - chz, maxZ = ccf.Position.Z + chz }
			end
		end
		local w, l = room.maxX - room.minX, room.maxZ - room.minZ
		room.corridor = math.min(w, l) < (cfg.CorridorWidth or 12) and math.max(w, l) / math.max(math.min(w, l), 1) > (cfg.CorridorRatio or 2.2)
	end
	Cam.room = room
	if room ~= Cam._lastRoomDbg then
		Cam._lastRoomDbg = room
		-- 디버그: 지금 잡힌 방 범위 (Studio에서 workspace 속성으로 확인)
		workspace:SetAttribute("GF_Room", room and ("%.0f..%.0f x %.0f..%.0f %s"):format(room.minX, room.maxX, room.minZ, room.maxZ, room.corridor and "corridor" or "room") or "outdoors")
	end
	if Cam.indoors ~= indoors then
		pcall(function()
			require(script.Parent.Atmosphere).setIndoor(indoors)
		end)
	end
	Cam.indoors = indoors
	-- 카메라 쪽 방향 (수평)
	-- 실제 카메라 위치 기준 (고정 구역 카메라·정면 카메라일 때도 앞쪽 벽이 숨겨지게)
	local off = camera.CFrame.Position - r.Position
	if Vector3.new(off.X, 0, off.Z).Magnitude < 1 then
		off = Cam.offset()
	end
	local camDir = Vector3.new(off.X, 0, off.Z).Unit
	local h = cfg.RoofHeight or 5
	for part in pairs(allParts) do
		local pos = part.Position
		local cf, sz = part.CFrame, part.Size
		local dx, dz = pos.X - rx, pos.Z - rz
		local reach = sz.Magnitude / 2 -- 큰 파트는 가장자리 기준으로 거리 판정
		local dist = math.sqrt(dx * dx + dz * dz) - reach
		if dist < radius then
			-- 회전까지 반영한 실제 높이 범위
			local hy = (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) / 2
			local bottom, top, center = pos.Y - hy, pos.Y + hy, pos.Y
			if not indoors and treeNamed[part] and dist < (cfg.TreeFadeRadius or 14) and top > footY + 3 then
				set[part] = cfg.TreeFade or 0.7 -- 엠마 근처 나무는 반투명
			end
			if not indoors then
				-- 실외: 지붕·위층을 자르지 않음 (건물이 온전히 보이게).
				-- 캐릭터를 가리는 것만 아래 GetPartsObscuringTarget 에서 반투명 처리
				if not Config.Camera.OutdoorCutaway then
					continue
				end
			end
			if roofNamed[part] and (indoors or bottom > footY + h) then
				-- 이름이 지붕/천장인 것: 실내면 항상 숨김
				set[part] = 1
			elseif math.max(sz.X, sz.Y, sz.Z) < (cfg.SmallPropSize or 4) and bottom < footY + (cfg.SmallPropRoofHeight or 9) then
				-- 높은 테이블 위 그릇·소품처럼 작은 것은 머리 조금 위여도 숨기지 않음 (위층 소품은 더 높아서 그대로 숨김)
			elseif bottom > footY + h then
				-- 머리보다 위에서 시작하는 것 (천장, 위층, 지붕)
				set[part] = 1
			elseif center > footY + h + (cfg.RoofCenterExtra or 4) and not (bottom < footY + h and Vector3.new(dx, 0, dz):Dot(camDir) < 0) then
				-- (엠마 뒤쪽에 서 있는 높은 벽은 숨기지 않음: 방 뒷벽이 보여야 함)
				-- 중심이 머리보다 한참 위인 것 (기울어진 지붕·서까래·높은 외벽)
				set[part] = 1
			elseif room and not room.corridor and top > footY + 1.5 and not keepWall(part) then
				-- 실내: 지금 들어간 방의 카메라 쪽 벽만 숨김 (단면 뷰). 옆방·복도 벽은 그대로
				local hx = (math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z) / 2
				local hz = (math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) / 2
				local M = cfg.RoomWallMargin or 4
				local inZ = pos.Z + hz > room.minZ - M and pos.Z - hz < room.maxZ + M
				local inX = pos.X + hx > room.minX - M and pos.X - hx < room.maxX + M
				local hit = false
				-- 벽의 방향도 확인: 방을 가로지르는 옆벽(예: 침실↔화장실 벽)이 끝부분만 닿아서 같이 숨는 것 방지
				if math.abs(camDir.X) > 0.2 and inZ and (hx <= hz or math.max(hx, hz) < 3) then
					local planeX = camDir.X > 0 and room.maxX or room.minX
					hit = math.abs(pos.X - planeX) < hx + M
				end
				if not hit and math.abs(camDir.Z) > 0.2 and inX and (hz <= hx or math.max(hx, hz) < 3) then
					local planeZ = camDir.Z > 0 and room.maxZ or room.minZ
					hit = math.abs(pos.Z - planeZ) < hz + M
				end
				-- 방 안쪽의 칸막이·가벽 중 엠마보다 카메라 쪽에 있는 것도 숨김 (엠마가 가려지지 않게)
				if not hit and top > footY + 4 and pos.X > room.minX + 1 and pos.X < room.maxX - 1 and pos.Z > room.minZ + 1 and pos.Z < room.maxZ - 1 then
					local edge = math.min(hx, hz) -- 벽 두께 쪽
					if Vector3.new(dx, 0, dz):Dot(camDir) - edge > (cfg.InnerWallFront or 1.5) then
						hit = true
					end
				end
				if hit then
					set[part] = 1
				end
			end
			-- 실내: 넓은 홀·복도에서 방 상자에 안 잡힌 기둥·벽 조각도 엠마보다 카메라 쪽이면 숨김
			if indoors and not set[part] and top > footY + 4 and bottom < footY + h
				and math.max(sz.X, sz.Y, sz.Z) >= (cfg.SmallPropSize or 4) and not keepWall(part)
				and dist < (cfg.FrontCutRadius or 45) then
				local hx2 = (math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z) / 2
				local hz2 = (math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z) / 2
				local near = math.abs(camDir.X) * hx2 + math.abs(camDir.Z) * hz2 -- 카메라 방향으로 본 반두께
				if Vector3.new(dx, 0, dz):Dot(camDir) - near > (cfg.FrontCutGap or 4) then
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
	-- 방이 바뀌면 이 방에서 숨긴 벽 목록 초기화
	if Cam.room ~= roomCutFor then
		roomCutFor = Cam.room
		roomCut = {}
	end
	for part in pairs(roomCut) do
		now[part] = 1
	end
	-- 카메라~캐릭터 사이 벽
	-- 발·몸·머리 위(2D 그림 꼭대기)까지 검사 → 나무 잎처럼 머리 위를 덮는 것도 잡음
	local targets = { r.Position, r.Position + Vector3.new(0, 2.5, 0), r.Position + Vector3.new(0, 5, 0), r.Position + Vector3.new(0, 7.5, 0) }
	local ok, parts = pcall(function()
		return camera:GetPartsObscuringTarget(targets, { r.Parent })
	end)
	local blocked = false
	if ok and parts then
		local propFade = Config.Camera.PropFade or 0.75
		for _, part in ipairs(parts) do
			if ignoredRoot(part) or part.Transparency >= 0.9 then
				continue
			end
			if Cam.indoors and not now[part] and part:IsA("BasePart") and not isCharacterPart(part) then
				-- 실내: 엠마를 가린 벽은 이 방에 있는 동안 계속 숨김 (그때그때 껐다 켜지 않아 깜빡이지 않음)
				-- 방 범위 계산이 책장 등에 걸려 바깥벽을 못 잡는 경우(도서관)도 이걸로 처리
				if Cam.room and not Cam.room.corridor and not keepWall(part) then
					roomCut[part] = true
					now[part] = 1
				else
					blocked = true
				end
				continue
			end
			if not now[part] and part:IsA("BasePart") and not isCharacterPart(part) then
				now[part] = Config.Camera.WallFade or 0.85
				-- 나무·소품처럼 작은 모델은 조각 하나가 아니라 모델 전체를 같이 흐리게 (구멍 난 것처럼 안 보이게)
				local m = part:FindFirstAncestorWhichIsA("Model")
				if m and m ~= workspace and not propSize[m] then
					local ok2, _, size = pcall(m.GetBoundingBox, m)
					propSize[m] = ok2 and size.Magnitude or math.huge
				end
				if m and propSize[m] and propSize[m] < (Config.Camera.PropMaxSize or 60) then
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") and not now[d] then
							now[d] = propFade
						end
					end
					now[part] = propFade
				end
			end
		end
	end
	local card = workspace.CurrentCamera:FindFirstChild("GF_SpriteCard")
	local sg = card and card:FindFirstChildOfClass("SurfaceGui")
	if sg and sg.AlwaysOnTop ~= blocked then
		sg.AlwaysOnTop = blocked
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
	-- 디버그: Alt + 클릭한 파트 이름을 Output에 출력 (안 숨겨지는 지붕 이름 확인용)
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then
			local m = UserInputService:GetMouseLocation()
			local ray = camera:ViewportPointToRay(m.X, m.Y)
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000)
			if hit then
				print("[GF] 클릭한 파트: " .. hit.Instance:GetFullName() .. "  (실내 판정: " .. tostring(Cam.indoors) .. ")")
			end
		end
	end)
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
		-- 실내/실외에 따라 방향 전환 (각도 차이를 -180~180으로 맞춰 짧은 쪽으로 회전)
		local c = Config.Camera
		local want = c.Yaw or 45
		if c.OutdoorYaw and not Cam.indoors then
			want = c.OutdoorYaw
		end
		local diff = (want - Cam.yaw + 180) % 360 - 180
		Cam.yaw = Cam.yaw + diff * math.clamp(dt * (c.YawTurnSpeed or 4), 0, 1)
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
