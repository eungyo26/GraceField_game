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
	TweenService:Create(cc, t, { TintColor = p.Tint, Saturation = p.Saturation, Brightness = p.Exposure }):Play()
end

return A
