--!strict
-- The kite rows in the Settings card (#1170): "Other kites", "My kite" and "Critters", each
-- Show / Faded / Hide. A tap sends SetAccessibility(key, next); the server validates and saves it, and
-- its AccessibilitySync reply, handed to `apply` by the client's one sync listener, is what the
-- rows show. client/KiteFade draws the views; nothing about anyone's kite is sent.

local KiteRows = {}

export type Options = {
	parent: any, -- the Settings card (its UIListLayout stacks the rows with the others)
	remotes: any, -- SetAccessibility
	view: any, -- shared/KiteView
	motion: any, -- client/ui/Motion: the press feel
	theme: any, -- shared/Theme
	rbx: { Instance: any, Enum: any, Font: any, UDim2: any, Vector2: any },
}

local ROWS = {
	{ key = "otherKites", mine = false },
	{ key = "myKite", mine = true },
	{ key = "critters", mine = false, critters = true }, -- every critter (Persia, 12-27)
}

local function label(View: any, spec: any, saved: any): string
	return if spec.critters then View.critterLabel(saved) else View.label(saved, spec.mine)
end

function KiteRows.mount(o: Options)
	local r, theme, View = o.rbx, o.theme, o.view
	local UDim2, Vector2 = r.UDim2, r.Vector2
	local saved: any = {}
	local rows = {}
	for _, spec in ROWS do
		local row = r.Instance.new("TextButton")
		row.Name, row.LayoutOrder = `KiteRow_{spec.key}`, 0 -- with the card's other setting rows
		row.Size = UDim2.new(1, 0, 0, 48) -- full width, a 48 px touch row
		row.FontFace, row.TextSize = theme.font("label", r.Font, r.Enum), theme.size("label")
		row.TextWrapped = true
		local floor = r.Instance.new("UISizeConstraint")
		floor.MinSize = Vector2.new(44, 44)
		floor.Parent = row
		local text = r.Instance.new("UITextSizeConstraint")
		text.MinTextSize, text.Parent = theme.size("label", true), row
		o.motion.press(row)
		row.Activated:Connect(function()
			o.remotes.SetAccessibility:FireServer(spec.key, View.next(saved[spec.key], spec.mine))
		end)
		row.Text = label(View, spec, nil)
		row.Parent = o.parent
		rows[spec.key] = row
	end

	return {
		rows = rows,
		-- A synced Accessibility.Settings: otherKites and myKite.
		apply = function(settings: any)
			saved = settings
			for _, spec in ROWS do
				rows[spec.key].Text = label(View, spec, settings[spec.key])
			end
		end,
	}
end

return table.freeze(KiteRows)
