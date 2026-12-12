-- Movement : 걷기·달리기(Shift)·웅크리기(Ctrl)·스태미나, 민첩성 보정, 이동 잠금, 2D 캐릭터 이미지
-- 문서 S10-1(속도·발소리), S10-2(스태미나) 기준

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(script.Parent.Config)
local State = require(script.Parent.State)
local UI = require(script.Parent.UI)

local M = {}
M.mode = "Idle" -- Idle / Walk / Run / Crouch
M.stamina = Config.Move.StaminaMax
M.showStamina = false

local player = Players.LocalPlayer
local controls = nil
local locked = 0
local exhausted = false
local sinceRun = 99
local facing = "front"
local idleT = 0
local frameT = 0
local crouchT = 0
local sprite = nil -- ImageLabel
local spriteGui = nil -- 카드 Part
local spriteHrp = nil
local bobT = 0

-- PlayerModule이 없거나 늦게 뜨면 멈추지 않도록, 못 찾으면 WalkSpeed 0으로 잠그는 방식으로 대체
local fallbackControls = {
	Disable = function()
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then
			h:SetAttribute("GF_Locked", true)
			h.WalkSpeed = 0
		end
	end,
	Enable = function()
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then
			h:SetAttribute("GF_Locked", nil)
		end
	end,
}

local function getControls()
	if not controls then
		local ok, result = pcall(function()
			local ps = player:WaitForChild("PlayerScripts", 3)
			local mod = ps and ps:WaitForChild("PlayerModule", 3)
			if not mod then
				return nil
			end
			return require(mod):GetControls()
		end)
		if ok and result then
			controls = result
		else
			warn("[GF] PlayerModule을 못 찾아서 WalkSpeed 잠금으로 대체합니다")
			controls = {
				Disable = function() fallbackControls.Disable() end,
				Enable = function() fallbackControls.Enable() end,
			}
		end
	end
	return controls
end

-- 대화·미니게임 중 이동 잠금 (중첩 가능)
function M.lock()
	locked += 1
	getControls():Disable()
end

function M.unlock()
	locked = math.max(0, locked - 1)
	if locked == 0 then
		getControls():Enable()
	end
end

function M.isLocked()
	return locked > 0
end

local function speedFactor()
	return 1 + State.stats.agility / Config.Move.AgilityDiv
end

-- 현재 발소리 반경 (studs)
function M.noiseRadius()
	local base = Config.Move.Noise[M.mode] or 0
	return base * (1 - State.stats.agility / Config.Move.AgilityDiv)
end

