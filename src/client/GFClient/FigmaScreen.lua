-- FigmaScreen : 피그마 화면을 그대로 띄우는 공용 모듈.
-- FigmaSpecs/<key>.lua(자동 생성)에 든 정보로 화면을 만든다.
--   images : 고정 그림 조각 (아틀라스 PNG에서 잘라 원래 자리에 배치)
--   texts  : 모든 글자 → TextLabel (이름으로 찾아 바꿀 수 있음)
--   rects  : 버튼·게이지 같은 요소의 위치 (코드에서 버튼/채움 막대를 얹을 때 사용)
--   overlays : 뒤 화면 어둡게(Dim/Scrim)
-- 좌표는 피그마 1920x1080 기준, 화면 크기에 맞춰 UIScale.
--
-- 사용 예)
--   local s = FigmaScreen.new("info", { displayOrder = 8 })
--   s:setText("Value", "35%")             -- 이름(또는 경로 일부)으로 글자 바꾸기
--   s:button("Btn · 닫기", function() s:hide() end)
--   s:show()

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)

local FigmaScreen = {}
FigmaScreen.__index = FigmaScreen

local KO = (Config.UI and Config.UI.KoreanTextBoost) or 1.35
local SANS = "rbxasset://fonts/families/BuilderSans.json"
local SERIF = "rbxasset://fonts/families/Merriweather.json"

local WEIGHT = {
	Thin = Enum.FontWeight.Thin,
	ExtraLight = Enum.FontWeight.ExtraLight,
	Light = Enum.FontWeight.Light,
	Regular = Enum.FontWeight.Regular,
	Medium = Enum.FontWeight.Medium,
	SemiBold = Enum.FontWeight.SemiBold,
	["Semi Bold"] = Enum.FontWeight.SemiBold,
	Bold = Enum.FontWeight.Bold,
	ExtraBold = Enum.FontWeight.ExtraBold,
	["Extra Bold"] = Enum.FontWeight.ExtraBold,
	Black = Enum.FontWeight.Heavy,
}
local XA = { L = Enum.TextXAlignment.Left, C = Enum.TextXAlignment.Center, R = Enum.TextXAlignment.Right, J = Enum.TextXAlignment.Left }
local YA = { T = Enum.TextYAlignment.Top, C = Enum.TextYAlignment.Center, B = Enum.TextYAlignment.Bottom }

local function hasHangul(s)
	return string.find(s, "[\234-\237][\128-\191][\128-\191]") ~= nil
end
FigmaScreen.hasHangul = hasHangul

