--!strict
-- Zone gates in the world (#1193, part of #1175): one paper-craft archway per paid zone on the
-- hand-built hub's rim, turned toward its island (shared/ZoneGates plans the spots). A gate is
-- a paper step, two fluted kraft posts with folded caps, a five-panel arch in the zone's hue
-- with cream scallops facing the hub, a gold keystone and a sky veil across the opening: 19
-- anchored parts, built once at server start, never per frame. Each gate Model streams in
-- whole (Atomic), is tagged ZoneGates.TAG and carries its Zone attribute; the client dresses
-- it per player (the card, the prompt, the unlock burst) and turns walking through the veil
-- into the EnterZone intent the server checks. `rbx` holds the engine types (Lune builds it).
local ZoneGates = if game
	then require(game:GetService("ReplicatedStorage").Simulator.ZoneGates)
	else require("../shared/ZoneGates")
local ZoneTheme = if game
	then require(game:GetService("ReplicatedStorage").Simulator.ZoneTheme)
	else require("../shared/ZoneTheme")
local Theme = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Theme)
	else require("../shared/Theme")
local GateSigns = require("./GateSigns")
local IslandDress = require("./IslandDress")
local Landmarks = require("./Landmarks")

local GateWorld = {}

GateWorld.SIZE = { width = 12, height = 13, post = 2 } -- the opening and the posts, in studs
GateWorld.PANELS = 5 -- arch panels round the half circle

local function part(rbx: any, into: any, name: string, size: any, at: any, hex: string): any
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
	p.Color, p.Material = rbx.Color3.fromHex(hex), rbx.Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = into
	return p
end

-- One gate at `foot` (its LookVector points out toward the island) in the hue `hue`.
function GateWorld.gate(
	rbx: any,
	theme: any,
	into: any,
	zoneId: string,
	foot: any,
	hue: string
): any
	local base, C, V = theme.base, rbx.CFrame.new, rbx.Vector3.new
	local w, h, post = GateWorld.SIZE.width, GateWorld.SIZE.height, GateWorld.SIZE.post
	local gate = rbx.Instance.new("Model")
	gate.Name, gate.ModelStreamingMode = zoneId, rbx.Enum.ModelStreamingMode.Atomic
	gate:SetAttribute("Zone", zoneId)
	local step =
		part(rbx, gate, "Step", V(w + post * 2 + 4, 0.6, 6), foot * C(0, 0.3, 0), base.paper)
	step.CanCollide = true
	gate.PrimaryPart = step
	for side = -1, 1, 2 do
		local x = side * (w / 2 + post / 2)
		local p = part(rbx, gate, "Post", V(post, h, post), foot * C(x, 0.6 + h / 2, 0), base.kraft)
		p.CanCollide = true
		local flute = theme.mix(base.kraft, base.paper, 0.45) -- a folded inner pleat catches light
		part(
			rbx,
			gate,
			"Pleat",
			V(post * 0.8, h - 1, post * 0.8),
			p.CFrame * rbx.CFrame.Angles(0, math.pi / 4, 0),
			flute
		)
		local cap = foot * C(x, 0.6 + h + 0.5, 0) * rbx.CFrame.Angles(0, math.pi / 4, 0)
		part(rbx, gate, "Cap", V(post * 1.4, 1, post * 1.4), cap, base.accent)
	end
	-- The arch: panels round a half circle on the posts' tops, alternating the hue and a lighter
	-- fold, each with a cream scallop along its inner edge on the hub side.
	local r, top = w / 2 + post / 2, 0.6 + h
	local light = theme.mix(hue, base.paper, 0.35)
	for k = 1, GateWorld.PANELS do
		local a = math.pi * (k - 0.5) / GateWorld.PANELS
		local length = 2 * r * math.sin(math.pi / (2 * GateWorld.PANELS)) + 0.6
		local at = foot
			* C(r * math.cos(a), top + r * math.sin(a), 0)
			* rbx.CFrame.Angles(0, 0, a + math.pi / 2)
		part(rbx, gate, "Panel", V(length, post, post * 1.2), at, if k % 2 == 1 then hue else light)
		part(
			rbx,
			gate,
			"Scallop",
			V(length * 0.8, post * 0.35, 0.2),
			at * C(0, post * 0.55, post * 0.6),
			base.paper
		)
	end
	local keystone = foot * C(0, top + r + 0.4, 0) * rbx.CFrame.Angles(0, 0, math.pi / 4)
	part(rbx, gate, "Keystone", V(2.6, 2.6, post * 1.6), keystone, base.premium)
	local veil = part(rbx, gate, "Veil", V(w, h, 0.2), foot * C(0, 0.6 + h / 2, 0), base.sky)
	veil.Transparency, veil.CanTouch = 0.75, true
	gate:AddTag(ZoneGates.TAG)
	gate.Parent = into
	return gate