---------------------------------------------------------------- 2D 캐릭터
local function spriteSet()
	local s = Config.Sprites.Emma
	if not s then
		return nil
	end
	local f = s.front
	if f == nil or f == "" or (type(f) == "table" and #f == 0) then
		return nil
	end
	return s
end

local function setupSprite(char)
	local set = spriteSet()
	if not set then
		return
	end
	local hrp = char:WaitForChild("HumanoidRootPart")
	-- 세워진 판자(카드) 방식: 세로로 서 있고, 카메라 쪽으로 좌우만 돌아감 (위아래로는 안 꺾임)
	spriteGui = Instance.new("Part")
	spriteGui.Name = "GF_SpriteCard"
	spriteGui.Anchored = true
	spriteGui.CanCollide = false
	spriteGui.CanQuery = false
	spriteGui.CanTouch = false
	spriteGui.CastShadow = false
	spriteGui.Transparency = 1
	spriteGui.Size = Vector3.new(Config.SpriteSize.X, Config.SpriteSize.Y, 0.05)
	spriteGui.Parent = workspace.CurrentCamera
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 1
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 100
	sg.Parent = spriteGui
	spriteHrp = hrp
	sprite = Instance.new("ImageLabel")
	sprite.BackgroundTransparency = 1
	sprite.Size = UDim2.fromScale(1, 1)
	sprite.Image = set.front
	sprite.Parent = sg
end

local function updateSprite(char, hum, dt)
	if not sprite then
		return
	end
	-- 원래 캐릭터 몸 숨기기
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		end
	end
	local dir = hum.MoveDirection
	if dir.Magnitude > 0.1 then
		local rel = workspace.CurrentCamera.CFrame:VectorToObjectSpace(dir)
		if math.abs(rel.X) > math.abs(rel.Z) then
			facing = rel.X > 0 and "right" or "left"
		else
			facing = rel.Z < 0 and "back" or "front"
		end
		bobT += dt * (M.mode == "Run" and 14 or 9)
	else
		bobT = 0
	end
	local set = spriteSet()
	local moving = dir.Magnitude > 0.1 and locked == 0
	local a = Config.SpriteAnim
	-- 이미지: 문자열 하나면 그 그림, 목록 {id1, id2, ...}이면 걸을 때 프레임을 번갈아 보여 줌
	local img = set[facing]
	if img == nil or img == "" then
		img = set.front
	end
	if type(img) == "table" then
		local n = #img
		local i = moving and (math.floor(bobT / math.pi * 2 * (a.FramesPerStep or 1)) % n) + 1 or 1
		img = img[i]
	end
	-- 시트(한 장에 여러 프레임) 재생
	local sheets = Config.SpriteSheets and Config.SpriteSheets.Emma
	local sheet = sheets and sheets[facing]
	local hideCfg = Config.SpriteHide
	local hasHide = hideCfg and hideCfg.image ~= ""
	local usingSheet, usingHide = false, false
	local function useCell(image, col, row, cell)
		img = image
		sprite.ImageRectSize = Vector2.new(cell, cell)
		sprite.ImageRectOffset = Vector2.new(col * cell, row * cell)
	end
	if M.mode == "Crouch" and hasHide then
		-- 웅크리기: 쪼그려 앉는 4프레임을 한 번 재생하고 마지막 자세 유지 (움직이면 반쯤 앉은 자세)
		usingHide = true
		crouchT += dt
		local frame = math.min(hideCfg.frames - 1, math.floor(crouchT * hideCfg.fps))
		if moving then
			frame = math.min(frame, hideCfg.frames - 2)
		end
		useCell(hideCfg.image, frame, hideCfg.rows[facing] or 0, hideCfg.cell)
	else
		crouchT = 0
		if moving and sheet and sheet.image ~= "" then
			usingSheet = true
			frameT += dt * ((Config.SpriteFPS or {})[M.mode] or 10)
			local i = math.floor(frameT) % sheet.count
			useCell(sheet.image, i % sheet.cols, math.floor(i / sheet.cols), sheet.cell)
		elseif not moving and hasHide then
			-- 서 있을 때: 웅크리기 시트 첫 칸(선 자세)을 사용 → 걷기 그림과 그림체가 같음
			frameT = 0
			useCell(hideCfg.image, 0, hideCfg.rows[facing] or 0, hideCfg.cell)
		else
			frameT = 0
			sprite.ImageRectSize = Vector2.zero
			sprite.ImageRectOffset = Vector2.zero
		end
	end
	sprite.Image = img

	-- 걷기 모션 (그림 한 장으로도 걷는 느낌): 좌우 흔들림 + 눌렸다 펴짐
	local sway, squash = 0, 0
	if moving then
		local run = M.mode == "Run" and 1.5 or 1
		-- 프레임 애니메이션이 있으면 흔들림은 약하게
		local k = usingSheet and 0.25 or 1
		sway = math.sin(bobT) * (a.Sway or 6) * run * k
		squash = math.abs(math.cos(bobT)) * (a.Squash or 0.06) * run * k
	else
		idleT += dt
		squash = (math.sin(idleT * 2.5) * 0.5 + 0.5) * (a.Breath or 0.02) -- 숨쉬기
	end
	local h = ((M.mode == "Crouch" and not usingHide) and 0.8 or 1) * (1 - squash)
	local w = 1 + squash * 0.6
	sprite.Size = UDim2.fromScale(w, h)
	sprite.Position = UDim2.fromScale((1 - w) / 2, 1 - h)
	-- 카드 위치·방향: 발 위치에 세우고, 카메라 쪽(수평)을 바라보게 + 살짝 뒤로 기울임
	local cam = workspace.CurrentCamera
	local base = spriteHrp.Position + Vector3.new(0, Config.SpriteOffsetY + math.abs(math.sin(bobT)) * Config.SpriteBob, 0)
	local toCam = cam.CFrame.Position - base
	toCam = Vector3.new(toCam.X, 0, toCam.Z)
	if toCam.Magnitude > 0.01 then
		local bottom = base - Vector3.new(0, Config.SpriteSize.Y / 2, 0)
		local cf = CFrame.lookAt(bottom, bottom + toCam) * CFrame.Angles(math.rad(Config.SpriteTilt or 20), 0, math.rad(sway))
		spriteGui.CFrame = cf * CFrame.new(0, Config.SpriteSize.Y / 2, 0)
	end
end

---------------------------------------------------------------- 매 프레임
local function step(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local moving = hum.MoveDirection.Magnitude > 0.1 and locked == 0
	local wantRun = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
	local wantCrouch = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C)
	local cfg = Config.Move

	if exhausted and M.stamina >= cfg.RunUnlock then
		exhausted = false
	end

	if wantCrouch then
		M.mode = "Crouch"
	elseif moving and wantRun and not exhausted and M.stamina > 0 then
		M.mode = "Run"
	elseif moving then
		M.mode = "Walk"
	else
		M.mode = "Idle"
	end

	if M.mode == "Run" then
		M.stamina = math.max(0, M.stamina - cfg.StaminaDrain * dt)
		sinceRun = 0
		if M.stamina <= 0 then
			exhausted = true
		end
	else
		sinceRun += dt
		if sinceRun >= cfg.RegenDelay then
			M.stamina = math.min(cfg.StaminaMax, M.stamina + cfg.StaminaMax / cfg.RegenTime * dt)
		end
	end

	local base = (M.mode == "Run" and cfg.Run) or (M.mode == "Crouch" and cfg.Crouch) or cfg.Walk
	hum.WalkSpeed = (locked > 0) and 0 or base * speedFactor()
	hum.JumpPower = 0 -- 점프 없음
	hum.JumpHeight = 0

	UI.setBar("스태미나", M.stamina, cfg.StaminaMax, M.showStamina or M.stamina < cfg.StaminaMax, Color3.fromRGB(120, 190, 110))
	updateSprite(char, hum, dt)
end

-- 맵 의자(Seat)에 자동으로 앉아 못 움직이는 것 방지 (앉기는 장면 코드가 직접 처리)
local function noAutoSit(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		hum.Sit = false
	end
end

function M.start()
	player.CharacterAdded:Connect(function(char)
		task.spawn(noAutoSit, char)
		if spriteGui then
			spriteGui:Destroy()
			spriteGui, sprite = nil, nil
		end
		setupSprite(char)
	end)
	if player.Character then
		setupSprite(player.Character)
		task.spawn(noAutoSit, player.Character)
	end
	RunService.Heartbeat:Connect(step)
end

return M
