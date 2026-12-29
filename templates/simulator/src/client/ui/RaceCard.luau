--!strict
-- RaceCard (#1756 R3, #1853): the placement card at the finish — the place huge,
-- your time and the gap to your ghost (negative in `accent`, positive in `close`),
-- a tip line ("2 boost rings missed"), and Again / Leave chips.
local RaceCard = {}

RaceCard.TEXT = table.freeze({
	place = "%s",
	time = "%d:%05.2f",
	gap = "%+.1f s",
	again = "Again",
	leave = "Leave",
})
local SUFFIX = table.freeze({ "st", "nd", "rd" })

local function ordinal(n: number): string
	return n .. (SUFFIX[n] or "th")
end

function RaceCard.new(d: any)
	local rbx, Theme, text = d.rbx, d.theme, RaceCard.TEXT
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

	local card = new("Frame", {
		Name = "RaceCard",
		Visible = false,
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	})
	d.fit(card, d.slots.raceCard)
	card.Parent = d.layer("Panels") -- the HUD layer hides for the run (#1862)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, card)
	local place = label("TextLabel", card, {
		Name = "Place",
		Size = UDim2.fromScale(0.6, 0.34),
		Position = UDim2.fromScale(0.2, 0.04), -- device-check: ignore (rows inside the card)
	}, "heading")
	local time = label("TextLabel", card, {
		Name = "Time",
		Size = UDim2.fromScale(0.5, 0.14),
		Position = UDim2.fromScale(0.25, 0.42), -- device-check: ignore (rows inside the card)
	}, "number")
	local gap = label("TextLabel", card, {
		Name = "Gap",
		Size = UDim2.fromScale(0.5, 0.12),
		Position = UDim2.fromScale(0.25, 0.57), -- device-check: ignore (rows inside the card)
	})
	local tip = label("TextLabel", card, {
		Name = "Tip",
		Size = UDim2.fromScale(0.9, 0.12),
		Position = UDim2.fromScale(0.05, 0.71), -- device-check: ignore (rows inside the card)
	}, "body")
	local again = label("TextButton", card, {
		Name = "Again",
		Size = UDim2.fromScale(0.44, 0.13),
		Position = UDim2.fromScale(0.04, 0.83), -- device-check: ignore (the chips inside the card)
		Text = text.again,
		AutoButtonColor = false,
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0,
	})
	local leave = label("TextButton", card, {
		Name = "Leave",
		Size = UDim2.fromScale(0.44, 0.13),
		Position = UDim2.fromScale(0.52, 0.83), -- device-check: ignore (the chips inside the card)
		Text = text.leave,
		AutoButtonColor = false,
		BackgroundColor3 = hex("skyDeep"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	})
	for _, b in { again, leave } do
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, b)
		local floor = rbx.Instance.new("UISizeConstraint")
		floor.MinSize, floor.Parent = Vector2.new(44, 44), b
	end

	local api = {}
	function api.hide()
		card.Visible = false
	end
	-- result({ place, time, gap, tip }): the podium line, your time, the ghost gap.
	function api.result(o: any)
		place.Text = ordinal(o.place or 1)
		time.Text = string.format(text.time, math.floor((o.time or 0) / 60), (o.time or 0) % 60)
		local g = o.gap or 0
		gap.Text = string.format(text.gap, g)
		gap.TextColor3 = hex(if g < 0 then "accent" else "close")
		tip.Text = o.tip or ""
		card.Visible = true
		d.motion.scale(card, "open")
	end
	again.Activated:Connect(function()
		d.again()
	end)
	leave.Activated:Connect(function()
		d.leave()
	end)
	return api
end

return RaceCard
