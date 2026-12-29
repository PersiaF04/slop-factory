--!strict
-- Patchwork Climb's in-run HUD (#1756 O4): a stage card top-left under the balances
-- naming the climb (or the Stitch Tower's floor) with its skull-free Falls chip and the
-- live star preview, the run clock and its par marker top-right beside the action stack,
-- and the checkpoint pips in a top-centre strip. The Sync's `hud` field drives
-- render(hud, mode): every number is the server's, nil hides it all. The clock goes warm
-- past par — the 3-star window closing; each new fall wobbles its chip, each newly taken
-- pip pops lit. Fully dep-injected (Lune-safe); the sync lane wires the one mount line.
local ObbyHud = {}

-- The run clock reads "m:ss.t"; the par marker "m:ss" (pars land on whole seconds).
local function clock(t: number): string
	local s = math.floor(t)
	return string.format("%d:%02d.%d", s // 60, s % 60, math.floor(t * 10) % 10)
end
local function mins(t: number): string
	local s = math.floor(t)
	return string.format("%d:%02d", s // 60, s % 60)
end

function ObbyHud.mount(d: any)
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
	local function round(gui: any, r: number, edge: number?): any -- corners, and an ink edge
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end
	local function label(props: { [string]: any }, parent: any): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font("body", rbx.Font, rbx.Enum), Theme.size("body", d.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return new("TextLabel", props, parent)
	end
	-- A paper card on a kraft sheet peeking 4 px under it, as every paper surface.
	local function card(parent: any, name: string, slot: any): (any, any)
		local root =
			new("Frame", { Name = name, BackgroundTransparency = 1, Visible = false }, parent)
		d.Fit.apply(root, slot)
		local sheet
		for i, tone in { "kraft", "paper" } do
			sheet = new("Frame", {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
				BackgroundColor3 = hex(tokens[tone]),
			}, root)
			round(sheet, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
		end
		return root, sheet
	end

	-- Top-left: the stage card — the climb's name over its Falls chip and the live stars.
	local stageRoot, stageCard = card(d.layer, "ObbyStage", d.slots.stage)
	local name = new("TextLabel", {
		Name = "Name",
		Size = UDim2.fromScale(0.9, 0.42),
		Position = UDim2.fromScale(0.05, 0.05), -- device-check: ignore (a row inside the card)
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, stageCard)
	local falls = new("Frame", {
		Name = "Falls",
		Size = UDim2.fromScale(0.4, 0.38),
		Position = UDim2.fromScale(0.05, 0.56), -- device-check: ignore (the chip inside the card)
		BackgroundColor3 = hex(tokens.ink),
	}, stageCard)
	round(falls, Theme.radius.small)
	local fallsText = label({
		Name = "Count",
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1), -- device-check: ignore (the chip's line)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(tokens.chalk),
	}, falls)
	local starsBox = new("Frame", {
		Name = "Stars",
		Size = UDim2.fromScale(0.5, 0.38),
		Position = UDim2.fromScale(0.45, 0.56), -- device-check: ignore (the row inside the card)
		BackgroundTransparency = 1,
	}, stageCard)
	local stars = {}
	for i = 1, 3 do
		stars[i] = new("TextLabel", {
			Name = `Star{i}`,
			Size = UDim2.fromScale(0.32, 1),
			Position = UDim2.fromScale(0.34 * (i - 1), 0), -- device-check: ignore (a star in the row)
			BackgroundTransparency = 1,
			FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
			TextSize = Theme.size("heading", d.phone),
			Text = d.text.starDim,
			TextColor3 = hex(tokens.ink),
		}, starsBox)
	end

	-- Top-centre: the checkpoint pips, lit in order; each is a rounded dot — ink-outlined
	-- while open, filled accent once taken — with a gap between them.
	local pips =
		new("Frame", { Name = "ObbyPips", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(pips, d.slots.pips)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = rbx.UDim.new(0, 6),
	}, pips)
	local flags: { { root: any, flag: any, lit: boolean } }, pipsFor = {}, 0
	local function build(of: number)
		for _, f in flags do
			f.root:Destroy()
		end
		flags, pipsFor = {}, of
		for i = 1, of do
			local root = new("Frame", {
				Name = `Pip{i}`,
				LayoutOrder = i,
				Size = UDim2.new(1 / of, -6, 0.9, 0),
				BackgroundTransparency = 1,
			}, pips)
			local flag = new("Frame", {
				Name = "Flag",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromScale(0.9, 0.9),
				Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the dot centred in its cell)
				BackgroundTransparency = 1,
			}, root)
			-- The cell is wide or tall by orientation; the dot takes its short side.
			new("UIAspectRatioConstraint", { AspectRatio = 1 }, flag)
			new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, flag)
			new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, flag)
			table.insert(flags, { root = root, flag = flag, lit = false })
		end
	end

	-- Top-right: the run clock, with the par marker on its own line under it.
	local timerRoot, timerCard = card(d.layer, "ObbyTimer", d.slots.timer)
	local clockLine = new("TextLabel", {
		Name = "Clock",
		Size = UDim2.fromScale(0.9, 0.5),
		Position = UDim2.fromScale(0.05, 0.04), -- device-check: ignore (a row inside the card)
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, timerCard)
	local par = label({
		Name = "Par",
		Size = UDim2.fromScale(0.9, 0.36),
		Position = UDim2.fromScale(0.05, 0.56), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, timerCard)

	local lastDeaths
	local api = {}
	function api.render(hud: any, mode: string?)
		local on = hud ~= nil
		stageRoot.Visible, timerRoot.Visible, pips.Visible = on, on, on
		if not on then
			return
		end
		name.Text = string.format(if mode == "tower" then d.text.tower else d.text.stage, hud.stage)
		fallsText.Text = string.format(d.text.falls, hud.deaths)
		if lastDeaths and hud.deaths > lastDeaths and d.motion then
			d.motion.scale(falls, "rock") -- the chip's once-a-fall wobble
		end
		lastDeaths = hud.deaths
		clockLine.Text = clock(hud.time)
		clockLine.TextColor3 =
			hex(if hud.time > hud.par then tokens.accent else Theme.textOn(tokens, "paper"))
		par.Text = string.format(d.text.par, mins(hud.par))
		if pipsFor ~= hud.of then
			build(hud.of)
		end
		for i, f in flags do
			local lit = i <= hud.checkpoint
			if lit and not f.lit then
				f.flag.BackgroundTransparency = 0
				f.flag.BackgroundColor3 = hex(tokens.accent)
				if d.motion then
					d.motion.scale(f.root, "pulse") -- a taken pip pops once
				end
			elseif not lit then
				f.flag.BackgroundTransparency = 1
			end
			f.lit = lit
		end
		-- The stars the run is on track for right now: time and deaths against par.
		local earned = d.ObbyStage.stars({ par = hud.par } :: any, hud.time, hud.deaths)
		for i, s in stars do
			s.Text = if i <= earned then d.text.star else d.text.starDim
			s.TextColor3 = hex(if i <= earned then tokens.premium else tokens.ink)
		end
	end
	return api
end

-- The live game's side: Theme/Slots/ObbyStage/MinigameSession from ReplicatedStorage.
function ObbyHud.roblox(env: any): any
	local RS = game:GetService("ReplicatedStorage")
	local Sim, Framework = RS.Simulator, RS.Framework
	local Theme: any, Slots = require(Sim.Theme), require(Sim.Slots)
	return {
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = require(Framework.device.Device).read().smallScreen,
		Fit = require(Framework.device.Fit),
		layer = env.layers.get("Game"),
		ObbyStage = require(Sim.ObbyStage),
		slots = { stage = Slots.obbyStage, timer = Slots.obbyTimer, pips = Slots.obbyPips },
		text = require(Sim.MinigameSession).TEXT,
	}
end

return ObbyHud
