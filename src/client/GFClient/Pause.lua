-- Pause : 일시정지 메뉴 (피그마 SYS-03). Esc(또는 P)로 열고 닫는다.
-- 게임 시간은 멈추지 않는다. 10분 왕복 타이머가 도는 중이면 위에 안내가 뜬다.

local FigmaScreen = require(script.Parent.FigmaScreen)
local EscStack = require(script.Parent.EscStack)
local TripTimer = require(script.Parent.TripTimer)
local State = require(script.Parent.State)
local Config = require(script.Parent.Config)

local Pause = {}
local screen, notice
local open = false
local popEsc
local tick = 0

local function hud()
	return require(script.Parent.HUD)
end

local function build()
	if screen then
		return
	end
	screen = FigmaScreen.new("pause", { name = "GF_Pause", displayOrder = 20 })
	screen:hideExamples()
	notice = screen:group({ 690, 235, 540, 76 })
	screen:button("sys/PauseMenuButton · 계속하기", function()
		Pause.close()
	end)
	screen:button("sys/PauseMenuButton · 조작 안내", function()
		hud().toast("objective", "WASD 이동 · Shift 달리기 · C 웅크리기 · E 상호작용 · I 인벤토리 · N 노트 · X 닫기 · P 일시정지", 5)
	end)
	screen:button("sys/PauseMenuButton · 설정", function()
		hud().toast("denied", "설정 화면은 준비 중이에요", 2)
	end)
	screen:button("sys/PauseMenuButton · 타이틀로 돌아가기", function()
		hud().toast("denied", "데모에서는 타이틀로 돌아갈 수 없어요", 2)
	end)
	screen:button("Key · Esc", function()
		Pause.close()
	end)
end

local function refresh()
	local scene = State.scene or "S01"
	local place = (Config.UI.PlaceByScene or {})[scene] or ""
	screen:setText("Sub", ("DAY X · 준비의 하루 — %s %s"):format(scene, place), 2)
	local running = TripTimer.state.running
	notice.set(running)
	-- 안내 띠는 카드와 같은 그림 조각에 붙어 있어서, 타이머가 안 돌 때는 윗부분을 잘라 숨김
	local art = screen.artLayer:FindFirstChild("Art1")
	if art then
		local cut = running and 0 or 80
		art.ImageRectOffset = Vector2.new(0, cut)
		art.ImageRectSize = Vector2.new(583, 637 - cut)
		art.Position = UDim2.fromOffset(669, 239 + cut)
		art.Size = UDim2.fromOffset(583, 637 - cut)
	end
	if running then
		local e = TripTimer.elapsed()
		local s = math.floor(e)
		screen:setText("Time", ("%02d:%02d"):format(s // 60, s % 60))
		screen:setText("Caption", "경과 / 10:00")
		screen:setText("Sub", "일시정지 중에도 왕복 시간에 포함돼요 · 600초 초과 시 지연", 1)
	end
end

function Pause.isOpen()
	return open
end

function Pause.open()
	if open then
		return
	end
	build()
	open = true
	refresh()
	screen:show(0.2)
	require(script.Parent.Movement).lock()
	popEsc = EscStack.push(Pause.close)
	tick += 1
	local my = tick
	task.spawn(function()
		while open and my == tick do
			task.wait(0.5)
			if open and my == tick then
				refresh()
			end
		end
	end)
end

function Pause.close()
	if not open then
		return
	end
	open = false
	screen:hide()
	if popEsc then
		popEsc()
		popEsc = nil
	end
	require(script.Parent.Movement).unlock()
end

EscStack.fallback = Pause.open
return Pause
