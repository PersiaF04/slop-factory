--!strict
-- JourneyMap (#1181): the Journey pill's paper map of the sky zones (rules in shared/ZoneMap).
-- Islands on a sky sheet are joined by a curved dotted kite route, inked where you've flown; a
-- kite marks where you are and clouds cover locked zones with their price. Mounted on first
-- open, repainted only while it shows. Fly and Unlock are intents the server checks.
local JourneyMap = {}

export type Deps = {
	config: any,
	rules: any, -- Rules: abbreviate, times, HUD_TEXT
	map: any, -- shared/ZoneMap
	theme: any, -- shared/Theme
	env: any, -- the client env: motion, layers
	phone: boolean,
	player: Player,
	remotes: Instance,
	place: (card: GuiObject) -> (), -- Fit the card to Slots.panel
	have: () -> number, -- the train currency balance
}

local function round(gui: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = radius, gui
end

local function stroke(gui: GuiObject, colour: Color3, px: number)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Parent = colour, px, gui
end

function JourneyMap.mount(deps: Deps)
	local Theme, ZoneMap, Rules = deps.theme, deps.map, deps.rules
	local base, zones = Theme.base, deps.config.zones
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
	local points = ZoneMap.layout(zones)
	local aspect = ZoneMap.aspect(#zones)
	local nodes, legs = {}, {}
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
		stroke(top, hex("ink"), Theme.stroke.regular)
		local number = Instance.new("TextLabel")
		number.Size, number.Text = UDim2.fromScale(1, 1), tostring(i)
		text(number, "heading", "chalk")
		stroke(number, hex("ink"), Theme.stroke.regular)
		number.Parent = top
		local cloud = Instance.new("Frame") -- three puffs over a locked island
		cloud.Name, cloud.BackgroundTransparency, cloud.ZIndex = "Cloud", 1, 3
		at(cloud, centre, 1.3)
		for k, puff in { { 0.3, 0.55, 0.55 }, { 0.55, 0.42, 0.68 }, { 0.75, 0.58, 0.5 } } do
			local d = disc(cloud, hex("chalk"), { x = puff[1], y = puff[2] }, puff[3])
			d.ZIndex = 3 + k
			stroke(d, mix("sky", "ink", 0.3), Theme.stroke.hairline)
		end
		cloud.Parent = island
		local tag = Instance.new("TextLabel")
		tag.AnchorPoint, tag.AutomaticSize = Vector2.new(0.5, 0), Enum.AutomaticSize.Y
		tag.Position = UDim2.fromScale(0.5, 1.05) -- device-check: ignore (under its island)
		tag.Size, tag.ZIndex = UDim2.fromScale(2, 0), 7 -- two islands wide; long names wrap
		text(tag, "label", "chalk")
		stroke(tag, hex("ink"), Theme.stroke.regular)
		tag.Parent = island
		nodes[i] = { island = island, top = top, cloud = cloud, tag = tag, zone = zone }
	end
	local kite = Instance.new("Frame") -- the "you are here" kite, over the current island
	kite.Name, kite.Rotation, kite.ZIndex = "Marker", 45, 8
	kite.BackgroundColor3 = hex("accent")
	at(kite, points[1], 0.07)
	stroke(kite, hex("ink"), Theme.stroke.bold)
	kite.Parent = sky

	local self = { card = card, sky = sky, nodes = nodes }
	local states = {}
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
	end
	self.states, self.kite = states, kite
	card.Parent = deps.env.layers.get("Panels")
	return self
end

return JourneyMap
