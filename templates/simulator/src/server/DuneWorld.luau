--!strict
-- The Endless Dune-Cloud (#1017): the event place's world, all code-built. A golden desert
-- island floats in a starry orange sky with two glowing moons and a ring of cinnamon dust
-- storms; sand dunes hump across it; four rock mesas float above it, each reached by riding
-- a glowing Spice-Wind thermal; the Desert Chosen stands by the spawn. The layout tables are
-- the contract the thermal, chest and Wurm lanes read. Deps are injected so specs run it.
local DuneWorld = {}

DuneWorld.SIZE = 260 -- the island's sand slab, studs square, its top at y = 0
-- Mesa tops (x, y, z): each holds a hidden chest.
DuneWorld.MESAS = { { 90, 70, 0 }, { -80, 85, 50 }, { -40, 60, -95 }, { 50, 95, -80 } }
-- Thermals (x, z, top): one beside each mesa, rising past its top, and two out on the dunes.
DuneWorld.THERMALS = {
	{ 66, 0, 90 },
	{ -58, 38, 105 },
	{ -28, -70, 80 },
	{ 36, -58, 115 },
	{ 20, 70, 60 },
	{ -95, -20, 60 },
}
DuneWorld.THERMAL_RADIUS = 14
DuneWorld.NPC = { 14, 0, 14 } -- the Desert Chosen, beside the spawn

local GOLD, ROCK, SPICE = { 232, 186, 96 }, { 176, 112, 72 }, { 255, 140, 40 }
local DUST, MOON, MASK, EYES = { 160, 82, 45 }, { 236, 240, 255 }, { 60, 52, 48 }, { 80, 190, 255 }

function DuneWorld.build(rbx: any, into: any, lighting: any): any
	local v, at, mat = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum.Material
	local island = rbx.Instance.new("Model")
	island.Name = "DuneCloud"
	island.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent -- clients read the thermals
	local function part(name: string, size: any, where: any, rgb: { number }, material: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, where
		p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), material
		p.Parent = island
		return p
	end
	local function ball(name: string, d: number, where: any, rgb: { number }, material: any): any
		local p = part(name, v(d, d, d), where, rgb, material)
		p.Shape = rbx.Enum.PartType.Ball
		return p
	end
	part("Sand", v(DuneWorld.SIZE, 8, DuneWorld.SIZE), at(0, -4, 0), GOLD, mat.Sand)
	ball("Belly", 200, at(0, -104, 0), ROCK, mat.Sandstone) -- its top stays 4 studs under the sand
	for i = 1, 10 do -- dune humps, half sunk into the slab
		local a, r = i * 2.4, 30 + (i * 37) % 80
		ball("Dune", 26 + (i * 13) % 24, at(math.cos(a) * r, -10, math.sin(a) * r), GOLD, mat.Sand)
	end
	local chests = {}
	for _, m in DuneWorld.MESAS do
		-- A chest model: the box (its prompt), a lid hinged on its back edge, a spice burst.
		local box = rbx.Instance.new("Model")
		box.Name, box.Parent = "MesaChest", island
		local chest = part("Chest", v(4, 3, 3), at(m[1] + 6, m[2] + 1.5, m[3] + 4), ROCK, mat.Wood)
		local lid =
			part("ChestLid", v(4.2, 1, 3.2), at(m[1] + 6, m[2] + 3.4, m[3] + 4), SPICE, mat.Metal)
		chest.Parent, lid.Parent = box, box
		local burst = rbx.Instance.new("ParticleEmitter")
		burst.Name, burst.Enabled, burst.Rate = "Burst", false, 0
		burst.Color = rbx.ColorSequence.new(rbx.Color3.fromRGB(SPICE[1], SPICE[2], SPICE[3]))
		burst.Speed, burst.SpreadAngle = rbx.NumberRange.new(12, 24), rbx.Vector2.new(40, 40)
		burst.Lifetime, burst.LightEmission = rbx.NumberRange.new(0.6, 1.2), 0.6
		burst.Size = rbx.NumberSequence.new(0.8, 0)
		burst.Parent = chest
		local hinge = at(0, -0.5, 1.6)
		local open = lid.CFrame * hinge * rbx.CFrame.Angles(1.9, 0, 0) * hinge:Inverse()
		table.insert(
			chests,
			{ box = chest, lid = lid, shut = lid.CFrame, open = open, burst = burst }
		)
		local top = part("Mesa", v(12, 32, 32), at(m[1], m[2] - 6, m[3]), ROCK, mat.Sandstone)
		top.Shape = rbx.Enum.PartType.Cylinder
		top.CFrame = at(m[1], m[2] - 6, m[3]) * rbx.CFrame.Angles(0, 0, math.pi / 2)
		ball("MesaRoot", 22, at(m[1], m[2] - 18, m[3]), ROCK, mat.Slate)
	end
	-- Spice-Wind thermals: an invisible trigger column (the kite client and the server read its
	-- size and `Top`) carrying a rising spice-dust emitter and three ribbons twisting up it.
	local thermals = rbx.Instance.new("Folder")
	thermals.Name, thermals.Parent = "Thermals", island
	local spice, dust =
		rbx.Color3.fromRGB(SPICE[1], SPICE[2], SPICE[3]), rbx.Color3.fromRGB(255, 214, 150)
	for _, th in DuneWorld.THERMALS do
		local r = DuneWorld.THERMAL_RADIUS
		local column = part(
			"Thermal",
			v(th[3], r * 2, r * 2),
			at(th[1], th[3] / 2, th[2]),
			SPICE,
			mat.SmoothPlastic
		)
		column.CFrame = column.CFrame * rbx.CFrame.Angles(0, 0, math.pi / 2) -- local X is up
		column.Shape, column.Transparency, column.Parent = rbx.Enum.PartType.Cylinder, 1, thermals
		column.CanCollide, column.CanQuery, column.CanTouch, column.CastShadow =
			false, false, false, false
		column:SetAttribute("Top", th[3])
		local swirl = rbx.Instance.new("ParticleEmitter")
		swirl.Name, swirl.Rate, swirl.EmissionDirection = "SpiceDust", 24, rbx.Enum.NormalId.Right
		swirl.Color = rbx.ColorSequence.new(spice, dust)
		swirl.Size = rbx.NumberSequence.new({
			rbx.NumberSequenceKeypoint.new(0, 1),
			rbx.NumberSequenceKeypoint.new(1, 4),
		})
		swirl.Transparency = rbx.NumberSequence.new({
			rbx.NumberSequenceKeypoint.new(0, 1),
			rbx.NumberSequenceKeypoint.new(0.2, 0.45),
			rbx.NumberSequenceKeypoint.new(1, 1),
		})
		swirl.Lifetime, swirl.Speed = rbx.NumberRange.new(3, 5), rbx.NumberRange.new(4, 10)
		swirl.Acceleration, swirl.Drag = v(0, 6, 0), 0.4
		swirl.RotSpeed, swirl.SpreadAngle = rbx.NumberRange.new(-120, 120), rbx.Vector2.new(25, 25)
		swirl.LightEmission, swirl.Parent = 0.5, column
		-- Ribbons: three helixes, each a full turn in two Beams (a half turn apiece). Every
		-- attachment's axis is the column's tangent there, so each Bezier bows round it.
		for k = 0, 2 do
			local last
			for j = 0, 2 do
				local a = k * 2 * math.pi / 3 + j * math.pi
				local point = rbx.Instance.new("Attachment")
				point.CFrame = rbx.CFrame.fromMatrix(
					v((j - 1) * th[3] / 2, math.cos(a) * r, math.sin(a) * r),
					v(0, -math.sin(a), math.cos(a)),
					v(1, 0, 0)
				)
				point.Parent = column
				if last then
					local ribbon = rbx.Instance.new("Beam")
					ribbon.Name, ribbon.Attachment0, ribbon.Attachment1 = "Ribbon", last, point
					ribbon.CurveSize0, ribbon.CurveSize1, ribbon.Segments = r * 1.33, r * 1.33, 20
					ribbon.Width0, ribbon.Width1, ribbon.FaceCamera = 2 + j, 3 + j, true
					ribbon.Color, ribbon.LightEmission = rbx.ColorSequence.new(spice, dust), 0.8
					ribbon.Transparency = rbx.NumberSequence.new(
						if j == 1 then 0.9 else 0.5,
						if j == 1 then 0.5 else 1
					)
					ribbon.Parent = column
				end
				last = point
			end
		end
	end
	ball("Moon", 120, at(400, 500, -700), MOON, mat.Neon)
	ball("Moon", 70, at(-600, 350, -500), SPICE, mat.Neon)
	for i = 1, 8 do -- the cinnamon dust storms circling the island
		local a = i * math.pi / 4
		local storm =
			ball("DustStorm", 90, at(math.cos(a) * 230, 10, math.sin(a) * 230), DUST, mat.Sand)
		storm.CanCollide, storm.CanQuery, storm.Transparency = false, false, 0.55
	end
	-- The Desert Chosen: a robed figure in a futuristic desert mask with glowing blue eyes.
	local n = DuneWorld.NPC
	local npc = part("DesertChosen", v(3, 6, 3), at(n[1], 3, n[3]), DUST, mat.Fabric)
	part("Mask", v(2.4, 2.4, 2.4), at(n[1], 7.2, n[3]), MASK, mat.Metal)
	for side = -1, 1, 2 do
		ball("Eye", 0.6, at(n[1] + side * 0.5, 7.4, n[3] - 1.2), EYES, mat.Neon)
	end
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(10, 1, 10), at(0, 0.5, 0)
	spawn.Neutral, spawn.Parent = true, island
	island.Parent = into

	lighting.ClockTime, lighting.Brightness = 19.2, 2 -- a dusky sky the stars show through
	lighting.OutdoorAmbient = rbx.Color3.fromRGB(200, 140, 90)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.Parent = 3000, lighting
	-- Heat haze: a thick amber atmosphere with sun glare, and a warm tint over everything.
	local air = rbx.Instance.new("Atmosphere")
	air.Density, air.Haze, air.Glare, air.Offset = 0.38, 2.6, 0.8, 0.1
	air.Color, air.Decay = rbx.Color3.fromRGB(255, 186, 120), rbx.Color3.fromRGB(190, 92, 44)
	air.Parent = lighting
	local warm = rbx.Instance.new("ColorCorrectionEffect")
	warm.Name, warm.TintColor = "HeatTint", rbx.Color3.fromRGB(255, 236, 214)
	warm.Saturation, warm.Contrast, warm.Parent = 0.12, 0.06, lighting
	return { island = island, npc = npc, spawn = spawn, chests = chests }
end

return DuneWorld
