--!strict
-- RaceMeter (#1756 R3, #1853): the gust meter's static art for RaceBoost — the dark
-- track, the accent fill growing from the floor, the paper notch at the boost cost,
-- and the chalk streak that streams the edge while drafting.
local RaceMeter = {}

-- build(rbx, Theme, S, parent): the meter, its fill, the cost notch and the streak.
function RaceMeter.build(rbx: any, Theme: any, S: any, parent: any)
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the slot)
	local function new(class: string, props: { [string]: any }, p: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = p
		return o
	end
	local meter = new("Frame", {
		Name = "Meter",
		Size = UDim2.fromScale(0.3, 0.78),
		Position = UDim2.fromScale(0.04, 0.11), -- device-check: ignore (the meter inside the slot)
		BackgroundColor3 = rbx.Color3.fromHex(t.ink),
		BackgroundTransparency = 0.3, -- faint over the sky read as broken on the capture (#1862)
	}, parent)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, meter)
	new("UIStroke", { Color = rbx.Color3.fromHex(t.ink), Thickness = Theme.stroke.regular }, meter) -- the framed gauge (#1862)
	local fill = new("Frame", {
		Name = "Fill",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromScale(1, 0),
		Position = UDim2.fromScale(0, 1), -- device-check: ignore (the fill grows from the floor)
		BackgroundColor3 = rbx.Color3.fromHex(t.accent),
		BackgroundTransparency = 0,
	}, meter)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, fill)
	local notch = new("Frame", { -- a burst is affordable when the fill clears it
		Name = "Notch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(1.3, 0.03),
		Position = UDim2.fromScale(0.5, 1 - S.BOOST.cost), -- device-check: ignore (the cost notch)
		BackgroundColor3 = rbx.Color3.fromHex(t.paper),
		BackgroundTransparency = 0,
	}, meter)
	local streak = new("Frame", { -- drafting streams a sliver down the edge
		Name = "Streak",
		Visible = false,
		Size = UDim2.fromScale(1.15, 0.12),
		Position = UDim2.fromScale(-0.075, 0), -- device-check: ignore (the streak parks at the top)
		BackgroundColor3 = rbx.Color3.fromHex(t.chalk),
		BackgroundTransparency = 0.15,
	}, meter)
	return { meter = meter, fill = fill, notch = notch, streak = streak }
end

return RaceMeter
