-- NpcSprites : NPC 모델(마마, 레오 ...)을 엠마처럼 2D 걷기 그림으로 보여 줌
-- 모델은 그대로 두고(위치·대화·충돌 그대로) 몸만 안 보이게 숨긴 뒤, 그 자리에 그림 판자를 세운다.
-- 방향: 움직이면 이동 방향, 멈추면 모델이 바라보는 방향(LookVector) 기준으로 앞/뒤/왼/오 선택

local RunService = game:GetService("RunService")
local Config = require(script.Parent.Config)

local N = {}
local active = {} -- model -> state

local function configFor(name)
	local lname = string.lower(name)
	for key, c in pairs(Config.NpcSprites or {}) do
		for _, n in ipairs(c.names) do
			if string.lower(n) == lname then
				-- 시트 ID가 하나라도 있어야 사용
				if c.sheets.front.image ~= "" then
					return key, c
				end
			end
		end
	end
	return nil
end

local function makeCard(c)
	local card = Instance.new("Part")
	card.Name = "GF_NpcCard"
	card.Anchored = true
	card.CanCollide = false
	card.CanQuery = false
	card.CanTouch = false
	card.CastShadow = false
	card.Transparency = 1
	card.Size = Vector3.new(c.size.X, c.size.Y, 0.05)
	card.Parent = workspace.CurrentCamera
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 1
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 100
	sg.Parent = card
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Parent = sg
	return card, img
end

-- 이 이름에 2D 그림이 설정돼 있는지
function N.hasSprite(name)
	return configFor(name) ~= nil
end

-- 지금 장면에서 이 NPC들을 숨김 (다음 장면이 되면 다시 표대로). 예: 시험 끝나면 아이들 퇴장
function N.dismiss(keys)
	for _, s in pairs(active) do
		if table.find(keys, s.key) then
			s.dismissed = s.scene
		end
	end
end
-- 이 이름의 NPC가 지금 화면에 보이는지 (없으면 nil)
function N.isShown(key)
	local found = nil
	for _, s in pairs(active) do
		if string.lower(s.key) == string.lower(key) then
			found = found or s.shownNow == true
		end
	end
	return found
end

-- 이 NPC를 지금 장면에서 특정 위치(발 위치 Vector3)에 세움. facing: "front" 등 (nil이면 방향 자동)
function N.bringTo(key, feetPos, facing)
	for model, s in pairs(active) do
		if string.lower(s.key) == string.lower(key) and model.Parent then
			local State = require(script.Parent.State)
			s.scene = State.scene -- 장면 표가 다시 덮어쓰지 않게
			s.shown = true
			s.dismissed = nil
			s.wander = nil
			s.force = facing
			s.sit = nil
			local pivot = model:GetPivot()
			local bb, size = model:GetBoundingBox()
			local up = pivot.Position.Y - (bb.Position.Y - size.Y / 2)
			model:PivotTo(CFrame.new(feetPos.X, feetPos.Y + up, feetPos.Z) * (pivot - pivot.Position))
			s.last = nil
		end
	end
end

-- 이 NPC들을 지점(발 위치) 주변으로 걸어오게 함. 도착하면 원래 돌아다니기로 돌아감
function N.gather(keys, center, radius)
	radius = radius or 5
	local n = 0
	for model, s in pairs(active) do
		if table.find(keys, s.key) and model.Parent then
			n += 1
			local a = math.rad(200 + n * 70)
			s.goto = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
			s.afterGoto = s.wander
			s.wander = nil
			s.force = nil
			s.dismissed = nil
			s.shown = true
		end
	end
end

-- 이 NPC가 엠마를 따라다니게 (on=false면 멈춤)
function N.follow(key, on)
	for model, s in pairs(active) do
		if string.lower(s.key) == string.lower(key) then
			s.follow = on and true or nil
			if on then
				s.wander = nil
				s.force = nil
			end
		end
	end
end

