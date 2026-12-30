--!strict
-- RaceCard (#1756 R3, #1853, #1862): the placement card at the finish — the place
-- inside a podium-ringed medal disc (the hero), your time, the ghost gap beside
-- the paid prize, a tip line ("2 boost rings missed"), and Again / Leave chips.
local PaperPanel = require("./PaperPanel")

local RaceCard = {}

RaceCard.TEXT = table.freeze({
	title = "Race",
	place = "%s",
	time = "%d:%05.2f",
	best = "Best %d:%05.2f",
	gap = "%+.1f s",
	reward = "+%d %s",
	again = "Again",
	leave = "Leave",
	row = "%s %s",
	bot = "%s (Bot)",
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

	-- The card rides the torn-paper PaperPanel (#1902 R7); its X is a second Leave.
	local card, body, close = PaperPanel.new(d, { title = text.title, image = d.paper })
	card.Name, card.Visible = "RaceCard", false
	d.fit(card, d.slots.raceCard)
	card.Parent = d.layer("Game") -- never the plaza HUD (#1756 R-PODIUM)
	close.Activated:Connect(function()
		d.leave()
	end)
	-- TB-3 (#1862): the text rides the device scale — a tablet's 1.7 lands the place
	-- at ~51 px, the time ~28 px and every label ≥ ~19 px (the 17 px median bar).
	-- Re-read per render: at mount the emulated device's viewport hasn't settled,
	-- so a scale captured once here floors every device at the phone sizes (#1914).
	local function resize()
		local s = if d.scale then math.max(1, d.scale()) else 1
		return {
			place = math.floor(30 * s),
			time = math.floor(17 * s),
			label = math.max(14, math.floor(11 * s)),
		}
	end
	-- The medal: a paper disc ringed in the podium colour; the ordinal is the hero.
	local medal = new("Frame", {
		Name = "Medal",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0, 0, 0.32, 0), -- aspect 1: a disc of the body's height
		Position = UDim2.fromScale(0.5, 0.02), -- device-check: ignore (rows inside the card)
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	}, body)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, medal)
	local medalEdge =
		new("UIStroke", { Color = hex("premium"), Thickness = Theme.stroke.regular }, medal)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, medal)
	local place = label("TextLabel", medal, {
		Name = "Place",
		Size = UDim2.fromScale(1, 1),
	}, "heading")
	local time = label("TextLabel", body, {
		Name = "Time",
		Size = UDim2.fromScale(0.5, 0.11),
		Position = UDim2.fromScale(0.25, 0.35), -- device-check: ignore (rows inside the card)
	}, "number")
	-- The personal best under the time (#1756): the server's saved best, accent when
	-- this run just beat it; hidden while no best is recorded.
	local best = label("TextLabel", body, {
		Name = "Best",
		Visible = false,
		Size = UDim2.fromScale(0.7, 0.1),
		Position = UDim2.fromScale(0.15, 0.465), -- device-check: ignore (rows inside the card)
	})
	local gap = label("TextLabel", body, {
		Name = "Gap",
		Size = UDim2.fromScale(0.44, 0.1),
		Position = UDim2.fromScale(0.04, 0.575), -- device-check: ignore (rows inside the card)
	})
	-- The paid podium prize fills the body's middle row beside the gap (#1862).
	local reward = label("TextLabel", body, {
		Name = "Reward",
		Visible = false,
		Size = UDim2.fromScale(0.44, 0.1),
		Position = UDim2.fromScale(0.52, 0.575), -- device-check: ignore (rows inside the card)
		TextColor3 = hex("premium"),
	})
	local tip = label("TextLabel", body, {
		Name = "Tip",
		Size = UDim2.fromScale(0.9, 0.1),
		Position = UDim2.fromScale(0.05, 0.685), -- device-check: ignore (rows inside the card)
	}, "body")
	local again = label("TextButton", body, {
		Name = "Again",
		Size = UDim2.fromScale(0.44, 0.15),
		Position = UDim2.fromScale(0.04, 0.80), -- device-check: ignore (the chips inside the card)
		Text = text.again,
		AutoButtonColor = false,
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0,
	})
	local leave = label("TextButton", body, {
		Name = "Leave",
		Size = UDim2.fromScale(0.44, 0.15),
		Position = UDim2.fromScale(0.52, 0.80), -- device-check: ignore (the chips inside the card)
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

	local left = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, body)
	for _, el in { medal, time, best, gap, reward, tip, again, leave } do
		el.Parent = left
	end
	local standings = new("Frame", {
		Size = UDim2.fromScale(0.47, 0.94),
		Position = UDim2.fromScale(0.51, 0.02), -- device-check: ignore (right column inside the card)
	}, body)
	standings.Name, standings.Visible, standings.BackgroundTransparency = "Standings", false, 1
	new("UIListLayout", { SortOrder = rbx.Enum.SortOrder.LayoutOrder }, standings)
	local rows = {}
	for i = 1, 8 do
		rows[i] = label("TextLabel", standings, {
			Name = `Racer{i}`,
			Visible = false,
			LayoutOrder = i,
			Size = UDim2.fromScale(1, 0.12),
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
		})
	end

	local api = {}
	function api.hide()
		card.Visible = false
	end
	-- The podium ring: gold, sky, accent — off the podium a plain ink edge.
	local MEDAL = table.freeze({ [1] = "premium", [2] = "sky", [3] = "accent" })
	-- result({ place, time, gap, reward, tip }): medal, time, gap and the paid prize.
	function api.result(o: any)
		local sz = resize()
		place.TextSize, time.TextSize = sz.place, sz.time
		best.TextSize = sz.label
		gap.TextSize, reward.TextSize, tip.TextSize = sz.label, sz.label, sz.label
		again.TextSize, leave.TextSize = sz.label, sz.label
		place.Text = ordinal(o.place or 1)
		medalEdge.Color = hex(MEDAL[o.place or 0] or "ink")
		time.Text = string.format(text.time, math.floor((o.time or 0) / 60), (o.time or 0) % 60)
		best.Visible = o.best ~= nil
		if o.best then
			best.Text = string.format(text.best, math.floor(o.best / 60), o.best % 60)
			best.TextColor3 = hex(if o.newBest then "accent" else "ink")
		end
		-- A DNF has no ghost gap — no "+0.0 s" line (#1902 R7).
		gap.Visible = o.gap ~= nil
		if o.gap then
			gap.Text = string.format(text.gap, o.gap)
			gap.TextColor3 = hex(if o.gap < 0 then "accent" else "close")
		end
		reward.Visible = o.reward ~= nil
		if o.reward then
			reward.Text = string.format(text.reward, o.reward.amount, o.reward.currency)
		end
		tip.Text = o.tip or ""
		local list: { any }? = o.standings and table.clone(o.standings :: any)
		local show = list ~= nil and #list > 0
		left.Size = UDim2.fromScale(if show then 0.49 else 1, 1)
		standings.Visible = show
		if show and list then
			table.sort(list, function(a: any, b: any)
				return (a.place or 9) < (b.place or 9)
			end)
			for i, r in rows do
				local e = list[i]
				r.Visible = e ~= nil
				if e then
					local who = if e.bot then string.format(text.bot, e.name) else e.name
					r.Text, r.TextSize =
						string.format(text.row, ordinal(e.place or i), who), sz.label
					r.BackgroundColor3 = hex(if e.you then "premium" else "sky")
					r.BackgroundTransparency = if e.you then 0 else 0.85
				end
			end
		end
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
