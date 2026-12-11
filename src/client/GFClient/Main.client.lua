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

Scenes.run(Config.DebugStartScene)
