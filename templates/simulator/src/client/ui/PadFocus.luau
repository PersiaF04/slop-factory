--!strict
-- PadFocus (#1756): the gamepad's first landing on a card that lives outside the menu roots —
-- a result card, a reveal, an overlay PadNav's SelectionGroup never adopts. `pick(button)`
-- sets GuiService.SelectedObject to it, but only while a gamepad leads, so it never steals a
-- pointer user's cursor. Callers pass PadFocus.pick as their `focus` dep, keeping the pure
-- card modules testable under Lune fakes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Device = require(ReplicatedStorage.Framework.device.Device)

return function(button: GuiObject?)
	if button and Device.read().gamepad then
		GuiService.SelectedObject = button
	end
end
