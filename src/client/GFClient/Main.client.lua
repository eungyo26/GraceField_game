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
local okNpc, errNpc = pcall(function()
	require(GF.NpcSprites).start()
end)
if not okNpc then
	warn("[GF] NPC 그림 시작 실패: " .. tostring(errNpc))
end
task.wait(1)

-- 맵에 있던 기존 3D 사람 모델 제거 (내 화면에서만, 플레이스 파일은 그대로)
-- 남기는 것: 플레이어 캐릭터, 2D 그림이 있는 이름(마마·레오·노먼·레아 → 그림으로 바뀜), GF 폴더 안 모델(게임 진행용)
if Config.RemoveOld3DCharacters ~= false then
	local NpcSprites = require(GF.NpcSprites)
	local gfFolder = workspace:FindFirstChild("GF")
	local removed = 0
	local function remove3D(m)
		if not m:IsA("Model") or not m.Parent then
			return
		end
		if not m:FindFirstChildOfClass("Humanoid") then
			return
		end
		if Players:GetPlayerFromCharacter(m) then
			return
		end
		if NpcSprites.hasSprite(m.Name) then
			return
		end
		gfFolder = gfFolder or workspace:FindFirstChild("GF")
		if gfFolder and m:IsDescendantOf(gfFolder) then
			return
		end
		removed += 1
		m:Destroy()
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		remove3D(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		task.defer(remove3D, d)
	end)
	print("[GF] 기존 3D 캐릭터 " .. removed .. "개 제거")
end

-- 예전 프로토타입이 맵에 남긴 상호작용 버튼(ProximityPrompt)은 끈다. 우리 것은 이름이 GF_Prompt
-- 문 열기 같은 맵 기능은 살리고, NPC(사람 모델)에 붙은 대화 버튼만 끈다
local function muteOldPrompt(d)
	if not d:IsA("ProximityPrompt") or d.Name == "GF_Prompt" then
		return
	end
	local m = d:FindFirstAncestorOfClass("Model")
	local isNpc = false
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			isNpc = true
			break
		end
		m = m:FindFirstAncestorOfClass("Model")
	end
	local text = (d.ActionText or "") .. " " .. (d.ObjectText or "")
	if isNpc or text:find("대화") or text:lower():find("talk") then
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
