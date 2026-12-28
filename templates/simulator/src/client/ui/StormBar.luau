--!strict
-- Storm Breaker's server-wide HP bar (#1830 P3): the paper card up top that only shows in
-- `warn` and `fight` on StormBreaker's shared clock. Warn counts down with a rumble shake
-- via the injected juice; fight paints a heading STORM with phase pips, the pooled HP
-- number on its track (phase notches at 2/3 and 1/3), and hit/crit chips — the crit chip
-- flashes premium gold each time the count ticks. While stunned the line reads "Stunned!"
-- and the fill goes close-red. A burst's contribution card rides the same slot: a huge
-- rank, the split's orbs beside their icon. P2 wires it; nothing mounts it yet.
local StormBar = {}

StormBar.TEXT = table.freeze({
	warn = "Storm incoming %s",
	title = "STORM · Phase %d · %s",
	hits = "hits %d",
	crits = "crits %d",
	stunned = "Stunned!",
	pip = "●",
	rank = "#%d",
	result = "of %d · %d crits",
	orbs = "+%s",
})

function StormBar.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local UDim = rbx.UDim.new
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local card -- the paper face; labels and the track live on it
	local function label(
		name: string,
		pos: any,
		size: any,
		role: string,
		color: string,
		parent: any?
	): any
		return new("TextLabel", {
			Name = name,
			Position = pos,
			Size = size,
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, d.phone),
			TextColor3 = hex(color),
			TextTruncate = rbx.Enum.TextTruncate.AtEnd,
		}, parent or card)
	end
	local function chip(
		name: string,
		x: number,
		parent: any
	): any -- a small kraft pill for hit/crit counts
		local c = new("Frame", {
			Name = name,
			Position = UDim2.fromScale(x, 0.78),
			Size = UDim2.fromScale(0.24, 0.18),
			BackgroundColor3 = hex(tokens.kraft),
		}, parent)
		new("UICorner", { CornerRadius = UDim(0.5, 0) }, c)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, c)
		label(
			name .. "Text",
			UDim2.fromScale(0, 0),
			UDim2.fromScale(1, 1),
			"label",
			Theme.textOn(tokens, "kraft"),
			c
		)
		return c
	end
	local function clock(secs: number): string -- 0:24, 2:59
		return string.format("%d:%02d", secs // 60, math.floor(secs % 60))
	end
	-- A paper card on a kraft sheet peeking 4 px under it, as every paper surface.
	local root =
		new("Frame", { Name = "StormBar", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	for i, tone in { "kraft", "paper" } do
		card = new("Frame", {
			Name = if i == 2 then "Card" else "Peek",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		new("UICorner", { CornerRadius = UDim(0, Theme.radius.large) }, card)
		if i == 2 then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, card)
		end
	end
	local ink = Theme.textOn(tokens, "paper")
	local s = UDim2.fromScale
	-- Warn paint, the fight HUD and the burst card ride three overlays on the card.
	local function overlay(name: string): any
		return new("Frame", { Name = name, Size = s(1, 1), BackgroundTransparency = 1 }, card)
	end
	local warn = label("Warn", s(0.04, 0.3), s(0.92, 0.4), "heading", ink)
	local fight, result, pips = overlay("Fight"), overlay("Result"), {}
	local title = label("Title", s(0.04, 0.06), s(0.92, 0.36), "heading", ink, fight)
	for i = 1, 3 do -- three dots over the title: lit up to the fight's phase
		pips[i] = label(
			`Pip{i}`,
			s(0.04 + (i - 1) * 0.06, 0.42),
			s(0.05, 0.14),
			"number",
			tokens.ink,
			fight
		)
		pips[i].Text = StormBar.TEXT.pip
	end
	local track = new("Frame", {
		Name = "Track",
		Size = UDim2.new(0.92, 0, 0, 22), -- device-check: ignore (the HP track is 22 px)
		Position = s(0.04, 0.56),
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 0.8,
	}, fight)
	new("UICorner", { CornerRadius = UDim(0, Theme.radius.small) }, track)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.sky),
	}, track)
	new("UICorner", { CornerRadius = UDim(0, Theme.radius.small) }, fill)
	local hpText = label("Hp", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), "number", ink, track)
	hpText.ZIndex = 3
	for i, at in { 2 / 3, 1 / 3 } do -- the phase boundaries
		new("Frame", {
			Name = "Notch" .. i,
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.new(0, 2, 1, 0), -- device-check: ignore (a 2px hairline)
			Position = UDim2.fromScale(at, 0),
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, track)
	end
	local kraftText = Theme.textOn(tokens, "kraft")
	local hitsChip = chip("Hits", 0.26, fight)
	local critsChip = chip("Crits", 0.52, fight)
	local rank = label("Rank", s(0.04, 0.05), s(0.4, 0.7), "heading", ink, result)
	local orbIcon = d.icon and d.icon("static") -- the burst's orb medallion, if the icon dep exists
	if orbIcon then
		orbIcon.Name, orbIcon.Parent = "Orb", result
		orbIcon.Position, orbIcon.Size = s(0.44, 0.14), UDim2.new(0.08, 0, 0.55, 0)
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, orbIcon)
	end
	local orbs = label("Orbs", s(0.54, 0.14), s(0.42, 0.5), "number", ink, result)
	local rankLine = label("Line", s(0.44, 0.6), s(0.52, 0.3), "body", ink, result)

	local api = { root = root }
	local mode, litCrits = "off", -1
	local function vis(w: boolean, f: boolean, r: boolean)
		warn.Visible, fight.Visible, result.Visible = w, f, r
	end
	function api.render(v: any)
		if v == nil then
			root.Visible, mode = false, "off"
			return
		end
		if v.result then -- the burst's contribution card rides the same slot
			local r = v.result
			root.Visible = true
			vis(false, false, true)
			rank.Text = string.format(StormBar.TEXT.rank, r.rank)
			orbs.Text = string.format(StormBar.TEXT.orbs, d.fmt(r.orbs))
			rankLine.Text = string.format(StormBar.TEXT.result, r.players, r.crits)
			mode = "result"
			return
		end
		local state, into = d.storm.state(v.now)
		if state == "calm" then -- the bar only rides in warn and fight
			root.Visible, mode = false, "off"
			return
		end
		root.Visible = true
		if state == "warn" then
			vis(true, false, false)
			warn.Text = string.format(StormBar.TEXT.warn, clock(d.storm.WARN - into))
			if mode ~= "warn" and d.juice then -- one rumble as the storm rolls in
				d.juice.shake("boss")
			end
			mode = "warn"
			return
		end
		vis(false, true, false)
		local phase = d.storm.phase(v.hp.left, v.hp.max)
		title.Text = string.format(StormBar.TEXT.title, phase, clock(d.storm.FIGHT - into))
		for i, pip in pips do
			pip.TextColor3 = hex(if i <= phase then tokens.accent else tokens.ink)
			pip.TextTransparency = if i <= phase then 0 else 0.7
		end
		fill.Size = UDim2.fromScale(math.clamp(v.hp.left / v.hp.max, 0, 1), 1)
		hpText.Text = string.format("%s/%s", d.fmt(v.hp.left), d.fmt(v.hp.max))
		local stunned = v.stunUntil ~= nil and v.stunUntil > v.now
		local crits = v.crits or 0 -- a tick paints the crit chip premium gold for this render
		if mode ~= "fight" then -- a fresh fight's first paint isn't a tick
			litCrits = crits
		end
		hitsChip.HitsText.Text = string.format(StormBar.TEXT.hits, v.hits or 0)
		critsChip.CritsText.Text = string.format(StormBar.TEXT.crits, crits)
		critsChip.CritsText.TextColor3 =
			hex(if not stunned and crits > litCrits then tokens.premium else kraftText)
		litCrits = crits
		fill.BackgroundColor3 = hex(if stunned then tokens.close else tokens.sky) -- close-red while stunned
		if stunned then
			hitsChip.HitsText.Text = StormBar.TEXT.stunned
		end
		mode = "fight"
	end
	return api
end

return StormBar