local function escape(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function fontFor(t)
	local fam = t.f or ""
	local face = (fam:find("Batang") or fam:find("Serif") or fam:find("Myeongjo")) and SERIF or SANS
	local w = WEIGHT[t.st] or (t.st and t.st:find("Bold") and Enum.FontWeight.Bold) or Enum.FontWeight.Regular
	return Font.new(face, w)
end

-- 글자 크기: 한글이면 Roblox 대체 글꼴이 작게 그려지는 만큼 키움
function FigmaScreen.textSize(size, text)
	if hasHangul(text or "") then
		return math.floor(size * KO + 0.5)
	end
	return math.floor(size + 0.5)
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
FigmaScreen.newInstance = new

local specCache = {}
local function loadSpec(key)
	if not specCache[key] then
		local folder = script.Parent:WaitForChild("FigmaSpecs")
		specCache[key] = require(folder:WaitForChild(key))
	end
	return specCache[key]
end
FigmaScreen.spec = loadSpec

function FigmaScreen.new(key, opts)
	opts = opts or {}
	local spec = loadSpec(key)
	local self = setmetatable({ key = key, spec = spec, labels = {}, byName = {}, items = {}, visible = false }, FigmaScreen)

	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local guiName = opts.name or ("GF_FX_" .. key)
	local old = pg:FindFirstChild(guiName)
	if old then
		old:Destroy()
	end
	local gui = new("ScreenGui", {
		Name = guiName,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = opts.displayOrder or 7,
		Enabled = false,
	}, pg)
	self.gui = gui

	if opts.dim ~= false then
		for _, o in ipairs(spec.overlays or {}) do
			new("Frame", {
				Name = o.n,
				BackgroundColor3 = Color3.fromHex(o.c),
				BackgroundTransparency = o.tr,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				Active = opts.blockInput ~= false,
				ZIndex = 0,
			}, gui)
		end
	end

	local canvas = new("Frame", {
		Name = "Canvas",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1920, 1080),
		ZIndex = 1,
	}, gui)
	self.canvas = canvas
	local scale = new("UIScale", {}, canvas)
	self.uiScale = scale
	local function relayout()
		local v = gui.AbsoluteSize
		if v.X > 0 then
			scale.Scale = math.min(v.X / 1920, v.Y / 1080)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	relayout()
	self.relayout = relayout

	local imgLayer = new("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, canvas)
	for i, im in ipairs(spec.images) do
		local art = new("ImageLabel", {
			Name = "Art" .. i,
			BackgroundTransparency = 1,
			Image = Config.asset(im[1]),
			-- 아틀라스 가장자리 1px은 축소 필터링 때 옆 칸(투명)이 섞여 이음새 줄이 생기므로 안쪽만 사용
			ImageRectOffset = Vector2.new(im[2] + 1, im[3] + 1),
			ImageRectSize = Vector2.new(im[4] - 2, im[5] - 2),
			Position = UDim2.fromOffset(im[6], im[7]),
			Size = UDim2.fromOffset(im[4] + 1, im[5] + 1), -- 1px 겹쳐서 축소 시 조각 사이 틈(줄) 방지
			ZIndex = 1,
		}, imgLayer)
		table.insert(self.items, { inst = art, box = { im[6], im[7], im[4], im[5] }, base = true })
	end
	self.artLayer = imgLayer

	self.dynLayer = new("Frame", { Name = "Dynamic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, canvas)
	local textLayer = new("Frame", { Name = "Texts", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, canvas)
	self.textLayer = textLayer
	for i, t in ipairs(spec.texts) do
		local r = t.r
		-- 피그마에서 한 줄짜리 글자는 줄바꿈하지 않음 (한글 대체 글꼴이 넓어서 '28 / 30개'처럼 두 줄로 넘어가는 것 방지)
		local oneLine = not string.find(t.t or "", "\n") and r[4] < (t.s or 16) * (t.lh or 1.2) * 1.6
		local wrap = t.ar ~= "W" and not oneLine
		local lab = new("TextLabel", {
			Name = t.n,
			BackgroundTransparency = 1,
			RichText = true,
			Text = t.sk == 1 and ("<s>" .. escape(t.t) .. "</s>") or escape(t.t == "Esc" and "X" or t.t), -- 닫기 키는 X (Esc는 로블록스 메뉴)
			FontFace = fontFor(t),
			TextSize = FigmaScreen.textSize(t.s, t.t),
			TextColor3 = Color3.fromHex(t.c),
			TextTransparency = 1 - (t.a or 1),
			TextXAlignment = XA[t.ax] or Enum.TextXAlignment.Left,
			TextYAlignment = YA[t.ay] or Enum.TextYAlignment.Top,
			TextWrapped = wrap,
			LineHeight = t.lh and math.clamp(t.lh / 1.2, 0.8, 3) or 1,
			Position = UDim2.fromOffset(r[1], r[2]),
			Size = UDim2.fromOffset(r[3], r[4]),
			Rotation = -(t.rot or 0),
			Visible = t.h ~= 1,
			ZIndex = 3,
		}, textLayer)
		table.insert(self.items, { inst = lab, box = r, base = t.h ~= 1 })
		lab:SetAttribute("Path", t.p)
		lab:SetAttribute("Index", i)
		self.labels[i] = lab
		local list = self.byName[t.n]
		if not list then
			list = {}
			self.byName[t.n] = list
		end
		table.insert(list, lab)
	end
	return self
end

---------------------------------------------------------------- 찾기
-- 이름 또는 "경로 일부 / 이름"으로 찾기. nth번째(기본 1)
function FigmaScreen:labelsMatching(query)
	local out = {}
	if self.byName[query] then
		for _, l in ipairs(self.byName[query]) do
			table.insert(out, l)
		end
		return out
	end
	for i, t in ipairs(self.spec.texts) do
		local full = t.p .. " / " .. t.n
		if string.find(full, query, 1, true) or t.t == query then
			table.insert(out, self.labels[i])
		end
	end
	return out
end

function FigmaScreen:label(query, nth)
	return self:labelsMatching(query)[nth or 1]
end

function FigmaScreen:setText(query, value, nth)
	local l = typeof(query) == "Instance" and query or self:label(query, nth)
	if not l then
		warn(("[GF] %s 화면에서 글자 '%s'를 못 찾았어요"):format(self.key, tostring(query)))
		return nil
	end
	local i = l:GetAttribute("Index")
	local t = self.spec.texts[i]
	value = tostring(value)
	l.Text = t.sk == 1 and ("<s>" .. escape(value) .. "</s>") or escape(value)
	local it = self:_setBase(l, value ~= "")
	l.Visible = value ~= "" and not (it and (it.cut or it.off))
	l.TextSize = FigmaScreen.textSize(t.s, value)
	return l
end

function FigmaScreen:rects(query)
	local out = {}
	for _, rc in ipairs(self.spec.rects) do
		if rc.n == query or string.find(rc.p .. " / " .. rc.n, query, 1, true) then
			table.insert(out, rc.r)
		end
	end
	return out
end

-- 이름이 정확히 같은 요소들의 위치
function FigmaScreen:rectsNamed(name)
	local out = {}
	for _, rc in ipairs(self.spec.rects) do
		if rc.n == name then
			table.insert(out, rc.r)
		end
	end
	return out
end

-- 마우스 위치(화면 좌표) → 피그마 캔버스 좌표
function FigmaScreen:toCanvas(pos)
	local c = self.canvas
	local sc = self.uiScale.Scale
	return Vector2.new((pos.X - c.AbsolutePosition.X) / sc, (pos.Y - c.AbsolutePosition.Y) / sc)
end

function FigmaScreen:rect(query, nth)
	return self:rects(query)[nth or 1]
end

---------------------------------------------------------------- 영역 (예시 상태가 함께 그려진 화면에서 일부만 보이기)
local function centerIn(b, r)
	local cx, cy = b[1] + b[3] / 2, b[2] + b[4] / 2
	return cx >= r[1] and cx <= r[1] + r[3] and cy >= r[2] and cy <= r[2] + r[4]
end

function FigmaScreen:_setBase(inst, v)
	for _, it in ipairs(self.items) do
		if it.inst == inst then
			it.base = v
			return it
		end
	end
end

-- rects 중 하나 안에 중심이 있는 그림·글자만 보이고 나머지는 숨김
function FigmaScreen:only(rects)
	for _, it in ipairs(self.items) do
		local keep = false
		for _, r in ipairs(rects) do
			if centerIn(it.box, r) then
				keep = true
				break
			end
		end
		it.cut = not keep
		it.inst.Visible = keep and it.base
	end
	return self
end

-- 한 영역을 켜고 끄는 묶음. g.set(true/false)
-- noBigArt: 영역보다 훨씬 큰 그림 조각(배경 통째)은 빼고 묶음
function FigmaScreen:group(rect, noBigArt)
	local members = {}
	for _, it in ipairs(self.items) do
		if centerIn(it.box, rect) and not (noBigArt and it.box[3] * it.box[4] > rect[3] * rect[4] * 1.5) then
			table.insert(members, it)
		end
	end
	local g = { members = members }
	function g.set(on)
		for _, it in ipairs(members) do
			it.off = not on
			it.inst.Visible = on and it.base and not it.cut
		end
	end
	return g
end

-- 디자인 설명용 글자(예시·임시값·참고용)는 숨김
-- 그림에 배지(알약 모양 바탕)가 구워져 있는 예시 문구는 지우면 빈 배지가 남으므로 실제 문구로 바꿈
FigmaScreen.ExampleReplace = {
	["예시 점수 · 채점 기준 미확정"] = "정기 시험 · 지력 반영",
	["예시 레벨"] = "지력",
	["예시"] = "진행 중",
	["구조 횟수 예시"] = "오늘의 기록",
	["성장 능력치·수치 기획 확정 전"] = "민첩성 성장",
}
-- 그림 조각을 rect 안쪽만 보이게 잘라냄 (예시 캡션·토스트까지 한 장에 구워진 조각 정리용)
function FigmaScreen:clipArt(rect)
	local sx, sy, w, h = rect[1], rect[2], rect[3], rect[4]
	for i, im in ipairs(self.spec.images) do
		local art = self.artLayer:FindFirstChild("Art" .. i)
		local px, py, pw, ph = im[6], im[7], im[4], im[5]
		local x0, y0 = math.max(sx, px), math.max(sy, py)
		local x1, y1 = math.min(sx + w, px + pw), math.min(sy + h, py + ph)
		if art and x1 > x0 and y1 > y0 and (x0 > px or y0 > py or x1 < px + pw or y1 < py + ph) then
			art.ImageRectOffset = Vector2.new(im[2] + (x0 - px) + 1, im[3] + (y0 - py) + 1)
			art.ImageRectSize = Vector2.new(x1 - x0 - 2, y1 - y0 - 2)
			art.Position = UDim2.fromOffset(x0, y0)
			art.Size = UDim2.fromOffset(x1 - x0 + 1, y1 - y0 + 1)
		end
	end
	return self
end

function FigmaScreen:hideExamples(extra)
	for i, t in ipairs(self.spec.texts) do
		local s = t.t or ""
		local rep = FigmaScreen.ExampleReplace[s]
		if rep and not (extra and s:find(extra)) then
			self.labels[i].Text = rep
			self.labels[i].Visible = true
			self:_setBase(self.labels[i], true)
		elseif s:find("예시") or s:find("임시값") or s:find("참고용") or s:find("기획 확정") or (extra and s:find(extra)) then
			self.labels[i].Visible = false
			self:_setBase(self.labels[i], false)
		end
	end
	return self
end

-- 그림의 다른 부분(dx, dy만큼 떨어진 곳)을 잘라 dst 위에 덮음. 도트 종이처럼 무늬가 있는 바탕을 지울 때 사용
-- 돌려받은 패치의 Visible로 켜고 끔
function FigmaScreen:patch(dst, dx, dy)
	local holder = new("Frame", {
		Name = "Patch",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, self.artLayer)
	local sx, sy, w, h = dst[1] + dx, dst[2] + dy, dst[3], dst[4]
	for _, im in ipairs(self.spec.images) do
		local px, py, pw, ph = im[6], im[7], im[4], im[5]
		local x0, y0 = math.max(sx, px), math.max(sy, py)
		local x1, y1 = math.min(sx + w, px + pw), math.min(sy + h, py + ph)
		if x1 > x0 and y1 > y0 then
			new("ImageLabel", {
				BackgroundTransparency = 1,
				Image = Config.asset(im[1]),
				ImageRectOffset = Vector2.new(im[2] + (x0 - px) + 1, im[3] + (y0 - py) + 1),
				ImageRectSize = Vector2.new(x1 - x0 - 2, y1 - y0 - 2),
				Position = UDim2.fromOffset(x0 - dx, y0 - dy),
				Size = UDim2.fromOffset(x1 - x0 + 1, y1 - y0 + 1),
				ZIndex = 1,
			}, holder)
		end
	end
	return holder
end

-- 그림에 그려진 예시 상태를 덮는 판
function FigmaScreen:cover(r, color, corner, stroke, z)
	local f = new("Frame", {
		Name = "Cover",
		BackgroundColor3 = typeof(color) == "Color3" and color or Color3.fromHex(color or "FFFDF5"),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
		ZIndex = z or 2,
	}, self.dynLayer)
	if corner then
		new("UICorner", { CornerRadius = UDim.new(0, corner) }, f)
	end
	if stroke then
		new("UIStroke", { Color = typeof(stroke) == "Color3" and stroke or Color3.fromHex(stroke), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	end
	return f
end

-- 동그라미 (중심 cx, cy · 지름 d)
function FigmaScreen:circle(cx, cy, d, color, stroke)
	local f = self:cover({ cx - d / 2, cy - d / 2, d, d }, color, d / 2, stroke)
	f.Name = "Circle"
	return f
end

---------------------------------------------------------------- 얹기
-- 투명 버튼을 요소 위에 덮음
function FigmaScreen:button(query, callback, nth, pad)
	local r = type(query) == "table" and query or self:rect(query, nth)
	if not r then
		warn(("[GF] %s 화면에서 '%s' 위치를 못 찾았어요"):format(self.key, tostring(query)))
		return nil
	end
	pad = pad or 0
	local b = new("TextButton", {
		Name = "Btn_" .. tostring(type(query) == "table" and "rect" or query),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(r[1] - pad, r[2] - pad),
		Size = UDim2.fromOffset(r[3] + pad * 2, r[4] + pad * 2),
		ZIndex = 6,
	}, self.canvas)
	if callback then
		b.Activated:Connect(callback)
	end
	-- 마우스 올리면 살짝 밝게
	local glow = new("Frame", {
		Name = "Hover",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 6,
	}, b)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, glow)
	b.MouseEnter:Connect(function()
		if b.Active then
			glow.BackgroundTransparency = 0.85
		end
	end)
	b.MouseLeave:Connect(function()
		glow.BackgroundTransparency = 1
	end)
	return b
end

-- 채움 막대 (게이지). rect 안쪽을 비율만큼 채움
function FigmaScreen:fill(query, color, nth, corner)
	local r = type(query) == "table" and query or self:rect(query, nth)
	if not r then
		return nil
	end
	local track = new("Frame", {
		Name = "Fill",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
		ZIndex = 2,
	}, self.dynLayer)
	local bar = new("Frame", {
		Name = "Bar",
		BackgroundColor3 = color or Color3.fromHex("8BB38A"),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 2,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0, corner or math.floor(r[4] / 2)) }, bar)
	local api = {}
	function api.set(v, tween)
		v = math.clamp(v or 0, 0, 1)
		if tween then
			TweenService:Create(bar, TweenInfo.new(tween), { Size = UDim2.fromScale(v, 1) }):Play()
		else
			bar.Size = UDim2.fromScale(v, 1)
		end
		bar.Visible = v > 0
	end
	api.bar = bar
	api.frame = track
	return api
end

-- 그림(아이콘 등)을 요소 자리에 얹음
function FigmaScreen:image(query, image, nth, props)
	local r = type(query) == "table" and query or self:rect(query, nth)
	if not r then
		return nil
	end
	local p = {
		Name = "Img",
		BackgroundTransparency = 1,
		Image = image or "",
		ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
		ZIndex = 2,
	}
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	return new("ImageLabel", p, self.dynLayer)
end

-- 직접 만든 GUI를 화면 좌표(피그마 기준)에 붙일 때
function FigmaScreen:add(class, props)
	return new(class, props, self.dynLayer)
end

---------------------------------------------------------------- HUD처럼 모서리에 붙이기
-- 화면 위에 겹쳐 뜨는 HUD형 패널(S10 감지·소음 등)은 공통 HUD처럼 모서리 기준·k배 크기로 맞춤.
-- 여백(mx, my)은 화면 비율 그대로, 여백 안쪽 거리와 크기는 k배. 가운데 1/3 영역은 가운데 기준.
function FigmaScreen:anchorToCorners(k, mx, my)
	k = k or (Config.UI.HudScale or 1.5)
	mx, my = mx or 40, my or 30
	local quads = {}
	local function quad(ax, ay)
		local id = ax .. "_" .. ay
		if quads[id] then
			return quads[id]
		end
		local f = new("Frame", {
			Name = "Corner" .. id,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(ax, ay),
			Size = UDim2.fromOffset(1920, 1080),
			ZIndex = 1,
		}, self.gui)
		local q = {
			frame = f,
			scale = new("UIScale", {}, f),
			ax = ax,
			ay = ay,
			Art = new("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, f),
			Dynamic = new("Frame", { Name = "Dynamic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, f),
			Texts = new("Frame", { Name = "Texts", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, f),
		}
		quads[id] = q
		return q
	end
	local function side(c, total)
		if c < total / 3 then
			return 0
		elseif c > total * 2 / 3 then
			return 1
		end
		return 0.5
	end
	for _, layer in ipairs({ self.artLayer, self.dynLayer, self.textLayer }) do
		for _, ch in ipairs(layer:GetChildren()) do
			if ch:IsA("GuiObject") then
				local cx = ch.Position.X.Offset + ch.Size.X.Offset * (0.5 - ch.AnchorPoint.X)
				local cy = ch.Position.Y.Offset + ch.Size.Y.Offset * (0.5 - ch.AnchorPoint.Y)
				local q = quad(side(cx, 1920), side(cy, 1080))
				ch.Parent = q[layer.Name]
			end
		end
	end
	local gui = self.gui
	local function relayout()
		local v = gui.AbsoluteSize
		if v.X == 0 then
			return
		end
		local base = math.min(v.X / 1920, v.Y / 1080)
		for _, q in pairs(quads) do
			local sx = q.ax == 0 and -1 or (q.ax == 1 and 1 or 0)
			local sy = q.ay == 0 and -1 or (q.ay == 1 and 1 or 0)
			q.frame.Position = UDim2.new(q.ax, sx * mx * base * (k - 1), q.ay, sy * my * base * (k - 1))
			q.scale.Scale = base * k
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	local old = self.relayout
	self.relayout = function()
		old()
		relayout()
	end
	relayout()
	return self
end

---------------------------------------------------------------- 보이기
function FigmaScreen:show(fade)
	self.visible = true
	-- 화면에 그려진 장소 칩(hud/PlaceChip) 글자는 지금 HUD 장소·시간대로 맞춤
	local placeText = script.Parent:GetAttribute("GF_PlaceText")
	if placeText then
		for i, t in ipairs(self.spec.texts) do
			if t.n == "Place" and string.find(t.p, "PlaceChip", 1, true) then
				self:setText(self.labels[i], placeText)
			end
		end
	end
	self.relayout()
	self.gui.Enabled = true
	if fade then
		local cg = self.canvas
		cg.Position = UDim2.new(0.5, 0, 0.5, 12)
		TweenService:Create(cg, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	end
	return self
end

function FigmaScreen:hide()
	self.visible = false
	self.gui.Enabled = false
	return self
end

function FigmaScreen:destroy()
	self.visible = false
	self.gui:Destroy()
end

-- 화면을 보여 주고 버튼(들) 중 하나를 누를 때까지 기다림. 누른 쿼리를 돌려줌
function FigmaScreen:waitButtons(queries)
	local ev = Instance.new("BindableEvent")
	local made = {}
	for _, q in ipairs(queries) do
		local b = self:button(q, function()
			ev:Fire(q)
		end)
		table.insert(made, b)
	end
	local res = ev.Event:Wait()
	for _, b in ipairs(made) do
		if b then
			b:Destroy()
		end
	end
	ev:Destroy()
	return res
end

return FigmaScreen
