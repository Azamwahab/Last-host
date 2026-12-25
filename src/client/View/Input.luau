--!strict
-- Keyboard bindings and input-device detection. Movement and camera stay on Roblox defaults.

local UserInputService = game:GetService("UserInputService")

local Input = {}

export type Handlers = {
	press: () -> (),
	cycle: () -> (),
	cancel: () -> (),
	deviceChanged: (isTouch: boolean) -> (),
}

function Input.connect(handlers: Handlers)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	handlers.deviceChanged(isTouch)

	UserInputService.LastInputTypeChanged:Connect(function(inputType)
		local touch = isTouch
		if inputType == Enum.UserInputType.Touch then
			touch = true
		elseif
			inputType == Enum.UserInputType.Keyboard
			or inputType == Enum.UserInputType.MouseButton1
			or inputType == Enum.UserInputType.MouseButton2
			or inputType == Enum.UserInputType.MouseMovement
		then
			touch = false
		end
		if touch ~= isTouch then
			isTouch = touch
			handlers.deviceChanged(touch)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			handlers.press()
		elseif input.KeyCode == Enum.KeyCode.C then
			handlers.cycle()
		elseif input.KeyCode == Enum.KeyCode.X then
			handlers.cancel()
		end
	end)
end

return Input
