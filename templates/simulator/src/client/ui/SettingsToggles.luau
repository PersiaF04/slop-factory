--!strict
-- SettingsToggles (#1756): the Settings card's grouped toggles — Sound (music
-- on/off, sound effects), Motion (Lite, reduced motion), Controls (invert
-- up/down) — under small headers, every row a 44 pt target. Music is a volume,
-- not a flag: off mutes to 0, on restores the level it remembers (default 80).
-- `SKIP` is the set the panel host passes so its flat rows don't draw these
-- twice; `apply` repaints labels from synced settings and mirrors Lite into
-- motion (was EffectsRow's job, #1146). toggles.apply(settings) -- each sync

local SettingsControls = require("./SettingsControls")

local SettingsToggles = {}

SettingsToggles.TEXT = table.freeze({
	sound = "Sound",
	motion = "Motion",
	controls = "Controls",
	music = "Music: %s",
	soundEffects = "Sound effects: %s",
	lite = "Lite effects: %s",
	reducedMotion = "Reduced motion: %s",
	invertY = "Invert up/down: %s",
})

-- The keys the panel's own flat rows stop drawing once the toggles own them.
SettingsToggles.SKIP = table.freeze({ soundEffects = true, reducedMotion = true, invertY = true })

local GROUPS: { { any } } = { -- { header string, ordered row keys }
	{ "sound", { "music", "soundEffects" } },
	{ "motion", { "lite", "reducedMotion" } },
	{ "controls", { "invertY" } },
}

-- The row's on/off from a synced settings table; every other key is a plain flag.
local function state(key: string, s: any): boolean
	if key == "music" then
		return (s.music or 0) > 0
	end
	return if key == "lite" then s.effects == "lite" else s[key] == true
end

-- The SetAccessibility pair a tap sends: music mutes to 0 or restores `last`,
-- Lite flips effects, a flag negates itself.
local function intent(key: string, live: any, last: number): (string, any)
	if key == "music" then
		return "music", if (live.music or 0) > 0 then 0 else last
	end
	if key == "lite" then
		return "effects", if live.effects == "lite" then "auto" else "lite"
	end
	return key, live[key] ~= true
end

local function inst(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local o = rbx.Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

-- opts: SettingsControls' Env (rbx/theme/phone/on?) + motion (press, setLite),
-- effects, quality (the UserGameSettings Lite reads), send, parent, strings?.
function SettingsToggles.mount(opts: any): any
	local rbx, theme = opts.rbx, opts.theme
	local tokens = theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local text = opts.strings or SettingsToggles.TEXT

	local root = inst(rbx, "Frame", {
		Name = "SettingsToggles",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = rbx.Enum.AutomaticSize.Y,
	}, opts.parent)
	inst(rbx, "UIListLayout", {
		Padding = rbx.UDim.new(0, 4),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, root)

	local rows, last = {}, 80
	local live: any = nil
	for _, group in GROUPS do
		inst(rbx, "TextLabel", { -- a group header: a quiet caption over its rows
			Name = "Group" .. group[1],
			Text = text[group[1]],
			Size = UDim2.new(1, 0, 0, 18),
			LayoutOrder = #root:GetChildren() - 1, -- GetChildren counts the list too
			BackgroundTransparency = 1,
			FontFace = theme.font("label", rbx.Font, rbx.Enum),
			TextSize = theme.size("label", opts.phone),
			TextColor3 = rbx.Color3.fromHex(tokens.ink),
		}, root)
		for _, key in group[2] do
			rows[key] = SettingsControls.action(opts, {
				parent = root,
				order = #root:GetChildren() - 1,
				key = key,
				label = text[key],
				onPress = function()
					opts.send(intent(key, live or {}, last))
				end,
			})
			opts.motion.press(rows[key])
		end
	end

	local function relite() -- Lite mirrors Motion and re-reads on a quality change
		opts.motion.setLite(
			opts.effects.lite((live or {}).effects, opts.quality.SavedQualityLevel.Name)
		)
	end
	opts.quality:GetPropertyChangedSignal("SavedQualityLevel"):Connect(relite)

	local function apply(settings: any)
		live = settings
		-- Remember the level so un-mute restores it rather than guessing.
		last = if (settings.music or 0) > 0 then settings.music else last
		for key, button in rows do
			button.Text = string.format(text[key], if state(key, settings) then "On" else "Off")
		end
		relite()
	end
	return table.freeze({ root = root, first = rows.music, apply = apply })
end

return table.freeze(SettingsToggles)
