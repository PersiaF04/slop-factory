-- Boot harness, part 5 (#1756): what only a client reads: the device (input modes, viewport,
-- ten-foot), GUI insets and preferences, a camera, UserSettings, and the client services'
-- events and prompts. A phone by default, since most players are on phones.
local roblox = require("@lune/roblox") :: any
local Instances = require("./Instances")
local Signals = require("./Signals")

local Client = {}

Client.PHONE = { touch = true, keyboard = false, gamepad = false, size = { 844, 390 } }
Client.DESKTOP = { touch = false, keyboard = true, gamepad = false, size = { 1920, 1080 } }
Client.CONSOLE =
	{ touch = false, keyboard = false, gamepad = true, tenFoot = true, size = { 1920, 1080 } }

local EVENTS = {
	UserInputService = "GamepadConnected GamepadDisconnected InputBegan InputChanged InputEnded JumpRequest LastInputTypeChanged TouchEnded TouchMoved TouchPinch TouchStarted TouchTap TouchTapInWorld WindowFocusReleased WindowFocused",
	GuiService = "MenuClosed MenuOpened",
	SocialService = "GameInvitePromptClosed",
	ClickDetector = "MouseClick MouseHoverEnter MouseHoverLeave RightMouseClick",
}
local NOOPS = {
	ContextActionService = "BindAction UnbindAction SetTitle SetImage SetPosition GetButton",
	RunService = "BindToRenderStep UnbindFromRenderStep",
	SocialService = "PromptGameInvite PromptRSVPToEventAsync",
	GroupService = "PromptJoinAsync",
	ContentProvider = "PreloadAsync",
}

-- Roblox's UserSettings(): its services as plain instances at their defaults.
function Client.UserSettings(): any
	return {
		GetService = function(_, name: string)
			local settings = roblox.Instance.new(name)
			pcall(function()
				settings.SavedQualityLevel = roblox.Enum.SavedQualitySetting.Automatic
			end)
			return settings
		end,
	}
end

-- Vendor modules that need Roblox's `next`, which visits keys added mid-loop (Lune's doesn't):
-- TopbarPlus's Janitor gets its lowerCamelCase aliases (clean, add, ...) finished here.
Client.FIXES = {
	["ReplicatedStorage.Vendor.TopbarPlus.Packages.Janitor"] = function(Janitor: any)
		for name, fn in table.clone(Janitor.__index) do
			Janitor.__index[string.lower(string.sub(name, 1, 1)) .. string.sub(name, 2)] = fn
		end
	end,
}

local installed = false
function Client.install()
	if installed then
		return
	end
	installed = true
	local method = roblox.implementMethod
	for class, names in EVENTS do
		Signals.events(class, names)
	end
	for class, names in NOOPS do
		for _, name in string.split(names, " ") do
			method(class, name, function() end)
		end
	end
	method("SocialService", "CanSendGameInviteAsync", function()
		return false
	end)
	method("UserInputService", "GetImageForKeyCode", function()
		return ""
	end)
	method("BadgeService", "UserHasBadgeAsync", function()
		return false
	end)
	method("ContentProvider", "GetAssetFetchStatus", function()
		return roblox.Enum.AssetFetchStatus.Success
	end)
	method("GuiService", "GetGuiInset", function()
		return roblox.Vector2.new(0, 58), roblox.Vector2.zero
	end)
	method("GuiService", "IsTenFootInterface", function(gui)
		return gui:GetAttribute("__tenFoot") == true
	end)
	roblox.implementProperty("UserInputService", "PreferredInput", function(input)
		return Instances.Enum.PreferredInput[input:GetAttribute("__preferred")]
	end)
end

-- The device's facts on the client's services, and its camera.
function Client.device(game: any, device: any)
	local input, gui = game:GetService("UserInputService"), game:GetService("GuiService")
	input.TouchEnabled, input.KeyboardEnabled = device.touch, device.keyboard
	input.GamepadEnabled, input.MouseEnabled = device.gamepad, device.keyboard
	input.VREnabled, input.AccelerometerEnabled, input.GyroscopeEnabled = false, false, false
	local preferred = if device.touch
		then "Touch"
		elseif device.gamepad then "Gamepad"
		else "KeyboardAndMouse"
	input:SetAttribute("__preferred", preferred)
	gui:SetAttribute("__tenFoot", device.tenFoot == true)
	gui.ReducedMotionEnabled, gui.PreferredTransparency = false, 1
	gui.TopbarInset = roblox.Rect.new(0, 0, device.size[1], 58)
	game:GetService("GamepadService").GamepadCursorEnabled = false
	local camera = roblox.Instance.new("Camera")
	camera.ViewportSize = roblox.Vector2.new(device.size[1], device.size[2])
	camera.Parent = game:GetService("Workspace")
	game:GetService("Workspace").CurrentCamera = camera
end

return Client
