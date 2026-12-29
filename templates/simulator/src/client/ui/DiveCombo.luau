--!strict
-- DiveCombo (#1756 V3, #1842): the ring counter under the top HUD — "Rings 4/9 · ×2.0"
-- with the combo from `DiveCourse.COMBO_STEP`, bumping on each ring and breaking on a
-- miss. Gold rings pop a gold "+450" (from `DiveCourse.points`) and the chime's pitch
-- climbs a step per combo through the injected `juice.sound`. Theme tokens only; the
-- paper chip keeps the ink readable.
--
--   combo.show()                          -- a dive starts
--   combo.ring(i, { gold = true, fast = false })  -- ring i passed
--   combo.miss()                          -- a ring went by; the combo breaks
--   combo.hide()                          -- touchdown or render(nil)

local DiveCombo = {}

DiveCombo.TEXT = table.freeze({
	rings = "Rings %d/%d · ×%.1f",
	gold = "+%d",
})

function DiveCombo.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, DiveCombo.TEXT
	local t, UDim2 = Theme.base, rbx.UDim2 -- device-check: ignore (art inside the slot)
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local chip = new("TextLabel", {
		Name = "DiveCombo",
		Visible = false,
		BackgroundColor3 = rbx.Color3.fromHex(t.paper),
		BackgroundTransparency = 0,
		TextColor3 = rbx.Color3.fromHex(t.ink),
		TextStrokeTransparency = 1,
	})
	chip.FontFace, chip.TextSize =
		Theme.font("label", rbx.Font, rbx.Enum), Theme.size("label", d.phone)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, chip)
	new("UITextSizeConstraint", { MinTextSize = 14 }, chip)
	d.fit(chip, d.slots.diveCombo)
	chip.Parent = d.layer("Game")
	local pop = new("TextLabel", { -- the gold ring's "+450", floating over the chip
		Name = "Pop",
		Visible = false,
		Size = UDim2.fromScale(0.4, 1),
		AnchorPoint = rbx.Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, -0.1), -- device-check: ignore (the pop floats over the chip)
		BackgroundTransparency = 1,
		TextColor3 = rbx.Color3.fromHex(t.premium),
		TextStrokeTransparency = 1,
	}, chip)
	pop.FontFace, pop.TextSize = chip.FontFace, Theme.size("label", d.phone)
	new("UITextSizeConstraint", { MinTextSize = 14 }, pop)

	local api, combo, last = {}, 0, 0
	function api.show()
		combo, last, chip.Visible, chip.TextTransparency = 0, 0, true, 0
	end
	function api.hide()
		chip.Visible, pop.Visible = false, false
	end
	-- Ring i of the course passed: bump the combo, chime a step higher, pop a gold ring.
	function api.ring(i: number, o: { gold: boolean?, fast: boolean? })
		combo, last = combo + 1, i
		chip.Text = string.format(text.rings, i, d.spec.rings.count, 1 + S.COMBO_STEP * combo)
		chip.TextTransparency = 0
		d.juice.sound("ringChime", combo)
		d.motion.scale(chip, "pulse")
		if o.gold then
			pop.Text = string.format(
				text.gold,
				S.points(i, d.spec.rings.count, true, o.fast == true, combo)
			)
			pop.Visible = true
			d.delay(0.8, function()
				pop.Visible = false
			end)
		end
	end
	function api.miss() -- a ring went by: the combo breaks back to ×1, dimmed
		combo = 0
		chip.Text = string.format(text.rings, last, d.spec.rings.count, 1)
		chip.TextTransparency = 0.55
	end
	return api
end

return DiveCombo
