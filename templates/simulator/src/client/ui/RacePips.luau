--!strict
-- RacePips (#1756 R3, #1853): the checkpoint pip strip for the lap — RaceTrack's
-- CHECKPOINTS dots in a row, `set(filled)` lighting the ones `run.next` passed.
local RacePips = {}

-- build(rbx, Theme, S, parent): the pip row and `set(filled)` for the lap's count.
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
		Size = UDim2.fromScale(0.94, 0.36),
		Position = UDim2.fromScale(0.03, 0.56), -- device-check: ignore (the pip row inside the strip)
		BackgroundTransparency = 1,
	}, parent)
	local w, dots = 1 / S.CHECKPOINTS, {}
	for i = 1, S.CHECKPOINTS do
		local dot = new("Frame", {
			Name = `Pip{i}`,
			Size = UDim2.fromScale(w * 0.7, 0.5),
			Position = UDim2.fromScale((i - 0.85) * w, 0.25), -- device-check: ignore (a pip)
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
	return {
		row = row,
		set = function(filled: number)
			for i = 1, S.CHECKPOINTS do
				local lit = i <= filled
				dots[i].BackgroundTransparency = if lit then 0 else 0.75
				dots[i].BackgroundColor3 = rbx.Color3.fromHex(if lit then t.accent else t.ink)
			end
		end,
	}
end

return RacePips
