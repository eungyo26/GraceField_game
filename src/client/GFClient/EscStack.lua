-- EscStack : Esc 키를 누가 받을지 정한다.
-- 열린 화면이 push로 '닫기' 함수를 올려 두면 Esc가 맨 위 화면부터 닫는다.
-- 아무 화면도 없으면 일시정지 메뉴(Pause.lua)가 열린다.

local UserInputService = game:GetService("UserInputService")

local EscStack = {}
local stack = {}
EscStack.fallback = nil -- 아무것도 없을 때 (일시정지)

-- fn: Esc를 눌렀을 때 부를 함수. 돌려받은 함수를 부르면 내려놓음
function EscStack.push(fn)
	local entry = { fn = fn }
	table.insert(stack, entry)
	return function()
		for i, e in ipairs(stack) do
			if e == entry then
				table.remove(stack, i)
				return
			end
		end
	end
end

function EscStack.count()
	return #stack
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.P then
		return
	end
	if input.KeyCode == Enum.KeyCode.P and UserInputService:GetFocusedTextBox() then
		return
	end
	local top = stack[#stack]
	if top then
		if input.KeyCode == Enum.KeyCode.Escape then
			task.spawn(top.fn)
		end
	elseif EscStack.fallback then
		task.spawn(EscStack.fallback)
	end
end)

return EscStack