function N.attach(model)
	if active[model] or not model:IsA("Model") then
		return
	end
	-- NPC 폴더 안의 모델만 (맵에 남은 옛 캐릭터 모델이 같은 이름이라 두 명으로 보이는 것 방지)
	if not (model.Parent and model.Parent.Name == "NPC") then
		return
	end
	local key, c = configFor(model.Name)
	if not key then
		return
	end
	local card, img = makeCard(c)
	active[model] = { key = key, cfg = c, card = card, img = img, last = nil, facing = "front", t = 0, bob = 0 }
	model.AncestryChanged:Connect(function(_, parent)
		if not parent and active[model] then
			active[model].card:Destroy()
			active[model] = nil
		end
	end)
end

local function hideBody(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("BillboardGui") then
			d.Enabled = false -- 임시 블록 이름표 숨김
		end
	end
end

local function dirName(vec)
	local rel = workspace.CurrentCamera.CFrame:VectorToObjectSpace(vec)
	if math.abs(rel.X) > math.abs(rel.Z) then
		return rel.X > 0 and "right" or "left"
	end
	return rel.Z < 0 and "back" or "front"
end

-- 장면별 NPC 등장 (Config.NpcStaging). 배치한 NPC(GF/NPC 안)만 적용
--  Points에 "<이름>_<장면>" (예: Mama_S02) 이 있으면 그 자리로 옮겨서 보임
--  표의 값 "home" = 처음 찍은 자리, "free" = 그대로(미니게임이 움직임), 그 밖의 문자열 = 그 Points 자리
--  표에 없는 장면 = 숨김. 표 자체가 없는 NPC = 항상 보임
local State = nil
local function stage(model, s)
	local staging = Config.NpcStaging and Config.NpcStaging[s.key]
	if not staging or not (model.Parent and model.Parent.Name == "NPC") then
		return true
	end
	State = State or require(script.Parent.State)
	local scene = State.scene
	if s.home == nil then
		s.home = model:GetPivot()
	end
	if scene == s.scene then
		return s.shown
	end
	s.scene = scene
	local World = require(script.Parent.World)
	local where = scene and World.find("Points", s.key .. "_" .. scene)
	local rule = scene and staging[scene]
	local at = type(rule) == "table" and rule.at or rule
	local target = nil
	if where then
		target = where
	elseif at == "home" then
		target = s.home
	elseif type(at) == "string" and at ~= "free" then
		target = World.find("Points", at)
	end
	s.wander = (not where and type(rule) == "table" and rule.wander) and rule or nil
	-- 표에 facing("back" 등)·sit(앉은 높이)이 있으면 그대로 (시험실 아이들 뒷모습)
	s.force = type(rule) == "table" and rule.facing or nil
	s.sit = type(rule) == "table" and rule.sit or nil
	s.wtarget = nil
	s.shown = (where ~= nil) or (rule ~= nil)
	if typeof(target) == "CFrame" then
		model:PivotTo(target)
	elseif target then
		-- 마커 바닥 위에 NPC 발이 오도록
		local floorY = target.Position.Y - target.Size.Y / 2
		local pivot = model:GetPivot()
		local bb, size = model:GetBoundingBox()
		local up = pivot.Position.Y - (bb.Position.Y - size.Y / 2)
		-- 마커가 보는 방향을 따름 (예: 시험실 아이들은 앞을 봐서 쿼터뷰에선 뒷모습)
		local look = target.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		local rot = look.Magnitude > 0.1 and CFrame.lookAt(Vector3.zero, look) or (pivot - pivot.Position)
		model:PivotTo(CFrame.new(target.Position.X, floorY + up, target.Position.Z) * rot)
	end
	s.last = nil
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false -- NPC 몸통은 표시용 (숨겼을 때 투명 벽이 되지 않게)
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = s.shown
		end
	end
	return s.shown
end

local function step(dt)
	local cam = workspace.CurrentCamera
	for model, s in pairs(active) do
		if not model.Parent then
			continue
		end
		hideBody(model)
		local shown = stage(model, s) and s.dismissed ~= s.scene
		-- 카메라 바로 앞(미니게임 정면 카메라 등)에 있으면 화면을 가리므로 숨김
		if shown and (model:GetPivot().Position - cam.CFrame.Position).Magnitude < (Config.NpcHideNearCamera or 9) then
			shown = false
		end
		s.shownNow = shown
		s.card.SurfaceGui.Enabled = shown
		if not shown then
			continue
		end
		-- 지정한 곳으로 걸어오기 (대화 중 아이들이 모여들 때)
		if s.goto then
			local pv = model:GetPivot()
			local pos = pv.Position
			local flat = Vector3.new(s.goto.X - pos.X, 0, s.goto.Z - pos.Z)
			if flat.Magnitude < 0.6 then
				s.goto = nil
				s.force = (not s.afterGoto) and "front" or nil
				s.wander = s.afterGoto
				s.wcenter = nil
			else
				local step = flat.Unit * math.min(flat.Magnitude, (Config.NpcGatherSpeed or 12) * dt)
				local bb, size = model:GetBoundingBox()
				local up = pos.Y - (bb.Position.Y - size.Y / 2)
				local np = Vector3.new(pos.X + step.X, s.goto.Y + up, pos.Z + step.Z)
				model:PivotTo(CFrame.lookAt(np, np + flat))
			end
		elseif s.follow then
			local r = require(script.Parent.World).root()
			if r then
				local pv = model:GetPivot()
				local pos = pv.Position
				local flat = Vector3.new(r.Position.X - pos.X, 0, r.Position.Z - pos.Z)
				local keep = Config.NpcFollowGap or 4.5
				if flat.Magnitude > keep then
					local speed = math.clamp((flat.Magnitude - keep) * 3, 6, Config.NpcFollowSpeed or 20)
					local step = flat.Unit * math.min(flat.Magnitude - keep, speed * dt)
					-- 높이는 엠마 발 높이에 맞춤 (계단·경사)
					local hum = r.Parent:FindFirstChildOfClass("Humanoid")
					local footY = r.Position.Y - r.Size.Y / 2 - (hum and hum.HipHeight or 2)
					local bb, size = model:GetBoundingBox()
					local up = pv.Position.Y - (bb.Position.Y - size.Y / 2)
					local np = Vector3.new(pos.X + step.X, footY + up, pos.Z + step.Z)
					model:PivotTo(CFrame.lookAt(np, np + flat))
				end
			end
		elseif s.wander then
			local pv = model:GetPivot()
			local pos = pv.Position
			if not s.wcenter or s.wscene ~= s.scene then
				s.wcenter, s.wscene = pos, s.scene
			end
			s.wt = (s.wt or 0) - dt
			local flat = s.wtarget and Vector3.new(s.wtarget.X - pos.X, 0, s.wtarget.Z - pos.Z)
			if not s.wtarget or s.wt <= 0 or flat.Magnitude < 1 then
				local a, r = math.random() * math.pi * 2, math.random() * s.wander.wander
				s.wtarget = s.wcenter + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				-- 걷는 아이는 가끔 멈춰 섬
				s.wpause = (s.wander.speed or 6) < 8 and math.random() < 0.35
				s.wt = 1.5 + math.random() * 2.5
			elseif not s.wpause then
				local step = flat.Unit * math.min(flat.Magnitude, (s.wander.speed or 6) * dt)
				model:PivotTo(CFrame.lookAt(pos + step, pos + step + flat))
			end
		end
		local cf, size = model:GetBoundingBox()
		local pos = cf.Position
		local feet = Vector3.new(pos.X, pos.Y - size.Y / 2, pos.Z)
		local moved = s.last and (Vector3.new(feet.X, 0, feet.Z) - Vector3.new(s.last.X, 0, s.last.Z)) or Vector3.zero
		s.last = feet
		local speed = dt > 0 and moved.Magnitude / dt or 0
		local moving = speed > 0.5
		if moving then
			s.facing = dirName(moved)
			s.t += dt * (s.cfg.fps or 10) * math.clamp(speed / 10, 0.6, 1.8)
			s.bob += dt * 9
		else
			local look = model:GetPivot().LookVector
			look = Vector3.new(look.X, 0, look.Z)
			if look.Magnitude > 0.1 then
				s.facing = dirName(look)
			end
			s.t = 0
			s.bob = 0
		end
		if s.force then
			s.facing = s.force
		end
		local sheet = s.cfg.sheets[s.facing]
		if sheet.image == "" then
			sheet = s.cfg.sheets.front
		end
		local i = moving and (math.floor(s.t) % sheet.count) or 0
		s.img.Image = sheet.image
		s.img.ImageRectSize = Vector2.new(sheet.cell, sheet.cell)
		s.img.ImageRectOffset = Vector2.new((i % sheet.cols) * sheet.cell, math.floor(i / sheet.cols) * sheet.cell)
		-- 판자: 발 위치에 세우고 카메라 쪽(수평)을 보게 + 살짝 뒤로 기울임 (엠마와 같은 방식)
		-- 앉은 아이는 조금 작게 (책상·의자와 크기 맞춤)
		local wantSize = s.sit and (s.cfg.size * (Config.NpcSitScale or 0.8)) or s.cfg.size
		if s.card.Size.Y ~= wantSize.Y then
			s.card.Size = Vector3.new(wantSize.X, wantSize.Y, 0.05)
		end
		local bottom = feet + Vector3.new(0, math.abs(math.sin(s.bob)) * (Config.SpriteBob or 0) * 0.6 - (s.sit and (Config.NpcSitDrop or 0.9) or 0), 0)
		local toCam = cam.CFrame.Position - bottom
		toCam = Vector3.new(toCam.X, 0, toCam.Z)
		if toCam.Magnitude > 0.01 then
			local h = s.card.Size.Y
			s.card.CFrame = CFrame.lookAt(bottom, bottom + toCam) * CFrame.Angles(math.rad(Config.SpriteTilt or 12), 0, 0) * CFrame.new(0, h / 2, 0)
		end
	end
end

local function scan(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Model") then
			N.attach(d)
		end
	end
end


-- 미리보기 (플레이 중 F3): 그림이 있는 NPC를 엠마 주변에 세우고 원을 그리며 걷게 함. 다시 F3이면 치움
local preview = nil
local function togglePreview()
	if preview then
		preview.folder:Destroy()
		preview.conn:Disconnect()
		preview = nil
		return
	end
	local char = game:GetService("Players").LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "GF_NpcPreview"
	folder.Parent = workspace
	local center = hrp.Position
	local hum = char:FindFirstChildOfClass("Humanoid")
	local floorY = center.Y - (hum and hum.HipHeight or 2) - hrp.Size.Y / 2
	local list = {}
	local keys = {}
	for key in pairs(Config.NpcSprites or {}) do
		table.insert(keys, key)
	end
	table.sort(keys)
	for i, key in ipairs(keys) do
		local m = Instance.new("Model")
		m.Name = Config.NpcSprites[key].names[1]
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Transparency = 1
		p.Size = Vector3.new(2, 5, 2)
		p.Parent = m
		m.PrimaryPart = p
		m.Parent = folder
		table.insert(list, { m = m, a = (i - 1) / #keys * math.pi * 2 })
		if not N.hasSprite(m.Name) then
			warn("[GF] " .. key .. " 그림 ID가 아직 없어서 미리보기에 안 보입니다")
		end
	end
	local t = 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		for i, e in ipairs(list) do
			-- 3초 걷고 1.5초 멈추기 반복 (멈춘 모습도 확인)
			local phase = (t + i) % 4.5
			if phase < 3 then
				e.a += dt * 0.6
			end
			local pos = center + Vector3.new(math.cos(e.a) * 9, 0, math.sin(e.a) * 9)
			pos = Vector3.new(pos.X, floorY + 2.5, pos.Z)
			local tangent = Vector3.new(-math.sin(e.a), 0, math.cos(e.a))
			e.m:PivotTo(CFrame.lookAt(pos, pos + tangent))
		end
	end)
	preview = { folder = folder, conn = conn }
end

function N.start()
	scan(workspace)
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(N.attach, d)
		end
	end)
	RunService.RenderStepped:Connect(step)
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F3 then
			togglePreview()
		end
	end)
end

return N
