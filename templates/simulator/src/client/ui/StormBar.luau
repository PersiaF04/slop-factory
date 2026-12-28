--!strict
-- Storm Breaker's server-wide HP bar (#1830 P3): the paper card up top that only shows in
-- `warn` and `fight` on StormBreaker's shared clock. Warn counts down with a rumble shake
-- via the injected juice; fight paints the pooled HP with phase notches at 2/3 and 1/3,
-- the phase and seconds left, and "Your hits N · crits N" — the crits flash premium gold
-- each time the count ticks. While stunned the bar dims and the hits line reads "Stunned!".
-- A burst's contribution card rides the same slot. P2 wires it; nothing mounts it yet.
local StormBar = {}

StormBar.TEXT = table.freeze({
	warn = "Storm incoming %s",
	title = "Storm %s/%s · Phase %d · %s",
	hits = "Your hits %d · crits %d",
	stunned = "Stunned!",
	result = "#%d of %d · %d crits · +%s orbs",
})

function StormBar.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local card -- the paper face; labels and the track live on it
	local function label(name: string, y: number): any
		return new("TextLabel", {
			Name = name,
			Size = UDim2.fromScale(0.92, 0.26),
			Position = UDim2.fromScale(0.04, y), -- device-check: ignore (a row inside the card)
			BackgroundTransparency = 1,
			FontFace = Theme.font("body", rbx.Font, rbx.Enum),
			TextSize = Theme.size("body", d.phone),
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			TextTruncate = rbx.Enum.TextTruncate.AtEnd,
		}, card)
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
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, card)
		if i == 2 then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, card)
		end
	end
	local warn, title, hits = label("Warn", 0.37), label("Title", 0.06), label("Hits", 0.68)
	local result = label("Result", 0.37)
	local track = new("Frame", {
		Name = "Track",
		Size = UDim2.fromScale(0.92, 0.18),
		Position = UDim2.fromScale(0.04, 0.4), -- device-check: ignore (a row inside the card)
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 0.8,
	}, card)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, track)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.sky),
	}, track)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, fill)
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

	local api = { root = root }
	local mode, litCrits = "off", -1
	function api.render(v: any)
		if v == nil then
			root.Visible, mode = false, "off"
			return
		end
		if v.result then -- the burst's contribution card rides the same slot
			local r = v.result
			root.Visible = true
			result.Visible, warn.Visible, title.Visible, track.Visible, hits.Visible =
				true, false, false, false, false
			result.Text =
				string.format(StormBar.TEXT.result, r.rank, r.players, r.crits, d.fmt(r.orbs))
			mode = "result"
			return
		end
		local state, into = d.storm.state(v.now)
		if state == "calm" then -- the bar only rides in warn and fight
			root.Visible, mode = false, "off"
			return
		end
		root.Visible = true
		result.Visible = false
		local fight = state == "fight"
		warn.Visible, title.Visible, track.Visible, hits.Visible = not fight, fight, fight, fight
		if not fight then
			warn.Text = string.format(StormBar.TEXT.warn, clock(d.storm.WARN - into))
			if mode ~= "warn" and d.juice then -- one rumble as the storm rolls in
				d.juice.shake("boss")
			end
			mode = "warn"
			return
		end
		title.Text = string.format(
			StormBar.TEXT.title,
			d.fmt(v.hp.left),
			d.fmt(v.hp.max),
			d.storm.phase(v.hp.left, v.hp.max),
			clock(d.storm.FIGHT - into)
		)
		fill.Size = UDim2.fromScale(math.clamp(v.hp.left / v.hp.max, 0, 1), 1)
		local stunned = v.stunUntil ~= nil and v.stunUntil > v.now
		hits.Text = if stunned
			then StormBar.TEXT.stunned
			else string.format(StormBar.TEXT.hits, v.hits or 0, v.crits or 0)
		local crits = v.crits or 0 -- a tick paints the line premium gold for this render
		if mode ~= "fight" then -- a fresh fight's first paint isn't a tick
			litCrits = crits
		end
		hits.TextColor3 =
			hex(if not stunned and crits > litCrits then tokens.premium else tokens.ink)
		litCrits = crits
		fill.BackgroundTransparency = if stunned then 0.55 else 0 -- the bar dims
		mode = "fight"
	end
	return api
end

return StormBar
