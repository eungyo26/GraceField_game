-- TripTimer : S06 출발 ~ S08 노먼에게 복귀까지 10분 왕복 타이머 (피그마 S06-01 / S07-02 상단 HUD)
-- 600초 이내: 초록 '정시' 칩 + 남은 시간 / 넘으면: 빨간 '지연' 칩 + 초과 시간(+mm:ss)
-- 일시정지 중에도 계속 흐른다 (피그마 SYS-03 노트).

local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local FigmaScreen = require(script.Parent.FigmaScreen)

local TripTimer = {}
local LIMIT = Config.LibraryTimeLimit or 600
local AREA = { 770, 18, 380, 80 } -- 화면 위쪽 가운데 타이머 칸
local GREEN, ORANGE, RED = Color3.fromHex("6F9A7A"), Color3.fromHex("E8913F"), Color3.fromHex("D9573F")

local onTime, late, onBar, lateBar
local function build()
	if onTime then
		return
	end
	onTime = FigmaScreen.new("s06_timer", { name = "GF_TripTimer", displayOrder = 9, dim = false })
	onTime:only({ AREA }):hideExamples()
	onBar = onTime:fill({ 904, 53, 200, 8 }, GREEN, nil, 4)
	late = FigmaScreen.new("s07_morse", { name = "GF_TripTimerLate", displayOrder = 9, dim = false })
	late:only({ AREA }):hideExamples()
	lateBar = late:fill({ 914, 53, 200, 8 }, RED, nil, 4)
	lateBar.set(1)
end

local state = { running = false, start = 0, elapsed = 0 }
TripTimer.state = state

local function mmss(s)
	s = math.max(0, math.floor(s))
	return ("%02d:%02d"):format(s // 60, s % 60)
end

local function render(elapsed, stopped)
	local over = elapsed > LIMIT
	onTime.gui.Enabled = not over
	late.gui.Enabled = over
	if not over then
		onTime:setText("07:42", mmss(LIMIT - elapsed))
		onTime:setText("남은 시간", stopped and "왕복 기록" or "남은 시간")
		if stopped then
			onTime:setText("07:42", mmss(elapsed))
		end
		onTime:setText("정시 · 10:00 이내", stopped and "정지 · 판정 중" or "정시 · 10:00 이내")
		onTime:setText("경과 258초 / 600초 · 예시", ("경과 %d초 / %d초"):format(math.floor(elapsed), LIMIT))
		local left = 1 - elapsed / LIMIT
		onBar.set(left)
		onBar.bar.BackgroundColor3 = left <= 0.1 and ORANGE or GREEN
	else
		late:setText("07:42", "+" .. mmss(elapsed - LIMIT))
		late:setText("경과 258초 / 600초 · 예시", ("경과 %d초 / %d초"):format(math.floor(elapsed), LIMIT))
	end
end

function TripTimer.elapsed()
	if state.running then
		return os.clock() - state.start
	end
	return state.elapsed
end

local conn
function TripTimer.start(offset)
	build()
	state.running = true
	state.start = os.clock() - (offset or 0)
	if conn then
		conn:Disconnect()
	end
	local acc = 0
	conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		render(os.clock() - state.start, false)
	end)
	render(0, false)
end

-- 멈추고 경과 초를 돌려줌 (화면은 '판정 중'으로 남음)
function TripTimer.stop()
	state.elapsed = TripTimer.elapsed()
	state.running = false
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if onTime then
		render(state.elapsed, true)
	end
	return state.elapsed
end

function TripTimer.hide()
	if onTime then
		onTime.gui.Enabled = false
		late.gui.Enabled = false
	end
end

function TripTimer.isLate()
	return TripTimer.elapsed() > LIMIT
end

return TripTimer
