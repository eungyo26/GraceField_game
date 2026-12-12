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

-- 실내에서는 지붕을 숨겨서 햇빛이 그대로 쏟아지므로 노출을 낮춤 (2층이 너무 밝은 문제)
local indoor = false
local current = nil
local function apply(seconds)
	local p = current or Config.Atmosphere.Day
	local t = TweenInfo.new(seconds or 0.6, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, t, {
		ExposureCompensation = indoor and (p.IndoorExposure or look.IndoorExposure or -0.6) or (p.OutdoorExposure or 0),
		Brightness = p.Brightness * (indoor and (look.IndoorBrightness or 0.6) or 1),
	}):Play()
end
function A.setIndoor(on)
	indoor = on
	apply(0.6)
end

-- scene: "S01" 등. Config.Clock 에 시간, Config.Atmosphere 에 분위기 프리셋
function A.set(scene, seconds)
	local hour = Config.Clock[scene]
	if not hour then
		return
	end
	local presetName = (Config.AtmosphereByScene or {})[scene] or "Day"
	local p = Config.Atmosphere[presetName]
	local t = TweenInfo.new(seconds or 2, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, t, {
		ClockTime = hour,
		Brightness = p.Brightness,
		Ambient = p.Ambient,
		OutdoorAmbient = p.OutdoorAmbient,
	}):Play()
	TweenService:Create(cc, t, { TintColor = p.Tint, Saturation = p.Saturation, Brightness = p.Exposure, Contrast = p.Contrast or 0 }):Play()
	if p.ColorShift then
		TweenService:Create(Lighting, t, { ColorShift_Top = p.ColorShift }):Play()
	end
	current = p
	-- 맵에 원래 있던 밤 전용 색보정(차가운 톤)은 밤에만 켬 (낮의 따뜻한 톤과 섞이지 않게)
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("ColorCorrectionEffect") and e ~= cc and string.find(e.Name, "Night") then
			e.Enabled = presetName == "Night"
		end
	end
	task.delay(seconds or 2, function()
		if current == p then
			apply(0.6)
		end
	end)
end

return A
