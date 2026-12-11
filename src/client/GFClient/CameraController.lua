-- CameraController : 2.5D 쿼터뷰 카메라
--  1) 기본: 캐릭터를 따라가는 쿼터뷰 (방향·높이 고정)
--  2) 고정 구역: GF/Zones 파트에 속성 Camera="Cam_이름" 이 있으면, 그 구역 안에서는 GF/Cameras/Cam_이름 위치로 고정
--  3) 정면 뷰: 장면에서 CameraController.setOverride(파트 또는 CFrame) 로 강제 지정

local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)
local World = require(script.Parent.World)

local Cam = {}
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

-- 벽 가림 처리: 카메라와 캐릭터 사이 파트를 이 클라이언트에서만 반투명하게
local faded = {} -- [part] = true
local FADE = 0.92

local function updateOcclusion(camPos, r)
	local char = r.Parent
	local ignore = { char }
	local gfNpc = workspace:FindFirstChild("GF")
	local targets = { r.Position, r.Position + Vector3.new(0, 2.5, 0) }
	local ok, parts = pcall(function()
		return workspace.CurrentCamera:GetPartsObscuringTarget(targets, ignore)
	end)
	local now = {}
	if ok and parts then
		for _, part in ipairs(parts) do
			if part:IsA("BasePart") and part.Transparency < 0.95 and not (gfNpc and part:IsDescendantOf(gfNpc) and part.Parent and part.Parent:FindFirstChildOfClass("Humanoid")) then
				now[part] = true
				part.LocalTransparencyModifier = FADE
			end
		end
	end
	for part in pairs(faded) do
		if not now[part] and part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	faded = now
end

function Cam.start()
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
			local target = r.Position
			goal = CFrame.lookAt(target + Config.Camera.Offset, target)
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
