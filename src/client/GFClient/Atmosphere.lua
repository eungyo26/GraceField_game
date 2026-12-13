-- Atmosphere : 장면별 시간대 조명 (아침 → 낮 → 저녁 → 밤). 부드럽게 바뀐다.
-- 값은 Config.Atmosphere 에서 조정
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Config = require(script.Parent.Config)

local A = {}

local cc = Lighting:FindFirstChild("GF_ColorCorrection")
if not cc then
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "GF_ColorCorrection"
	cc.Parent = Lighting
end

-- 2D 그림이 하얗게 번지지 않게: 우리 블룸은 안 만들고, 맵 블룸도 약하게
local old = Lighting:FindFirstChild("GF_Bloom")
if old then
	old:Destroy()
end
for _, e in ipairs(Lighting:GetChildren()) do
	if e:IsA("BloomEffect") then
		e.Intensity = math.min(e.Intensity, (Config.LightingLook or {}).MaxBloom or 0.15)
		e.Threshold = math.max(e.Threshold, 2)
	end
end
-- 따뜻하고 부드러운 그림자 (피그마 톤)
local look = Config.LightingLook or {}
Lighting.ShadowSoftness = look.ShadowSoftness or 0.4
Lighting.EnvironmentSpecularScale = look.EnvironmentSpecularScale or 0.35
Lighting.EnvironmentDiffuseScale = look.EnvironmentDiffuseScale or 0.6

-- 시간이 흐르는 조명: 게임 시계(hour)가 장면 사이에서 계속 흐르고, 조명도 시각에 맞춰 섞임
--  · 장면이 바뀌면 그 장면 시각(Config.Clock)으로 2초 동안 빠르게 감음
--  · 장면 안에서는 Config.TimeFlow.MinutesPerSecond 속도로 흐르다가 다음 장면 시각 직전에서 멈춤
--  · 조명은 Config.TimeFlow.Keys (시각 → 프리셋) 사이를 보간
local RunService = game:GetService("RunService")
local flow = Config.TimeFlow or {}
local KEYS = flow.Keys or { { 0, "Night" }, { 5.5, "Night" }, { 7, "Morning" }, { 10, "Day" }, { 16, "Day" }, { 18, "Evening" }, { 20, "Night" }, { 24, "Night" } }

local indoor = false
local hour = nil
local goalHour = nil -- 장면 바뀔 때 감아 갈 시각
local capHour = nil -- 이 장면에서 넘지 않을 시각
local presetName = nil

local function lerpN(a, b, t)
	return a + (b - a) * t
end
local function blend(h)
	h = h % 24
	for i = 1, #KEYS - 1 do
		local k1, k2 = KEYS[i], KEYS[i + 1]
		if h >= k1[1] and h <= k2[1] then
			local t = k2[1] > k1[1] and (h - k1[1]) / (k2[1] - k1[1]) or 0
			t = t * t * (3 - 2 * t)
			local a, b = Config.Atmosphere[k1[2]], Config.Atmosphere[k2[2]]
			local out = {}
			for key, va in pairs(a) do
				local vb = b[key]
				if typeof(va) == "number" and typeof(vb) == "number" then
					out[key] = lerpN(va, vb, t)
				elseif typeof(va) == "Color3" and typeof(vb) == "Color3" then
					out[key] = va:Lerp(vb, t)
				else
					out[key] = va
				end
			end
			return out, (t < 0.5 and k1[2] or k2[2])
		end
	end
	return Config.Atmosphere.Day, "Day"
end

local function applyHour(h)
	local p, name = blend(h)
	Lighting.ClockTime = h % 24
	Lighting.Brightness = p.Brightness * (indoor and (look.IndoorBrightness or 0.6) or 1)
	Lighting.Ambient = p.Ambient
	Lighting.OutdoorAmbient = p.OutdoorAmbient
	Lighting.ExposureCompensation = indoor and (p.IndoorExposure or look.IndoorExposure or -0.6) or (p.OutdoorExposure or 0)
	if p.ColorShift then
		Lighting.ColorShift_Top = p.ColorShift
	end
	cc.TintColor = p.Tint
	cc.Saturation = p.Saturation
	cc.Brightness = p.Exposure
	cc.Contrast = p.Contrast or 0
	if name ~= presetName then
		presetName = name
		-- 맵에 원래 있던 밤 전용 색보정(차가운 톤)은 밤에만 켬
		for _, e in ipairs(Lighting:GetChildren()) do
			if e:IsA("ColorCorrectionEffect") and e ~= cc and string.find(e.Name, "Night") then
				e.Enabled = name == "Night" and Config.UseMapNightColor == true -- 맵의 밤 색보정은 너무 어두워서 기본은 끔
			end
		end
	end
	-- 밤에는 엠마 주변에 은은한 빛 (방이 까맣게 안 보이게)
	local night = 0
	local hh = h % 24
	if hh >= 19 or hh < 5 then
		night = math.clamp((hh >= 19 and (hh - 19) or 1) / 1.5, 0, 1)
	end
	local char = game:GetService("Players").LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		-- 머리 위 높은 곳에 넓고 약한 빛을 둬서 방 전체가 은은하게 밝아 보이게
		local att = root:FindFirstChild("GF_NightLightAtt")
		if not att then
			att = Instance.new("Attachment")
			att.Name = "GF_NightLightAtt"
			att.Position = Vector3.new(0, (Config.NightLight or {}).Height or 9, 0)
			att.Parent = root
		end
		local pl = att:FindFirstChild("GF_NightLight")
		if not pl then
			pl = Instance.new("PointLight")
			pl.Name = "GF_NightLight"
			pl.Color = Color3.fromRGB(255, 214, 160)
			pl.Shadows = false
			pl.Parent = att
		end
		pl.Range = (Config.NightLight or {}).Range or 40
		pl.Brightness = night * ((Config.NightLight or {}).Brightness or 0.7) -- 실내·복도·실외 같은 밝기(밤 조명 통일)
		pl.Enabled = night > 0.01
	end
	pcall(function()
		require(script.Parent.HUD).setHour(h)
	end)
end

function A.setIndoor(on)
	indoor = on
end

-- 지금 게임 시각 (없으면 nil)
function A.hour()
	return hour
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	if not hour then
		return
	end
	if goalHour then
		-- 장면 시각으로 빠르게 감기 (2초)
		local step = math.max(0.05, math.abs(goalHour - hour)) * dt / 2 * 3
		if math.abs(goalHour - hour) <= step then
			hour = goalHour
			goalHour = nil
		else
			hour += (goalHour > hour and 1 or -1) * step
		end
	elseif not flow.Off then
		local nextH = capHour or hour
		hour = math.min(nextH, hour + (flow.MinutesPerSecond or 0.5) / 60 * dt)
	end
	acc += dt
	if acc >= 0.1 or goalHour then
		acc = 0
		applyHour(hour)
	end
end)

-- scene: "S01" 등. Config.Clock 에 장면 시작 시각
function A.set(scene, seconds)
	local h = Config.Clock[scene]
	if not h then
		return
	end
	-- 다음 장면 시각 = 이 장면에서 흘러갈 수 있는 끝 (조금 못 미치게)
	local nextH = nil
	for _, v in pairs(Config.Clock) do
		if v > h and (not nextH or v < nextH) then
			nextH = v
		end
	end
	capHour = nextH and (nextH - 0.05) or (h + (flow.LastSceneHours or 1))
	if not hour then
		hour = h
		applyHour(h)
	elseif h > hour then
		goalHour = h
	end
end

return A
