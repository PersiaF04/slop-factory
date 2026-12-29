--!strict
-- RacePips (#1756 R3, #1853, relayout #1862): the lap's checkpoint dots for the
-- top-strip row — CHECKPOINTS 5 px dots in Offset (24 at a 6 px pitch fill the same
-- 140 px the sixteen 7 px dots did, #1756), `set` fills the ones passed
-- accent, and `step` pulses the next.
local RacePips = {}

RacePips.DOT = 5 -- px, per the strip layout
RacePips.PITCH = 6 -- dot plus its gap

-- build(rbx, Theme, S, parent): the dot row and `set(filled)` / `step(clock)`.
function RacePips.build(rbx: any, Theme: any, S: any, parent: any)
	local t, UDim2 = Theme.base, rbx.UDim2 -- device-check: ignore (art inside the strip)
	local function new(class: string, props: { [string]: any }, p: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = p
		return o
	end
	local row = new("Frame", {
		Name = "Pips",
		Visible = false,
		Size = UDim2.fromOffset(S.CHECKPOINTS * RacePips.PITCH - 4, RacePips.DOT), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Position = UDim2.fromOffset(0, 13), -- device-check: ignore (centred in the 34 px row)
		BackgroundTransparency = 1,
	}, parent)
	local dots = {}
	for i = 1, S.CHECKPOINTS do
		local dot = new("Frame", {
			Name = `Pip{i}`,
			AnchorPoint = rbx.Vector2.new(0, 0.5),
			Size = UDim2.fromOffset(RacePips.DOT, RacePips.DOT), -- device-check: ignore (content sizes are Offset px per the strip layout)
			Position = UDim2.fromOffset((i - 1) * RacePips.PITCH, RacePips.DOT / 2), -- device-check: ignore (a pip)
			BackgroundColor3 = rbx.Color3.fromHex(t.ink),
			BackgroundTransparency = 0.75,
		}, row)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, dot) -- round pips
		new(
			"UIStroke",
			{ Color = rbx.Color3.fromHex(t.ink), Thickness = Theme.stroke.hairline },
			dot
		)
		dots[i] = dot
	end
	local filled = 0
	return {
		row = row,
		dots = dots,
		set = function(n: number)
			filled = n
			for i = 1, S.CHECKPOINTS do
				local lit = i <= n
				dots[i].BackgroundTransparency = if lit then 0 else 0.75
				dots[i].BackgroundColor3 =
					rbx.Color3.fromHex(if lit or i == n + 1 then t.accent else t.ink)
			end
		end,
		step = function(clock: number) -- the next checkpoint's dot pulses
			local nextDot = dots[filled + 1]
			if nextDot then
				nextDot.BackgroundTransparency = 0.25 + 0.35 * math.abs(math.sin(clock * 5))
			end
		end,
	}
end

return RacePips
