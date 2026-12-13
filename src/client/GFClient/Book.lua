-- Book : 생활 기록장의 '지도'(MAP-01/02)·'정보'(INFO-01) 탭. 인벤토리 상단 탭과 이어진다.
-- 정보: 민첩성·지력 게이지와 레벨, 마마의 의심도, 만든 아이템, 퀘스트 목록 (State·UI.quest 값)
-- 지도: 하우스 외부/내부 두 장. 장면에 맞는 쪽을 먼저 보여 줌 (지도 그림·핀은 피그마 그대로)

local FigmaScreen = require(script.Parent.FigmaScreen)
local EscStack = require(script.Parent.EscStack)
local State = require(script.Parent.State)
local Config = require(script.Parent.Config)

local Book = {}
local screens = {}
local current = nil -- "info" | "map_out" | "map_in"
local popEsc
local GREEN, ORANGE, RED = Color3.fromHex("6F9A7A"), Color3.fromHex("E8913F"), Color3.fromHex("D9573F")
local PAPER = "FFFDF7"
local OUTDOOR = { S04 = true, S05 = true, S06 = true, S08 = true }

local function UI()
	return require(script.Parent.UI)
end

local function level(v)
	return math.clamp(math.floor((v or 0) / 20) + 1, 1, 5)
end

---------------------------------------------------------------- 정보
local info = {}
local function buildInfo(s)
	s:hideExamples()
	-- 그림에 그려진 예시 아이템(연필·책·랜턴)은 덮고 실제 제작품을 얹음
	local slots = s:rectsNamed("Slot · 종이 칸 (9-Slice)")
	info.slotImg = {}
	for i, r in ipairs(slots) do
		s:cover({ r[1] + 8, r[2] + 8, r[3] - 16, r[4] - 16 }, PAPER, 6)
		info.slotImg[i] = s:image({ r[1] + 22, r[2] + 22, 52, 52 }, "")
	end
	s:cover({ 463, 343, 388, 10 }, "EADFC8", 5)
	s:cover({ 463, 418, 387, 10 }, "EADFC8", 5)
	s:cover({ 293, 571, 635, 16 }, "EADFC8", 8)
	info.agi = s:fill({ 463, 343, 388, 10 }, GREEN, nil, 5)
	info.int = s:fill({ 463, 418, 387, 10 }, GREEN, nil, 5)
	info.sus = s:fill({ 293, 571, 635, 16 }, ORANGE, nil, 8)
	-- 퀘스트 행 3개 (진행 중 2 · 완료 1)
	info.rows = {}
	local rowRects = s:rectsNamed("info/QuestRow")
	for i = 1, 3 do
		info.rows[i] = s:group(rowRects[i], true)
	end
	-- 완료 칸(제목 '완료' + 행)을 비울 때는 아래쪽 빈 도트 종이를 복사해 덮음 (도트 간격 약 38.6px × 4)
	info.doneBlank = s:patch({ 1088, 444, 684, 128 }, 0, 155)
	info.doneBlank.Visible = false
end

