-- Main : 게임 시작점 (LocalScript). 이동·카메라를 켜고 DAY X 장면을 순서대로 실행한다.
local Players = game:GetService("Players")

local GF = script.Parent
local Config = require(GF.Config)
local Movement = require(GF.Movement)
local Cam = require(GF.CameraController)
local Scenes = require(GF.Scenes)

local player = Players.LocalPlayer
local char = player.Character or player.CharacterAdded:Wait()
char:WaitForChild("HumanoidRootPart")

Movement.start()
Cam.start()
task.wait(1)

-- 에러가 나면 Output 창에 원인과 줄 번호를 자세히 출력
local ok, err = xpcall(function()
	Scenes.run(Config.DebugStartScene)
end, function(e)
	return tostring(e) .. "\n" .. debug.traceback()
end)
if not ok then
	warn("[GF] 장면 실행 중 오류:\n" .. err)
end
