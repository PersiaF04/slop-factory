--!strict
-- Patchwork Climb's in-run HUD (#1800 O4): one chip with the stage label, the m:ss.t timer
-- and its par marker (ink until `time` passes `par`, then a warm warning), the ten checkpoint
-- flag pips under it, and a Falls chip top-right with the live `ObbyStage.stars` preview.
-- Every number is the server's `ObbyStage.Hud`; each newly lit pip gets a Motion pulse and
-- Falls wobbles once per new fall (both skipped under reduced motion).
local ObbyHud = {}

ObbyHud.WARM = "#d4563a" -- the over-par warning tone: the 3-star window has closed
ObbyHud.TEXT = table.freeze({
	stage = "Stage %d",
	tower = "Tower floor %d", -- set `hud.tower` or pass a Stage with .tower for this
	falls = "Falls %d",
	star = "★",
	starOff = "☆",
	time = "%d:%02d.%d",
	par = "par %d:%02d",
})

function ObbyHud.mount(d: any)
	local rbx, hex, s = d.rbx, d.rbx.Color3.fromHex, d.rbx.UDim2.fromScale
	local tokens, T = d.tokens, ObbyHud.TEXT
	local font = d.Theme.font("heading", rbx.Font, rbx.Enum)
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local root = new("Frame", {
		Name = "ObbyHud",
		Size = s(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, d.layer)
	local function chip(name: string, sl: any): any
		local c = new("Frame", { Name = name, BackgroundColor3 = hex(tokens.paper) }, root)
		d.fit(c, sl) -- Slots' px floor keeps the text lines at least 14pt
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, c)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, c)
		return c
	end
	local function label(parent: any, name: string, at: any, size: any, max: number): any
		local l = new("TextLabel", {
			Name = name,
			Position = at,
			Size = size,
			BackgroundTransparency = 1,
			FontFace = font,
			TextScaled = true,
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextColor3 = hex(tokens.ink),
		}, parent)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = max }, l)
		return l
	end
	local timerChip = chip("Timer", d.slots.obbyTimer)
	local stageText = label(timerChip, "Stage", s(0.05, 0.04), s(0.9, 0.3), 15)
	local time = label(timerChip, "Time", s(0.05, 0.3), s(0.9, 0.42), 26)
	local par = label(timerChip, "Par", s(0.05, 0.7), s(0.9, 0.28), 15)
	par.TextColor3 = hex(tokens.inkDim or tokens.ink)
	local pipsChip = chip("Pips", d.slots.obbyPips)
	local pips = {} :: { any }
	for i = 1, 10 do
		local pip = new("Frame", {
			Name = `Pip{i}`,
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = s((i - 0.5) / 10, 0.5),
			Size = s(0.055, 0.5),
			Rotation = 45,
			BackgroundColor3 = hex(tokens.paper2 or tokens.paper),
		}, pipsChip)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1 }, pip)
		pips[i] = pip
	end
	local fallsChip = chip("Falls", d.slots.obbyFalls)
	local fallsText = label(fallsChip, "Text", s(0.08, 0.06), s(0.88, 0.46), 16)
	local starsText = label(fallsChip, "Stars", s(0.08, 0.5), s(0.88, 0.44), 18)
	starsText.TextColor3 = hex("#c98a1f")

	local prev, lastDeaths = 0, 0
	local api = { root = root }
	function api.render(hud: any, stage: any?)
		root.Visible = hud ~= nil
		if not hud then
			return
		end
		local tower = hud.tower or (stage and stage.tower)
		stageText.Text = string.format(if tower then T.tower else T.stage, hud.stage)
		local sec = hud.time % 60
		time.Text = string.format(T.time, hud.time // 60, math.floor(sec), math.floor(sec % 1 * 10))
		par.Text = string.format(T.par, hud.par // 60, hud.par % 60)
		time.TextColor3 = hex(if hud.time > hud.par then ObbyHud.WARM else tokens.ink)
		for i, pip in pips do
			local on = i <= hud.checkpoint
			pip.BackgroundColor3 = hex(if on then tokens.accent else tokens.paper2 or tokens.paper)
			if on and i > prev and d.motion then
				d.motion.scale(pip, "pulse") -- a new flag pops as it lights
			end
		end
		prev = hud.checkpoint
		if hud.deaths ~= lastDeaths then
			fallsText.Text = string.format(T.falls, hud.deaths)
			if d.motion and hud.deaths > lastDeaths then
				d.motion.spring(8, function(v: number)
					fallsChip.Rotation = v
				end, 0.3, 5) -- one wobble per fall
			end
			lastDeaths = hud.deaths
		end
		local k = d.ObbyStage.stars(stage or { par = hud.par }, hud.time, hud.deaths)
		starsText.Text = string.rep(T.star, k) .. string.rep(T.starOff, 3 - k)
	end
	return api
end

return table.freeze(ObbyHud)
