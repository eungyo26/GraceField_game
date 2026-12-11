-- Main : 게임 시작점 (LocalScript). 이동·카메라를 켜고 DAY X 장면을 순서대로 실행한다.
local Players = game:GetService("Players")

local GF = script.Parent
local Config = require(GF.Config)
local Movement = require(GF.Movement)
local Cam = require(GF.CameraController)
local Scenes = require(GF.Scenes)

local player = Players.LocalPlayer

-- 예전 프로토타입 스크립트(GraceField*, EmmaVisual*)가 남아 있으면 이 클라이언트에서 꺼 버린다
local function disableOld(container)
	if not container then
		return
	end
	for _, s in ipairs(container:GetDescendants()) do
		if (s:IsA("LocalScript") or s:IsA("Script")) and not s:IsDescendantOf(GF)
			and (s.Name:match("^GraceField") or s.Name:match("^EmmaVisual")) then
			s.Disabled = true
			warn("[GF] 예전 스크립트를 껐어요: " .. s:GetFullName() .. " (Studio에서 지워 주세요)")
		end
	end
end
disableOld(player:FindFirstChild("PlayerScripts"))
disableOld(player:FindFirstChild("PlayerGui"))
local pg = player:FindFirstChild("PlayerGui")
if pg then
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Name ~= "GF_UI" and g.Name:match("^GraceField") then
			g.Enabled = false
		end
	end
end
local char = player.Character or player.CharacterAdded:Wait()
char:WaitForChild("HumanoidRootPart")

Movement.start()
Cam.start()
task.wait(1)

-- 예전 프로토타입이 맵에 남긴 상호작용 버튼(ProximityPrompt)은 끈다. 우리 것은 이름이 GF_Prompt
local function muteOldPrompt(d)
	if d:IsA("ProximityPrompt") and d.Name ~= "GF_Prompt" then
		d.Enabled = false
	end
end
for _, d in ipairs(workspace:GetDescendants()) do
	muteOldPrompt(d)
end
workspace.DescendantAdded:Connect(muteOldPrompt)

-- 배치 도구 (F2). PlaceMode면 장면을 시작하지 않고 바로 연다
local Placer = require(GF.Placer)
if Config.PlaceMode then
	Placer.open()
	print("[GF] 배치 모드: 장면 진행 없이 배치 도구만 켭니다 (Config.PlaceMode = false 로 끄기)")
	return
end

-- 에러가 나면 Output 창에 원인과 줄 번호를 자세히 출력
local ok, err = xpcall(function()
	Scenes.run(Config.DebugStartScene)
end, function(e)
	return tostring(e) .. "\n" .. debug.traceback()
end)
if not ok then
	warn("[GF] 장면 실행 중 오류:\n" .. err)
end
