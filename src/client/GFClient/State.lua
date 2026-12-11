-- State : 수치·플래그·아이템·노트·결과를 관리한다.
-- 원칙: 수치는 0~100 제한, 소수 둘째 자리 유지, 같은 적용 키는 한 번만 반영.

local Config = require(script.Parent.Config)

local State = {}
State.Changed = Instance.new("BindableEvent") -- 아무 값이나 바뀌면 발생

local function round2(x)
	return math.floor(x * 100 + 0.5) / 100
end

function State.reset()
	State.stats = table.clone(Config.StatsInit)
	State.flags = {}
	State.items = { milk = 28, straw = 28, branch = 0, scissors = 0, boat = 0 }
	State.applied = {}
	State.notes = {}
	State.results = {}
	State.Changed:Fire()
end

function State.addStat(name, delta)
	local v = State.stats[name]
	if v == nil then
		warn("[State] 알 수 없는 수치:", name)
		return
	end
	State.stats[name] = round2(math.clamp(v + delta, 0, 100))
	State.Changed:Fire()
end

function State.setStat(name, value)
	State.stats[name] = round2(math.clamp(value, 0, 100))
	State.Changed:Fire()
end

-- key: 중복 방지용 적용 키 (예: "S03_EXAM"), deltas: { intellect = 0.24, ... }
function State.applyOnce(key, deltas)
	if State.applied[key] then
		return false
	end
	State.applied[key] = true
	for name, d in pairs(deltas or {}) do
		State.addStat(name, d)
	end
	return true
end

function State.activity(key, activityName)
	return State.applyOnce(key, Config.Activity[activityName])
end

function State.addItem(name, n)
	State.items[name] = math.max(0, (State.items[name] or 0) + n)
	State.Changed:Fire()
end

function State.item(name)
	return State.items[name] or 0
end

function State.setFlag(name, value)
	State.flags[name] = (value == nil) and true or value
	State.Changed:Fire()
end

function State.flag(name)
	return State.flags[name]
end

-- 노트에 기록 추가 (같은 id는 한 번만)
function State.addNote(id, title, body)
	for _, n in ipairs(State.notes) do
		if n.id == id then
			return
		end
	end
	table.insert(State.notes, { id = id, title = title, body = body })
	State.Changed:Fire()
end

function State.setResult(name, value)
	State.results[name] = value
	State.Changed:Fire()
end

State.reset()
return State
