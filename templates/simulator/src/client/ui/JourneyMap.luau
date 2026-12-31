--!strict
-- JourneyMap (#1181): the Journey pill's paper map of the sky zones (rules in shared/ZoneMap).
-- Islands on a sky sheet are joined by a curved dotted kite route, inked where you've flown; a
-- kite marks where you are and clouds cover locked zones with their price. Mounted on first
-- open, repainted only while it shows. Fly and Unlock are intents the server checks.
local ZoneSource = require("./ZoneSource")
local JourneyMap = {}

export type Deps = {
	config: any,
	zones: { any }?, -- the zones to draw (ZoneMap.zones, #1756); the spec's by default
	from: number?, -- the first one's zone number, for its island's label
	rules: any, -- Rules: abbreviate, times, HUD_TEXT
	map: any, -- shared/ZoneMap
	theme: any, -- shared/Theme
	env: any, -- the client env: motion, layers
	phone: boolean,
	player: Player,
	remotes: Instance,
	place: (card: GuiObject) -> (), -- Fit the card to Slots.panel
	have: () -> number, -- the train currency balance
	pad: boolean, -- a gamepad: open with the current zone's island selected
	roots: { [string]: any }, -- the menu cards, one open at a time (Panels)
	onRewards: () -> (), -- opens the Sky Journey reward track
}

local function round(gui: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = radius, gui
end

local function stroke(gui: GuiObject, colour: Color3, px: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Parent = colour, px, gui
	return s
end

function JourneyMap.mount(deps: Deps)
	local Theme, ZoneMap, Rules = deps.theme, deps.map, deps.rules
	local base, zones = Theme.base, deps.zones or deps.config.zones -- ZoneMap.zones (#1756)
	local function hex(name: string): Color3
		return Color3.fromHex(base[name])
	end
	local function mix(a: string, b: string, f: number): Color3
		return Color3.fromHex(Theme.mix(base[a], base[b], f))
	end
	local function text(gui: TextLabel, role: string, colour: string)
		gui.FontFace = Theme.font(role, Font, Enum)
		gui.TextSize = Theme.size(role, deps.phone)
		gui.TextColor3, gui.BackgroundTransparency = hex(colour), 1
		gui.TextWrapped = true
	end

	-- The card: a paper sheet with a kraft edge, its title, and the sky sheet that scrolls.
	local card = Instance.new("Frame")
	card.Name, card.Visible, card.BackgroundColor3 = "JourneyMap", false, hex("paper")
	round(card, UDim.new(0, Theme.radius.large))
	stroke(card, hex("kraft"), Theme.stroke.bold)
	deps.place(card)
	local title = Instance.new("TextLabel")
	title.Size, title.Text = UDim2.new(1, -112, 0, 48), ZoneMap.TEXT.title
	title.Position = UDim2.fromOffset(56, 4) -- device-check: ignore (inside the slot-placed card)
	text(title, "heading", "ink")
	title.Parent = card
	local sky = Instance.new("ScrollingFrame")
	sky.Name, sky.ClipsDescendants, sky.BorderSizePixel = "Sky", true, 0
	sky.Size = UDim2.new(1, -24, 1, -124)
	sky.Position = UDim2.fromOffset(12, 56) -- device-check: ignore (inside the slot-placed card)
	sky.BackgroundColor3, sky.ScrollBarThickness = hex("chalk"), 6
	sky.ScrollBarImageColor3 = hex("ink")
	sky.ScrollingDirection = Enum.ScrollingDirection.XY
	round(sky, UDim.new(0, Theme.radius.small))
	stroke(sky, hex("ink"), Theme.stroke.regular)
	local grade = Instance.new("UIGradient") -- deep sky (space) at the top, pale sky at Meadow
	grade.Color = ColorSequence.new(mix("skyDeep", "ink", 0.35), hex("sky"))
	grade.Rotation, grade.Parent = 90, sky
	sky.Parent = card

	-- The map, drawn once: route legs, islands with name tags, clouds and a kite marker.
	local total, points = math.max(#zones, ZoneSource.MAX), ZoneMap.layout(zones)
	local aspect = ZoneMap.aspect(total)
	for i, p in points do
		p.y = (ZoneMap.PAD + (total - i) * ZoneMap.ROW) / aspect
	end
	local nodes, legs, pool, bands = {}, {}, {}, {}
	local function at(gui: GuiObject, p: { x: number, y: number }, size: number)
		gui.AnchorPoint, gui.SizeConstraint = Vector2.new(0.5, 0.5), Enum.SizeConstraint.RelativeXX
		gui.Position = UDim2.fromScale(p.x, p.y) -- device-check: ignore (ZoneMap.layout spot on the map canvas)
		gui.Size = UDim2.fromScale(size, size)
	end
	local function disc(parent: Instance, colour: Color3, p: any, size: number): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3, f.BorderSizePixel = colour, 0
		at(f, p, size)
		round(f, UDim.new(1, 0))
		f.Parent = parent
		return f
	end
	for i = 1, #zones - 1 do
		local dots = {}
		for _, p in ZoneMap.route(points[i], points[i + 1], aspect, i) do
			table.insert(dots, disc(sky, hex("ink"), p, 0.018))
		end
		legs[i] = dots
	end
	for i, zone in zones do
		local island = Instance.new("TextButton") -- selectable, so a gamepad walks the map
		island.Name, island.Text, island.AutoButtonColor = zone.id, "", false
		island.BackgroundTransparency, island.ZIndex = 1, 2
		at(island, points[i], 0.2)
		local hit = Instance.new("UISizeConstraint")
		hit.MinSize, hit.Parent = Vector2.new(56, 56), island
		island.Parent = sky
		local centre = { x = 0.5, y = 0.5 }
		local cliff = disc(island, hex("kraft"), { x = 0.5, y = 0.62 }, 0.9) -- the underside
		stroke(cliff, hex("ink"), Theme.stroke.regular)
		local top = disc(island, hex("buy"), centre, 0.9)
		top.Name, top.ZIndex = "Top", 6
		stroke(top, hex("ink"), Theme.stroke.regular)
		local number = Instance.new("TextLabel")
		number.Name = "Num"
		number.Size, number.Text = UDim2.fromScale(1, 1), tostring((deps.from or 1) + i - 1)
		text(number, "heading", "chalk")
		stroke(number, hex("ink"), Theme.stroke.regular)
		number.Parent = top
		local cloud = Instance.new("Frame") -- three puffs over a locked island
		cloud.Name, cloud.BackgroundTransparency, cloud.ZIndex = "Cloud", 1, 3
		at(cloud, centre, 1.3)
		for k, puff in { { 0.3, 0.55, 0.55 }, { 0.55, 0.42, 0.68 }, { 0.75, 0.58, 0.5 } } do
			local d = disc(cloud, hex("chalk"), { x = puff[1], y = puff[2] }, puff[3])
			d.ZIndex = 2 + k
			d.BackgroundTransparency = 0.38
			stroke(d, mix("sky", "ink", 0.3), Theme.stroke.hairline)
		end
		cloud.Parent = island
		local tag = Instance.new("TextLabel")
		tag.Name = "Tag"
		tag.AnchorPoint, tag.AutomaticSize = Vector2.new(0.5, 0), Enum.AutomaticSize.Y
		tag.Position = UDim2.fromScale(0.5, 1.05) -- device-check: ignore (under its island)
		tag.Size, tag.ZIndex = UDim2.fromScale(2, 0), 7 -- two islands wide; long names wrap
		text(tag, "label", "chalk")
		stroke(tag, hex("ink"), Theme.stroke.regular)
		tag.Parent = island
		local bg = Instance.new("TextLabel") -- episode-band landmark badge on first zone
		bg.Name, bg.ZIndex, bg.Visible, bg.BackgroundTransparency = "Badge", 7, false, 0
		bg.AnchorPoint, bg.AutomaticSize = Vector2.new(0.5, 1), Enum.AutomaticSize.XY
		bg.Position = UDim2.fromScale(0.5, -0.06) -- device-check: ignore (above its island)
		text(bg, "label", "ink")
		bg.BackgroundColor3, bg.Parent = hex("premium"), island
		round(bg, UDim.new(0, Theme.radius.small))
		nodes[i] = { island = island, top = top, cloud = cloud, tag = tag, zone = zone }
	end
	for k = 1, 5 do -- episode bands (5 zones each)
		local b = Instance.new("Frame")
		b.BorderSizePixel, b.BackgroundTransparency, b.ZIndex = 0, 0.72, 0
		b.Size = UDim2.fromScale(1, 5 * ZoneMap.ROW / aspect) -- device-check: ignore (episode band)
		b.Visible, b.Parent, bands[k] = false, sky, b
	end
	for k = 1, 17 do -- virtualised pool (±8 of scroll centre) for generated zones
		local g = nodes[1].island:Clone()
		g.Name, g.Visible, g.Parent = `Gen{k}`, false, sky
		pool[k] = { island = g, top = g:FindFirstChild("Top") :: Frame, n = 0 }
	end
	local kite = Instance.new("Frame") -- the "you are here" kite, over the current island
	kite.Name, kite.Rotation, kite.ZIndex = "Marker", 45, 8
	kite.BackgroundColor3 = hex("accent")
	at(kite, points[1], 0.07)
	stroke(kite, hex("ink"), Theme.stroke.bold)
	kite.Parent = sky

	local self = { card = card, sky = sky, nodes = nodes }
	local states, row, pad, cfg = {}, ZoneMap.ROW, ZoneMap.PAD, deps.config
	local function paintWindow(force: boolean?)
		if not force and not card.Visible then
			return
		end
		local cy, p = sky.CanvasSize.Y.Offset, deps.player
		local f = if cy > 0 then (sky.CanvasPosition.Y + sky.AbsoluteWindowSize.Y / 2) / cy else 1
		local c = ZoneSource.centreZone(f, total, row, pad)
		local bLo, bHi = ZoneSource.band(c - 8), ZoneSource.band(math.min(total, c + 8))
		for k, band in bands do
			local b = bLo + k - 1
			band.Visible = b <= bHi
			if b <= bHi then
				band.Position = UDim2.fromScale(0, ZoneSource.bandY(b, total, aspect, row, pad)) -- device-check: ignore (band)
				band.BackgroundColor3 = mix(ZoneSource.TINTS[(b - 1) % 5 + 1], "paper", 0.55)
			end
		end
		local here, lo, hi =
			p:GetAttribute("Zone") or zones[1].id, ZoneSource.window(c, #zones + 1, total)
		local view = { have = deps.have(), rebirths = p:GetAttribute("Rebirths") or 0 }
		for k, node in pool do
			local n, g: any = lo + k - 1, node.island
			g.Visible = n <= hi
			if n <= hi then
				local z, pt = ZoneSource.zone(n, cfg), ZoneSource.point(n, total, aspect, row, pad)
				view.owned, view.here = p:GetAttribute(`Zone_{z.id}`) == true, z.id == here
				local st, lm = ZoneMap.state(z, view), ZoneSource.landmark(n, cfg)
				local open = st == "here" or st == "open"
				node.n, states[n], g.Name, g.Top.Num.Text = n, st, z.id, tostring(n)
				g.Position = UDim2.fromScale(pt.x, pt.y) -- device-check: ignore (virtualised zone)
				g.Cloud.Visible, g.Badge.Visible, g.Badge.Text = not open, lm ~= nil, lm or ""
				g.Top.BackgroundColor3 = if open then hex("buy") else mix("buy", "chalk", 0.55)
				g.Tag.Text = table.concat({ z.name, ZoneMap.tag(z, st, Rules.abbreviate) }, "\n")
				g.Tag.TextColor3 = if st == "ready" then hex("premium") else hex("chalk")
				if st == "here" then
					kite.Position = UDim2.fromScale(pt.x, pt.y - 0.11 / aspect) -- device-check: ignore (marker)
				end
			end
		end
	end
	-- Repaint every node from the save's attributes; only property writes, no new instances.
	function self.paint()
		local player = deps.player
		local here = player:GetAttribute("Zone") or zones[1].id
		local view = { have = deps.have(), rebirths = player:GetAttribute("Rebirths") or 0 }
		for i, node in nodes do
			view.owned = player:GetAttribute(`Zone_{node.zone.id}`) == true
			view.here = node.zone.id == here
			local state = ZoneMap.state(node.zone, view)
			states[i] = state
			local open = state == "here" or state == "open"
			node.cloud.Visible = not open
			node.top.BackgroundColor3 = if node.zone.space
				then mix("skyDeep", "premium", 0.2)
				elseif open then hex("buy")
				else mix("buy", "chalk", 0.55)
			local line = ZoneMap.tag(node.zone, state, Rules.abbreviate)
			node.tag.Text = table.concat({ node.zone.name, line }, "\n")
			node.tag.TextColor3 = if state == "ready" then hex("premium") else hex("chalk")
			if state == "here" then
				kite.Position = UDim2.fromScale(points[i].x, points[i].y - 0.11 / aspect) -- device-check: ignore (hovers above its island)
			end
		end
		for i, dots in legs do
			local flown = (states[i] == "here" or states[i] == "open")
				and (states[i + 1] == "here" or states[i + 1] == "open")
			for _, dot in dots do
				dot.BackgroundTransparency = if flown then 0 else 0.6
			end
		end
		paintWindow(true)
	end
	local motion = deps.env.motion
	local function fire(name: string, ...: any)
		(deps.remotes:WaitForChild(name) :: RemoteEvent):FireServer(...)
	end
	local function chip(parent: Instance, label: string, colour: string, width: UDim): TextButton
		local b = Instance.new("TextButton")
		b.Size, b.Text, b.AutoButtonColor = UDim2.new(width, UDim.new(0, 44)), label, false
		b.BackgroundColor3, b.FontFace = hex(colour), Theme.font("label", Font, Enum)
		b.TextSize, b.TextWrapped = Theme.size("label", deps.phone), true
		b.TextColor3 = Color3.fromHex(Theme.textOn(base, colour))
		round(b, UDim.new(0, Theme.radius.small))
		stroke(b, hex("ink"), Theme.stroke.regular).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		motion.press(b)
		b.Parent = parent
		return b
	end
	-- Rewards and close in the header, zoom on the map's corner, the picked zone below it.
	local rewards = chip(card, ZoneMap.TEXT.rewards, "kraft", UDim.new(0.28, 0))
	rewards.Position = UDim2.fromOffset(8, 6) -- device-check: ignore (header corner of the slot-placed card)
	local close = chip(card, ZoneMap.TEXT.close, "close", UDim.new(0, 44))
	close.Name = "Close" -- CloseStyle gives it the Shop's X
	close.AnchorPoint, close.Position = Vector2.new(1, 0), UDim2.new(1, -8, 0, 6) -- device-check: ignore (header corner)
	local function strip(fill: Enum.FillDirection): Frame -- a row (or column) of controls
		local f = Instance.new("Frame")
		f.BackgroundTransparency, f.ZIndex = 1, 9
		local list = Instance.new("UIListLayout")
		list.FillDirection, list.Padding = fill, UDim.new(0, 8)
		list.VerticalAlignment, list.SortOrder =
			Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder
		list.Parent, f.Parent = f, card
		return f
	end
	local zooms = strip(Enum.FillDirection.Vertical)
	zooms.Size, zooms.AnchorPoint = UDim2.new(0, 44, 0, 96), Vector2.new(1, 0) -- device-check: ignore (two 44 pt buttons)
	zooms.Position = UDim2.new(1, -20, 0, 64) -- device-check: ignore (zoom column over the map)
	local zin = chip(zooms, ZoneMap.TEXT.zoomIn, "skyDeep", UDim.new(0, 44))
	local out = chip(zooms, ZoneMap.TEXT.zoomOut, "skyDeep", UDim.new(0, 44))
	local foot = strip(Enum.FillDirection.Horizontal)
	foot.Size, foot.AnchorPoint = UDim2.new(1, -24, 0, 52), Vector2.new(0.5, 1)
	foot.Position = UDim2.new(0.5, 0, 1, -8) -- device-check: ignore (footer of the slot-placed card)
	local info = Instance.new("TextLabel")
	info.Size, info.LayoutOrder = UDim2.new(0.6, -8, 1, 0), 1
	text(info, "body", "ink")
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.Parent = foot
	local act = chip(foot, "", "buy", UDim.new(0.4, 0))
	zin.LayoutOrder, out.LayoutOrder, act.LayoutOrder = 1, 2, 2

	local picked, zoom, pinchFrom = 1, 1, 1
	local function pick(i: number)
		picked = i
		for k, node in nodes do
			local ring = node.top:FindFirstChildOfClass("UIStroke") :: UIStroke -- accent when picked
			ring.Color = if k == i then hex("accent") else hex("ink")
			ring.Thickness = if k == i then Theme.stroke.bold else Theme.stroke.regular
		end
		for _, node in pool do
			local r = node.top:FindFirstChildOfClass("UIStroke") :: UIStroke
			r.Color = if node.n == i then hex("accent") else hex("ink")
			r.Thickness = if node.n == i then Theme.stroke.bold else Theme.stroke.regular
		end
		local zone, state = zones[i] or ZoneSource.zone(i, deps.config), states[i] or "short"
		local bonus = Rules.times(1 + (zone.bonus or 0))
		local what = string.format(Rules.HUD_TEXT.perTap, bonus, deps.config.train.currency)
		info.Text = table.concat({ zone.name, what }, "\n")
		local action = ZoneMap.action(state)
		act.Text = ZoneMap.tag(zone, state, Rules.abbreviate) -- Fly, Unlock 5.0K, 30.0K or Rebirth 100
		act.Active = action ~= nil
		act.BackgroundColor3 = if action then hex("buy") else mix("kraft", "chalk", 0.4)
		act.Visible = state ~= "here"
	end
	local function look(x: number, y: number)
		local c, view = sky.CanvasSize, sky.AbsoluteWindowSize
		local cx, cy = ZoneMap.centre(x, c.X.Offset, view.X), ZoneMap.centre(y, c.Y.Offset, view.Y)
		sky.CanvasPosition = Vector2.new(cx, cy)
	end
	local function fit() -- canvas from the window width and zoom, keeping the view's centre
		local w = math.max(sky.AbsoluteSize.X - sky.ScrollBarThickness, 1) -- 0 before first layout
		local c, view = sky.CanvasSize, sky.AbsoluteWindowSize
		local x = (sky.CanvasPosition.X + view.X / 2) / math.max(c.X.Offset, 1)
		local y = (sky.CanvasPosition.Y + view.Y / 2) / math.max(c.Y.Offset, 1)
		sky.CanvasSize = UDim2.fromOffset(w * zoom, w * zoom * aspect) -- device-check: ignore (the map canvas, sized from its window)
		look(x, y)
	end
	local function zoomBy(by: number, pinch: boolean?)
		zoom = ZoneMap.zoom(if pinch then pinchFrom else zoom, by, pinch)
		fit()
	end
	for b, by in { [zin] = 1, [out] = -1 } do
		b.Activated:Connect(function()
			zoomBy(by)
		end)
	end
	sky.TouchPinch:Connect(function(_, scale: number, _, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			pinchFrom = zoom
		end
		zoomBy(scale, true)
	end)
	sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	sky:GetPropertyChangedSignal("CanvasPosition"):Connect(paintWindow)
	for i, node in nodes do
		node.island.Activated:Connect(function()
			pick(i)
		end)
	end
	for _, node in pool do
		node.island.Activated:Connect(function()
			pick(node.n)
		end)
	end
	local function shut()
		motion.close(card, function()
			card.Visible = false
		end)
	end
	act.Activated:Connect(function()
		local action = ZoneMap.action(states[picked])
		local zone = zones[picked] or ZoneSource.zone(picked, cfg)
		if action == "fly" then
			fire("MapFly", zone.id)
			shut()
		elseif action == "unlock" then -- the unlock pop-up follows, and the map repaints
			fire("UnlockZone", zone.id)
		end
	end)
	rewards.Activated:Connect(deps.onRewards)
	close.Activated:Connect(shut)
	local function refresh()
		if card.Visible then
			self.paint()
			pick(picked)
		end
	end
	local stats = deps.player:WaitForChild("leaderstats") -- mounted on first open: it's there
	local links = { -- on the player, so they outlive the card: destroy() drops them (#1756)
		stats:WaitForChild(deps.config.train.currency).Changed:Connect(refresh),
		deps.player.AttributeChanged:Connect(function(name: string)
			if name == "Zone" or name == "Rebirths" or name:sub(1, 5) == "Zone_" then
				refresh()
			end
		end),
	}
	local bob: Tween? = nil
	function self.destroy() -- a rebuild for a new farthest zone (client/MapView)
		for _, link in links do
			link:Disconnect()
		end
		if bob then
			bob:Cancel()
		end
		card:Destroy()
	end
	card:GetPropertyChangedSignal("Visible"):Connect(function()
		if bob then
			bob:Cancel()
			bob = nil
		end
		if not card.Visible then
			return
		end
		self.paint()
		local here = table.find(states, "here") or 1
		pick(ZoneMap.frontier(states) or here) -- the next zone to work toward, else here
		fit()
		local hp = points[here] or ZoneSource.point(here, total, aspect, row, pad)
		task.defer(look, hp.x, hp.y) -- once the canvas has its new size
		motion.open(card)
		fire("MapOpen")
		if deps.pad then
			game:GetService("GuiService").SelectedObject = (nodes[here] or pool[1]).island
		end
		if motion.enabled() then -- optional juice: the marker kite rocks on its string
			local rise = motion.info("rise")
			local loop = TweenInfo.new(rise.Time, rise.EasingStyle, rise.EasingDirection, -1, true)
			bob = game:GetService("TweenService"):Create(kite, loop, { Rotation = 52 });
			(bob :: Tween):Play()
		end
	end)
	deps.roots.map = card -- other menus close it, and it closes them (Panels.toggle)
	card.Parent = deps.env.layers.get("Panels")
	return self
end

return JourneyMap