end

-- Every planned gate into a ZoneGates model in `island` (so the Patchwork Sky tilts them with
-- it). `spots` are ZoneGates.plan's; `hue(zoneId)` is ZoneTheme.hue; `top` the grass height.
function GateWorld.build(
	rbx: any,
	theme: any,
	island: any,
	spots: { any },
	top: number,
	hue: (string) -> string
): any
	local root = rbx.Instance.new("Model")
	root.Name = "ZoneGates"
	for _, s in spots do
		local foot = rbx.CFrame.new(s.x, top, s.z) * rbx.CFrame.Angles(0, -s.angle - math.pi / 2, 0)
		GateWorld.gate(rbx, theme, root, s.zone, foot, hue(s.zone))
	end
	root.Parent = island
	return root
end

-- Gates on a hand-built map's hub (the island with the SpawnLocations), after IslandDress has
-- stood its windmills: island `n_Name` is spec zone n, so a gate turns toward it; the arcade
-- plaza (`also`) and the hub's WindingPaths keep their lanes open, each with a signpost where
-- it leaves the plaza (server/GateSigns). Returns the gates built.
function GateWorld.start(
	map: any,
	config: any,
	rbx: any,
	also: { { x: number, z: number } }?
): number
	local hub, islands = nil, {}
	for _, island in map.Zones:GetChildren() do
		local discs = island:IsA("Model") and IslandDress.discs(island)
		local n = tonumber(island.Name:match("^(%d+)_"))
		if discs and #discs > 0 then
			if island:FindFirstChildWhichIsA("SpawnLocation", true) then
				hub = { model = island, discs = discs }
			elseif n then
				islands[n] = discs[1]
			end
		end
	end
	if not hub then
		return 0
	end
	local c, known = hub.discs[1], {}
	for n, zone in config.zones do
		local at = islands[n]
		known[zone.id] = at and math.atan2(at.z - c.z, at.x - c.x)
	end
	local lanes, planks = {}, {} -- planks: the paths' footprints, which signposts stay off
	local others: { { x: number, z: number } } = also or {}
	for _, o in others do
		table.insert(lanes, math.atan2(o.z - c.z, o.x - c.x))
	end
	for _, path in hub.model:GetDescendants() do
		if path:IsA("Model") and path.Name == "WindingPath" then
			local x, z, n = 0, 0, 0 -- the planks' mean: where the path meets the rim
			for _, plank in path:GetDescendants() do
				if plank:IsA("BasePart") then
					local cf, half = plank.CFrame, plank.Size / 2
					local function extent(axis: string): number -- the plank's footprint, any turn
						return math.abs(cf.RightVector[axis]) * half.X
							+ math.abs(cf.UpVector[axis]) * half.Y
							+ math.abs(cf.LookVector[axis]) * half.Z
					end
					local at = cf.Position
					table.insert(planks, { x = at.X, z = at.Z, ex = extent("X"), ez = extent("Z") })
					x, z, n = x + at.X, z + at.Z, n + 1
				end
			end
			if n > 0 then
				table.insert(lanes, math.atan2(z / n - c.z, x / n - c.x))
			end
		end
	end
	local headings = ZoneGates.headings(ZoneGates.zones(config), known)
	local blocked = Landmarks.blocked(hub.model, c.top)
	local ring = c.radius * ZoneGates.RING
	local spots = ZoneGates.plan(c, ring, headings, blocked, lanes)
	local names = {}
	for _, zone in config.zones do
		names[zone.id] = zone.name
	end
	local function hue(id: string): string
		return ZoneTheme.hue(config, id)
	end
	GateWorld.build(rbx, Theme, hub.model, spots, c.top, hue)
	local posts = ZoneGates.posts(
		c,
		ring,
		lanes,
		spots,
		table.move(blocked, 1, #blocked, #planks + 1, planks)
	)
	GateSigns.build(rbx, Theme, hub.model, posts, c.top, hue, function(id: string): string
		return names[id]
	end)
	return #spots
end

return GateWorld
