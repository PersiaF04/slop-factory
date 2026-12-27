--!strict
-- SettingsPanel (#1567, beta epic #1562): the paper Settings card's control rows — music and
-- SFX volume sliders, the hide-kites toggles, and a Reset camera action. Rows come from
-- SettingsSlider and SettingsControls; this module only stacks them and fans `apply`
-- out. The reduced-motion and Lite/Full rows already live in the card's existing
-- accessibility rows, so they are not duplicated here. Every interactive is Selectable
-- and the root is a SelectionGroup, so a gamepad can land on the card and move row to row.
--
--   local panel = SettingsPanel.mount({ rbx = env.rbx, theme = Theme, parent = settingsList,
--     send = function(k, v) remotes.SetAccessibility:FireServer(k, v) end,
--     resetCamera = function() ... end })
--   panel.apply(settings) -- after each AccessibilitySync

local SettingsSlider = require("./SettingsSlider")
local SettingsControls = require("./SettingsControls")

local SettingsPanel = {}

SettingsPanel.STRINGS = table.freeze({
	music = "Music",
	sfx = "Sound",
	hideKites = "Hide other kites",
	hideOwnKite = "Hide my kite gliding",
	resetCamera = "Reset camera",
	on = "On",
	off = "Off",
})
export type Strings = typeof(SettingsPanel.STRINGS)

export type Env = SettingsSlider.Env

-- The mount table doubles as the rows' env (rbx/theme/phone/uis/on), the caller's globals.
export type Opts = Env & {
	parent: any,
	send: (key: string, value: any) -> (),
	resetCamera: () -> (),
	strings: Strings?,
}

function SettingsPanel.mount(opts: Opts): any
	local rbx = opts.rbx
	local strings = opts.strings or SettingsPanel.STRINGS
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)

	local root = rbx.Instance.new("Frame")
	root.Name = "SettingsPanel"
	root.BackgroundTransparency = 1
	root.Size = UDim2.new(1, 0, 0, 0)
	root.AutomaticSize = rbx.Enum.AutomaticSize.Y
	root.SelectionGroup = true
	root.Parent = opts.parent
	local list = rbx.Instance.new("UIListLayout")
	list.Padding = rbx.UDim.new(0, 6)
	list.SortOrder = rbx.Enum.SortOrder.LayoutOrder
	list.Parent = root

	local words = { on = strings.on, off = strings.off }
	local sliders = {
		music = SettingsSlider.new(opts, {
			parent = root,
			order = 1,
			key = "music",
			label = strings.music,
			send = opts.send,
		}),
		sfx = SettingsSlider.new(opts, {
			parent = root,
			order = 2,
			key = "sfx",
			label = strings.sfx,
			send = opts.send,
		}),
	}
	local toggles = {
		hideKites = SettingsControls.toggle(opts, {
			parent = root,
			order = 3,
			key = "hideKites",
			label = strings.hideKites,
			send = opts.send,
			words = words,
		}),
		hideOwnKite = SettingsControls.toggle(opts, {
			parent = root,
			order = 4,
			key = "hideOwnKite",
			label = strings.hideOwnKite,
			send = opts.send,
			words = words,
		}),
	}
	SettingsControls.action(opts, {
		parent = root,
		order = 5,
		key = "resetCamera",
		label = strings.resetCamera,
		onPress = opts.resetCamera,
	})

	return table.freeze({
		root = root,
		first = sliders.music.row:FindFirstChild("Rail"), -- a pad lands on the top control
		apply = function(settings: any)
			sliders.music.show(settings.music)
			sliders.sfx.show(settings.sfx)
			toggles.hideKites.show(settings.hideKites == true)
			toggles.hideOwnKite.show(settings.hideOwnKite == true)
		end,
	})
end

return table.freeze(SettingsPanel)
