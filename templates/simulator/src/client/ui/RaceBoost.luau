--!strict
-- RaceBoost (#1756 R3, #1853): the gust meter and BOOST button, lower-right where Jump
-- sits outside a race. The button dims below `RaceTrack.BOOST.cost`; rings pop a "+",
-- drafting streams a streak down the meter's edge, "SLIPSTREAM" lights at DRAFT_AFTER.
local RaceBoost = {}

RaceBoost.TEXT = table.freeze({
	boost = "BOOST",
	pop = "+",
	slip = "SLIPSTREAM",
})

function RaceBoost.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, RaceBoost.TEXT
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the slot)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(class: string, parent: any, props: { [string]: any }, role: string?): any
		local l = new(class, props, parent)
		l.BackgroundTransparency = props.BackgroundTransparency or 1
		l.TextStrokeTransparency, l.TextColor3 = 1, props.TextColor3 or hex("ink")
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end

	local strip = new("Frame", {
		Name = "RaceBoost",
		Visible = false,
		BackgroundTransparency = 1,
	})
	d.fit(strip, d.slots.raceBoost)
	strip.Parent = d.layer("Panels") -- the HUD layer hides for the run (#1862)
	local art = d.meter(rbx, Theme, S, strip) -- RaceMeter.build
	local pop = label("TextLabel", strip, {
		Name = "Pop",
		Visible = false,
		Size = UDim2.fromScale(0.3, 0.1),
		Position = UDim2.fromScale(0.04, 0), -- device-check: ignore (the "+" over the meter)
		TextColor3 = hex("premium"),
		Text = text.pop,
	}, "number")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, pop)
	local boost = label("TextButton", strip, {
		Name = "Boost",
		Size = UDim2.fromScale(0.56, 0.3),
		Position = UDim2.fromScale(0.4, 0.59), -- device-check: ignore (the button inside the slot)
		Text = text.boost,
		AutoButtonColor = false,
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"), -- white on accent, outlined like the action tiles
	}, "heading") -- the bold BOOST (#1862)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.bold }, boost)
	local slip = label("TextLabel", strip, {
		Name = "Slip",
		Visible = false,
		Size = UDim2.fromScale(0.62, 0.14),
		Position = UDim2.fromScale(0.36, 0.42), -- device-check: ignore (the chip over the button)
		Text = text.slip,
		BackgroundColor3 = hex("kraft"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	})
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, slip)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, slip)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, boost)
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), boost

	local popGen = 0
	local api = {}
	function api.hide()
		strip.Visible = false
	end
	-- render({ meter, drafted }): the fill, the dim under cost, the chip. nil hides.
	function api.render(state: any)
		if state == nil then
			return api.hide()
		end
		strip.Visible = true
		local m = math.clamp(state.meter or 0, 0, 1)
		art.fill.Size = UDim2.fromScale(1, m)
		local afford = m >= S.BOOST.cost
		boost.TextTransparency = if afford then 0 else 0.4
		boost.BackgroundTransparency = if afford then 0 else 0.35
		local drafted = state.drafted or 0
		slip.Visible = drafted >= S.DRAFT_AFTER
		art.streak.Visible = drafted > 0
	end
	function api.step(clock: number) -- the streak runs the edge while drafting
		if art.streak.Visible then
			local u = (clock % 0.9) / 0.9 -- the streak takes 0.9 s to run the edge
			art.streak.Position = UDim2.fromScale(-0.075, u * 0.88) -- device-check: ignore (the streak rides the edge)
		end
	end
	function api.ring() -- a boost ring ticks the meter; the "+" pops over it
		pop.Visible, popGen = true, popGen + 1
		d.motion.scale(pop, "pulse")
		local gen = popGen
		d.delay(0.7, function()
			if popGen == gen then
				pop.Visible = false
			end
		end)
	end
	boost.Activated:Connect(d.boost)
	return api
end

return RaceBoost
