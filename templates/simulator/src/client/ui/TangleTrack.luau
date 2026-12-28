--!strict
-- TangleTrack (#1756 T3, #1827): the Tangle Duels bar's static art — the paper track, the
-- accent zone and premium perfect core (sized per round by the caller), the ink marker,
-- the rival's faint ghost tick, two round-win pips a side, the judged tap's pop chip and
-- the result line. TangleBar drives these from the contract; everything sits on opaque
-- light fills so TextInk keeps the ink dark.
--
--   local t = TangleTrack.build(rbx, Theme, root)
--   t.zone.Size = UDim2.fromScale(S.ROUND[r].zone, 1)   -- per round

local TangleTrack = {}

function TangleTrack.build(rbx: any, Theme: any, root: any)
	local t = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (art inside the slot-placed bar)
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
	local function box(props: { [string]: any }, fill: string, clear: number): any
		local o = new("Frame", props, root)
		o.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		o.BackgroundColor3, o.BackgroundTransparency = hex(fill), clear
		return o
	end

	local track = box({
		Name = "Track",
		Position = UDim2.fromScale(0.5, 0.62), -- device-check: ignore (the bar inside the slot)
		Size = UDim2.fromScale(1, 0.28),
	}, "paper", 0)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, track)
	local zone = new("Frame", {
		Name = "Zone",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the zone inside the track)
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0.45,
	}, track)
	local core = new("Frame", {
		Name = "Core",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the core inside the track)
		BackgroundColor3 = hex("premium"),
		BackgroundTransparency = 0.15,
	}, track)
	local marker = new("Frame", {
		Name = "Marker",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the marker rides the bar)
		Size = UDim2.fromScale(0.02, 1),
		BackgroundColor3 = hex("ink"),
	}, track)
	local ghost = new("Frame", {
		Name = "Ghost",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.02, 0.7),
		BackgroundColor3 = hex("ink"),
		BackgroundTransparency = 0.75,
		Visible = false,
	}, track)
	local pips = {}
	for _, side in
		{
			{ name = "Me", off = -0.06, fill = "accent" },
			{ name = "Rival", off = 0.06, fill = "skyDeep" },
		}
	do
		for i = 1, 2 do
			local p = new("Frame", {
				Name = `{side.name}{i}`,
				AnchorPoint = rbx.Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + side.off * i, 0.5), -- device-check: ignore (pips flank the bar)
				Size = UDim2.fromScale(0.035, 0.34),
				BackgroundColor3 = hex(side.fill),
				Visible = false,
			}, track)
			new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, p)
			pips[`{side.name}{i}`] = p
		end
	end
	local pop = new("TextLabel", {
		Name = "Pop",
		Visible = false,
		Size = UDim2.fromScale(0.2, 0.5),
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, -0.6), -- device-check: ignore (the chip floats over the bar)
		BackgroundTransparency = 1,
		TextStrokeTransparency = 1,
	}, track)
	pop.FontFace, pop.TextColor3 = Theme.font("label", rbx.Font, rbx.Enum), hex("ink")
	pop.TextSize = Theme.size("label", false)
	-- The result line's own paper fill: root is transparent, so its ink needs it.
	local result = new("TextLabel", {
		Name = "Result",
		Visible = false,
		Size = UDim2.fromScale(0.6, 0.2),
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.18), -- device-check: ignore (the result line over the bar)
		BackgroundTransparency = 0,
		BackgroundColor3 = hex("paper"),
		TextStrokeTransparency = 1,
	}, root)
	result.FontFace, result.TextColor3 = Theme.font("label", rbx.Font, rbx.Enum), hex("ink")
	result.TextSize = Theme.size("label", false)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, result)
	return {
		track = track,
		zone = zone,
		core = core,
		marker = marker,
		ghost = ghost,
		pips = pips,
		pop = pop,
		result = result,
	}
end

return TangleTrack
