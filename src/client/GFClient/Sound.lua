-- Sound : BGM·효과음. Config.Sounds 에 ID가 비어 있으면 아무 소리도 안 난다 (에셋 오면 ID만 채우기)
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = require(script.Parent.Config)

local S = {}
local current = nil
local currentName = nil

local function make(id, volume, looped)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.Looped = looped or false
	s.Parent = SoundService
	return s
end

-- 효과음 한 번 재생
function S.play(name)
	local id = Config.Sounds.SFX[name]
	if not id or id == "" then
		return
	end
	local s = make(id, Config.Sounds.SfxVolume)
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

-- 배경음 바꾸기 (같은 곡이면 그대로). name = nil 이면 끄기
function S.bgm(name)
	if name == currentName then
		return
	end
	currentName = name
	if current then
		local old = current
		TweenService:Create(old, TweenInfo.new(1.5), { Volume = 0 }):Play()
		task.delay(1.6, function()
			old:Destroy()
		end)
		current = nil
	end
	local id = name and Config.Sounds.BGM[name]
	if not id or id == "" then
		return
	end
	current = make(id, 0, true)
	current:Play()
	TweenService:Create(current, TweenInfo.new(1.5), { Volume = Config.Sounds.BgmVolume }):Play()
end

return S
