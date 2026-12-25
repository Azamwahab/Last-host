--!strict
-- Keyboard and mouse bindings and input-device detection. Movement and camera stay on
-- Roblox defaults. Touch buttons belong to the HUD.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Input = {}

export type Handlers = {
	press: () -> (),
	cycle: () -> (),
	cancel: () -> (),
	fireDown: () -> (),
	fireUp: () -> (),
	reload: () -> (),
	switch: () -> (),
	restart: () -> (),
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
			return -- the click or key belonged to a button, the chat box or the menu
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			handlers.fireDown()
		elseif input.KeyCode == Enum.KeyCode.R then
			handlers.reload()
		elseif input.KeyCode == Enum.KeyCode.V then
			handlers.switch()
		elseif input.KeyCode == Enum.KeyCode.Q then
			handlers.press()
		elseif input.KeyCode == Enum.KeyCode.C then
			handlers.cycle()
		elseif input.KeyCode == Enum.KeyCode.X then
			handlers.cancel()
		elseif input.KeyCode == Enum.KeyCode.Return then
			handlers.restart()
		end
	end)

	-- Releasing must work wherever the pointer is, or automatic fire could stick.
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			handlers.fireUp()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		handlers.fireUp()
	end)
	GuiService.MenuOpened:Connect(function()
		handlers.fireUp()
	end)
end

return Input
