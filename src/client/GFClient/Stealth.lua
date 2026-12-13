-- Stealth : S10 야간 은신. 마마가 MamaPath(M1, M2, ...)를 순찰하며
-- 시야(거리·각도·가림 여부)와 발소리로 엠마를 감지한다. (문서 S10-3 ~ S10-5)
--
-- Stealth.run(onTick) : 미니게임 시작. 반환 { returned = 가위 반납 여부, caught = 발각 여부 }

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)
local World = require(script.Parent.World)
local Movement = require(script.Parent.Movement)
local Interaction = require(script.Parent.Interaction)
local Sound = require(script.Parent.Sound)

local S = {}

local function sensitivity()
	local s = State.stats.suspicion
	for _, pair in ipairs(Config.Stealth.Sensitivity) do
		if s <= pair[1] then
			return pair[2]
		end
	end
	return 1.8
end

local function inHideSpot(pos)
	for _, z in ipairs(World.folder("HideSpots"):GetChildren()) do
		if z:IsA("BasePart") and World.isInside(z, pos) then
			return true
		end
	end
	return false
end

local function canSee(mama, eyePos, lookDir, targetPos)
	local cfg = Config.Stealth
	local toTarget = targetPos - eyePos
	local dist = toTarget.Magnitude
	if dist > cfg.ViewDistance then
		return false
	end
	local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
	local look = Vector3.new(lookDir.X, 0, lookDir.Z)
	if flat.Magnitude > 0.1 and look.Magnitude > 0.1 then
		local angle = math.deg(math.acos(math.clamp(flat.Unit:Dot(look.Unit), -1, 1)))
		if angle > cfg.ViewAngle / 2 then
			return false
		end
	end
	-- 벽·가구에 가려지는지 확인
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { mama, Players.LocalPlayer.Character, World.folder("Zones"), World.folder("HideSpots") }
	local hit = workspace:Raycast(eyePos, toTarget, params)
	return hit == nil
end

-- 마마 시야 부채꼴 (바닥에 깔리는 반투명 판). 쿼터뷰에서 어디까지 보이는지 알려 준다
local function makeCone()
	local cfg = Config.Stealth
	local folder = Instance.new("Folder")
	folder.Name = "GF_MamaCone"
	local n = 9
	local parts = {}
	for i = 1, n do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Transparency = 0.82
		local w = 2 * cfg.ViewDistance * math.tan(math.rad(cfg.ViewAngle / n / 2)) + 0.5
		p.Size = Vector3.new(w, 0.05, cfg.ViewDistance)
		p.Parent = folder
		parts[i] = p
	end
	folder.Parent = workspace.CurrentCamera
	local function update(cf, floorY, stage)
		local color = stage >= 2 and Color3.fromRGB(255, 70, 60) or stage == 1 and Color3.fromRGB(255, 170, 60) or Color3.fromRGB(255, 240, 150)
		local origin = Vector3.new(cf.Position.X, floorY + 0.15, cf.Position.Z)
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if look.Magnitude < 0.01 then
			return
		end
		local base = CFrame.lookAt(origin, origin + look)
		for i, p in ipairs(parts) do
			local a = math.rad(-cfg.ViewAngle / 2 + (i - 0.5) * cfg.ViewAngle / n)
			p.CFrame = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -cfg.ViewDistance / 2)
			p.Color = color
		end
	end
	return folder, update
end

