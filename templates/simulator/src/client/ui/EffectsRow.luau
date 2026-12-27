--!strict
-- The Effects row in the Settings card (#1146, change 15 of #1131): one tap cycles Auto -> Full
-- -> Lite and sends SetAccessibility("effects", ...). The server validates and saves it, and its
-- AccessibilitySync reply, handed to `apply` by the client's one sync listener (a join push queued
-- before the client connects reaches only the first listener), is what the row shows. Every
-- sync, and every change to the device's graphics setting, re-resolves Lite (shared/Effects) into Motion.setLite: the one gate for
-- tweens, coin flights, pops and particle bursts. Reduced Motion and Sound are the card's own
-- rows on the same save; Motion already reads Reduced Motion.
--
--   require(script.ui.EffectsRow).mount({ parent = access.root, remotes = remotes,
--   	effects = Simulator.Effects, motion = motion, theme = Theme, rbx = { Instance = Instance,
--   	Enum = Enum, Font = Font, UDim2 = UDim2, Vector2 = Vector2 },
--   	quality = UserSettings():GetService("UserGameSettings") })

local EffectsRow = {}

export type Options = {
	parent: any, -- the Settings card (its UIListLayout stacks the row with the others)
	remotes: any, -- SetAccessibility
	effects: any, -- shared/Effects (passed in: the client and shared folders are apart in Roblox)
	motion: any, -- client/ui/Motion
	theme: any, -- shared/Theme
	rbx: { Instance: any, Enum: any, Font: any, UDim2: any, Vector2: any },
	quality: any, -- UserGameSettings: SavedQualityLevel and its change signal
}

function EffectsRow.mount(o: Options)
	local r, theme, Effects = o.rbx, o.theme, o.effects
	local UDim2, Vector2 = r.UDim2, r.Vector2
	local saved: any = "auto" -- the save's value until the first sync
	local row = r.Instance.new("TextButton")
	row.Name, row.LayoutOrder = "EffectsRow", 0 -- with the card's other setting rows
	row.Size = UDim2.new(1, 0, 0, 48) -- full width, a 48 px touch row
	row.FontFace, row.TextSize = theme.font("label", r.Font, r.Enum), theme.size("label")
	row.TextWrapped = true
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize = Vector2.new(44, 44)
	floor.Parent = row
	local text = r.Instance.new("UITextSizeConstraint")
	text.MinTextSize, text.Parent = theme.size("label", true), row

	local function refresh()
		local lite = Effects.lite(saved, o.quality.SavedQualityLevel.Name)
		o.motion.setLite(lite)
		row.Text = Effects.label(saved, lite)
	end
	o.motion.press(row)
	row.Activated:Connect(function()
		o.remotes.SetAccessibility:FireServer("effects", Effects.next(saved))
	end)
	o.quality:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refresh)
	refresh()
	row.Parent = o.parent

	return {
		row = row,
		-- A synced Accessibility.Settings: the saved effects level.
		apply = function(settings: any)
			saved = settings.effects
			refresh()
		end,
	}
end

return table.freeze(EffectsRow)