local function refreshInfo(s)
	local st = State.stats
	s:setText("Level", ("Lv. %d"):format(level(st.agility)), 1)
	s:setText("Level", ("Lv. %d"):format(level(st.intellect)), 2)
	info.agi.set((st.agility or 0) / 100)
	info.int.set((st.intellect or 0) / 100)
	local sus = st.suspicion or 0
	s:setText("Value", ("%d%%"):format(math.floor(sus + 0.5)))
	info.sus.set(sus / 100)
	info.sus.bar.BackgroundColor3 = sus >= 60 and RED or ORANGE
	s:setText("Hint", sus < 30 and "평소와 같아요" or sus < 60 and "조금 눈여겨보고 있어요" or sus < 80 and "의심하고 있어요" or "매우 의심하고 있어요", 1)

	-- 만든 아이템: 지금은 우유팩 보트 하나
	local made = {}
	if State.item("boat") > 0 then
		table.insert(made, { "우유팩 보트", "item_boat" })
	end
	local caps = s:labelsMatching("Caption")
	local empties = s:labelsMatching("Empty")
	for i = 1, 5 do
		local m = made[i]
		info.slotImg[i].Image = m and Config.asset("ui/inv/" .. m[2]) or ""
		if caps[i] then
			caps[i].Text = m and m[1] or "비어 있음"
		end
	end
	for _, e in ipairs(empties) do
		e.Visible = false
	end
	s:setText("Meta", ("%d개"):format(#made), 2)

	-- 퀘스트
	local q = UI().quest
	local doing, done = {}, {}
	if q.title ~= "" then
		table.insert(doing, { q.title, "현재 목표 · " .. ((Config.UI.PlaceByScene or {})[State.scene or ""] or "하우스") })
	end
	for _, step in ipairs(q.steps) do
		if step.done then
			table.insert(done, { step.text, "오늘의 준비 · 완료" })
		elseif #doing < 2 then
			table.insert(doing, { step.text, "오늘의 준비" })
		end
	end
	local titles = s:labelsMatching("Title")
	local details = s:labelsMatching("Detail")
	-- Title 순서: 1 정보 2 능력 3 의심도 4 제작 5 퀘스트 6~8 퀘스트 행
	for i = 1, 2 do
		local d = doing[i]
		info.rows[i].set(d ~= nil)
		if d then
			s:setText(titles[5 + i], d[1])
			s:setText(details[i], d[2])
		end
	end
	local last = done[#done]
	info.rows[3].set(last ~= nil)
	info.doneBlank.Visible = last == nil
	if last then
		s:setText(titles[8], "✓ " .. last[1])
		s:setText(details[3], last[2])
	end
	s:setText("진행 중", #doing > 0 and "진행 중" or "")
	s:setText("완료", last and "완료" or "")
end

---------------------------------------------------------------- 지도
local function refreshMap(s, key)
	local scene = State.scene or "S01"
	local place = (Config.UI.PlaceByScene or {})[scene] or ""
	if key == "map_out" then
		s:setText("하우스 외부 · 정원 잔디밭", "하우스 외부 · " .. place)
	else
		s:setText("하우스 내부 · 공동 침실", "하우스 내부 · " .. place)
	end
end

---------------------------------------------------------------- 공통
local function get(key)
	if screens[key] then
		return screens[key]
	end
	local s = FigmaScreen.new(key, { name = "GF_Book_" .. key, displayOrder = 12 })
	screens[key] = s
	s:button("Tab · 인벤토리", function()
		Book.close()
		require(script.Parent.Inventory).open()
	end)
	s:button("Tab · 지도", function()
		Book.open("지도")
	end)
	s:button("Tab · 정보", function()
		Book.open("정보")
	end)
	s:button("Btn · 닫기 (Esc)", function()
		Book.close()
	end)
	if key == "info" then
		buildInfo(s)
	else
		s:hideExamples()
		s:button("Area · 하우스 외부", function()
			Book.open("map_out")
		end)
		s:button("Area · 하우스 내부", function()
			Book.open("map_in")
		end)
		for _, b in ipairs({ "Btn · 확대", "Btn · 축소", "Btn · 내 위치로" }) do
			if s:rect(b) then
				s:button(b, function()
					require(script.Parent.HUD).toast("denied", "지도 확대·이동은 준비 중이에요", 2)
				end)
			end
		end
	end
	return s
end

function Book.isOpen()
	return current ~= nil
end

-- which: "정보" | "지도" | "map_out" | "map_in"
function Book.open(which)
	local key = which
	if which == "정보" then
		key = "info"
	elseif which == "지도" then
		key = OUTDOOR[State.scene or ""] and "map_out" or "map_in"
	end
	local s = get(key)
	if key == "info" then
		refreshInfo(s)
	else
		refreshMap(s, key)
	end
	if current and current ~= key then
		screens[current]:hide()
	end
	if not current then
		require(script.Parent.Movement).lock()
		popEsc = EscStack.push(Book.close)
	end
	current = key
	s:show()
end

function Book.close()
	if not current then
		return
	end
	screens[current]:hide()
	current = nil
	if popEsc then
		popEsc()
		popEsc = nil
	end
	require(script.Parent.Movement).unlock()
end

-- M 키: 지도 바로 열기 / 닫기
game:GetService("UserInputService").InputBegan:Connect(function(input, gp)
	if gp or input.KeyCode ~= Enum.KeyCode.M then
		return
	end
	if Book.isOpen() then
		Book.close()
	else
		Book.open("지도")
	end
end)

return Book