function S.run()
	local cfg = Config.Stealth
	local mama = World.npc("Mama", "마마")
	local path = World.path("MamaPath", "M")
	if #path == 0 then
		local o = World.position(mama)
		path = { o, o + Vector3.new(30, 0, 0) } -- 임시: 좌우 왕복
	end
	-- 마마가 이미 복도로 나가 있으면(S09에서 퇴장) 가장 가까운 순찰 지점부터 이어서 순찰
	local here = World.position(mama)
	local startI, best = 1, math.huge
	for i, pt in ipairs(path) do
		local d = (Vector3.new(pt.X, 0, pt.Z) - Vector3.new(here.X, 0, here.Z)).Magnitude
		if d < best then
			startI, best = i, d
		end
	end
	local hipY = here.Y - path[startI].Y
	if best > 3 then
		mama:PivotTo(CFrame.new(path[startI] + Vector3.new(0, hipY, 0)))
	end

	local result = { returned = false, caught = false }
	local hud = require(script.Parent.SceneUI).stealthHud() -- 피그마 S10-01 야간 HUD
	hud.show()
	local risk = 0
	local stage = 0 -- 0 순찰, 1 경계, 2 수색, 3 발각 직전
	local target = startI % #path + 1
	local pauseUntil = 0

	-- 가위 돌려놓기
	local cabinet = World.point("S10_ToolCabinet")
	local prompt = Interaction.prompt(cabinet, "가위 돌려놓기", { hold = cfg.ReturnHold })
	prompt.Triggered:Connect(function()
		if result.caught then
			return
		end
		result.returned = true
		hud.action(false)
		Sound.play("Success")
		State.addItem("scissors", -1)
		prompt:Destroy()
		UI.check("scissors", true)
		UI.toast("엠마(속마음) '됐다! 이제 돌아가기만 하면 돼.'", 3)
	end)
	prompt.PromptButtonHoldBegan:Connect(function()
		Movement.lock()
		hud.action(true, cfg.ReturnHold)
	end)
	prompt.PromptButtonHoldEnded:Connect(function()
		Movement.unlock()
		hud.action(false)
	end)

	local coneFolder, updateCone = makeCone()
	local lastSeenPos = nil
	local wasHidden = false

	local bedroom = World.zone("Z_Bedroom")
	local leftBedroom = false
	Movement.showStamina = true

	while true do
		local dt = RunService.Heartbeat:Wait()
		local r = World.root()
		if not r then
			continue
		end

		-- 순찰 이동 (경계 이상이면 잠깐 멈추고 엠마 쪽을 본다)
		local mpos = mama:GetPivot().Position
		local lookDir = mama:GetPivot().LookVector
		if stage >= 1 and os.clock() < pauseUntil then
			-- 경계: 잠깐 멈추고 소리 난 쪽을 본다
			local toward = Vector3.new(r.Position.X, mpos.Y, r.Position.Z)
			if (toward - mpos).Magnitude > 0.1 then
				mama:PivotTo(CFrame.lookAt(mpos, toward))
			end
		elseif stage >= 2 and lastSeenPos then
			-- 수색: 마지막으로 보거나 들은 곳으로 빠르게 다가간다
			local goal = Vector3.new(lastSeenPos.X, mpos.Y, lastSeenPos.Z)
			local diff = goal - mpos
			if diff.Magnitude > 1 then
				local speed = cfg.MamaSpeed * (stage >= 3 and 1.6 or 1.3)
				local step = diff.Unit * math.min(diff.Magnitude, speed * dt)
				mama:PivotTo(CFrame.lookAt(mpos + step, mpos + step + diff.Unit))
			else
				lastSeenPos = nil -- 도착했는데 없으면 다시 순찰로
			end
		else
			local goal = path[target] + Vector3.new(0, hipY, 0)
			local diff = Vector3.new(goal.X - mpos.X, 0, goal.Z - mpos.Z)
			local speed = cfg.MamaSpeed * (State.stats.suspicion >= 60 and 1.2 or 1)
			if diff.Magnitude < 0.5 then
				target = target % #path + 1
			else
				local step = diff.Unit * math.min(diff.Magnitude, speed * dt)
				mama:PivotTo(CFrame.lookAt(mpos + step, mpos + step + diff.Unit))
			end
		end

		-- 감지
		local eye = mama:GetPivot().Position + Vector3.new(0, 1.5, 0)
		local hidden = Movement.mode == "Crouch" and inHideSpot(r.Position)
		local seen = not hidden and canSee(mama, eye, mama:GetPivot().LookVector, r.Position)
		local heard = (r.Position - mpos).Magnitude <= Movement.noiseRadius()
		if seen or heard then
			lastSeenPos = r.Position
		end
		if hidden ~= wasHidden then
			wasHidden = hidden
			if hidden then
				UI.toast("(숨는 중… 웅크린 채로 기다리자)", 2)
			end
		end
		local floorY = mama:GetPivot().Position.Y - (mama:GetExtentsSize().Y / 2)
		updateCone(mama:GetPivot(), floorY, stage)
		local sens = sensitivity()
		local d = 0
		if seen then
			d += (Movement.mode == "Crouch" and cfg.RiseSeenCrouch or cfg.RiseSeen) * sens
		end
		if heard then
			d += cfg.RiseNoise * sens
		end
		if not seen and not heard then
			d -= hidden and cfg.FallHidden or cfg.Fall
		end
		risk = math.clamp(risk + d * dt, 0, 100)

		local newStage = risk >= 80 and 3 or risk >= 50 and 2 or risk >= 25 and 1 or 0
		if newStage > stage then
			Sound.play(newStage >= 2 and "Danger" or "Alert")
			if newStage == 1 then
				UI.toast("마마 \"……무슨 소리지?\"", 2.5)
			elseif newStage == 2 then
				UI.toast("마마 \"누구 있니?\"", 2.5)
			elseif newStage == 3 then
				UI.toast("(구두 소리가 가까워진다…)", 2)
			end
			pauseUntil = os.clock() + 2
		end
		stage = newStage
		hud.stage(stage)
		local radius = Movement.noiseRadius()
		local level = radius <= 0 and 0 or radius <= 4 and 1 or radius <= 12 and 3 or 5
		hud.move(hidden and "Hidden" or Movement.mode, level)

		-- 발각
		if risk >= 100 then
			result.caught = true
			break
		end

		-- 공동침실 복귀 (한 번 나갔다가 다시 들어오면 종료)
		local inside = World.isInside(bedroom, r.Position)
		if not inside then
			leftBedroom = true
		elseif leftBedroom and result.returned then
			break
		end
	end

	if prompt.Parent then
		prompt:Destroy()
	end
	coneFolder:Destroy()
	Movement.showStamina = false
	hud.hide()
	return result
end

return S
