--!strict
-- SettingsPanel (#1567, beta epic #1562): the paper Settings card's own control rows —
-- the grouped toggles (SettingsToggles, #1756: sound, motion and controls), the music
-- and SFX volume sliders and a Reset camera action. Rows come from
-- SettingsToggles, SettingsSlider and SettingsControls; this module only stacks them and
-- fans `apply` out. The kite views (otherKites / myKite, #1170) keep their own rows.
-- Every interactive is Selectable and the root is a SelectionGroup, so a gamepad can
-- land on the card and move row to row.
--
--   local panel = SettingsPanel.mount({ rbx = env.rbx, theme = Theme, parent = settingsList,
--     motion = motion, effects = Effects, quality = quality,
--     send = function(k, v) remotes.SetAccessibility:FireServer(k, v) end,
--     resetCamera = function() ... end })
--   panel.apply(settings) -- after each AccessibilitySync

local SettingsSlider = require("./SettingsSlider")
local SettingsControls = require("./SettingsControls")
local SettingsToggles = require("./SettingsToggles")

local SettingsPanel = {}

SettingsPanel.STRINGS = table.freeze({
	music = "Music",
	sfx = "Sound",
	resetCamera = "Reset camera",
})
export type Strings = typeof(SettingsPanel.STRINGS)

export type Env = SettingsSlider.Env

-- The mount table doubles as the rows' env (rbx/theme/phone/uis/on), the caller's globals.
-- motion/effects/quality feed the toggles' Lite gate (#1756, was EffectsRow's #1146).
export type Opts = Env & {
	parent: any,
	send: (key: string, value: any) -> (),
	resetCamera: () -> (),
	strings: Strings?,
	motion: any,
	effects: any,
	quality: any,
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

	local toggles = SettingsToggles.mount({
		parent = root,
		rbx = opts.rbx,
		theme = opts.theme,
		phone = opts.phone,
		on = opts.on,
		motion = opts.motion,
		effects = opts.effects,
		quality = opts.quality,
		send = opts.send,
	})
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
	SettingsControls.action(opts, {
		parent = root,
		order = 3,
		key = "resetCamera",
		label = strings.resetCamera,
		onPress = opts.resetCamera,
	})

	return table.freeze({
		root = root,
		first = toggles.first, -- a pad lands on the top control
		apply = function(settings: any)
			toggles.apply(settings)
			sliders.music.show(settings.music)
			sliders.sfx.show(settings.sfx)
		end,
	})
end

return table.freeze(SettingsPanel)
