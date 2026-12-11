-- Interaction : E키 상호작용 (ProximityPrompt).
-- 장면이 필요할 때만 프롬프트를 켜기 때문에, 순서에 맞지 않는 상호작용은 나타나지 않는다.

local World = require(script.Parent.World)

local I = {}

local function adorneeOf(inst)
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return inst
end

-- 프롬프트 하나 만들기. 반환: prompt
function I.prompt(inst, actionText, opts)
	opts = opts or {}
	local p = Instance.new("ProximityPrompt")
	p.Name = "GF_Prompt"
	p.ActionText = actionText
	p.ObjectText = opts.objectText or ""
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = opts.distance or 8
	p.HoldDuration = opts.hold or 0
	p.RequiresLineOfSight = false
	p.Parent = adorneeOf(inst)
	return p
end

-- 이름(Points) 또는 Instance에 프롬프트를 띄우고 누를 때까지 대기
function I.waitFor(target, actionText, opts)
	local inst = typeof(target) == "string" and World.point(target) or target
	local p = I.prompt(inst, actionText, opts)
	p.Triggered:Wait()
	p:Destroy()
	return inst
end

-- 여러 개 중 아무거나 하나 누를 때까지 대기. list = { {id, actionText, opts}, ... }
-- 반환: 누른 id
function I.waitAny(list)
	local done = Instance.new("BindableEvent")
	local prompts = {}
	for _, item in ipairs(list) do
		local inst = typeof(item[1]) == "string" and World.point(item[1]) or item[1]
		local p = I.prompt(inst, item[2], item[3])
		p.Triggered:Connect(function()
			done:Fire(item[1])
		end)
		table.insert(prompts, p)
	end
	local id = done.Event:Wait()
	for _, p in ipairs(prompts) do
		p:Destroy()
	end
	return id
end

return I
