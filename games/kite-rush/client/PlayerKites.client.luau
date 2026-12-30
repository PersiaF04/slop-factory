-- PlayerKites: every player flies a kite on a string, and the kite gets sillier as their
-- Bigger Kite level (the Upgrade attribute) climbs. Each new kite gives its owner an ability.
-- Visuals run on every client for every character; abilities only for the local player,
-- whose character physics the client already owns.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local me = Players.LocalPlayer
local camera = workspace.CurrentCamera

local C = {
	red = Color3.fromRGB(255, 92, 92),
	yellow = Color3.fromRGB(255, 212, 59),
	blue = Color3.fromRGB(92, 188, 255),
	green = Color3.fromRGB(81, 224, 107),
	pink = Color3.fromRGB(255, 111, 174),
	purple = Color3.fromRGB(155, 123, 255),
	orange = Color3.fromRGB(255, 150, 40),
	white = Color3.fromRGB(255, 255, 255),
	black = Color3.fromRGB(30, 30, 40),
	bread = Color3.fromRGB(230, 180, 110),
	steel = Color3.fromRGB(200, 205, 215),
}

-- The tier table and its helpers are shared with the HUD's Kite Road card (#852).
local KiteTiers = require(ReplicatedStorage.Simulator.KiteTiers)
local TIERS, tierFor, perksFor = KiteTiers.TIERS, KiteTiers.tierFor, KiteTiers.perksFor
local glideFor = KiteTiers.glideFor
local Config = require(ReplicatedStorage.Simulator.Config)
-- The sail's flutter and the tail's wave in the wind (#1217), gated by the template's Motion gate.
local flutter = {
	rules = require(ReplicatedStorage.Simulator.KiteFlutter),
	wind = require(ReplicatedStorage.Simulator.KiteString).wind,
	world = require(script.Parent:WaitForChild("Client"):WaitForChild("KiteWorld")),
}
local Rules = require(ReplicatedStorage.Simulator.Rules)
local function eventOf(player) -- the spec event kite this player flies (#981), keyed on id
	return KiteTiers.eventKite(Config, player:GetAttribute("EventKite"))
end

local function part(model, shape, size, colour, offset, props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow =
		true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.Color = size, colour
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p:SetAttribute("Offset", offset or CFrame.new())
	p.Parent = model
	return p
end

local BALL, BLOCK, CYL, WEDGE =
	Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder, Enum.PartType.Wedge
local d45 = CFrame.Angles(0, 0, math.rad(45))

-- Builders lay parts out in the kite's own space: +Y up, -Z toward the player.
local BUILD = {
	["Paper Diamond"] = function(m, a, b)
		part(m, BLOCK, Vector3.new(4, 4, 0.2), a, d45)
		part(m, BLOCK, Vector3.new(0.35, 5.7, 0.3), b, CFrame.new(0, 0, -0.1))
		part(m, BLOCK, Vector3.new(5.7, 0.35, 0.3), b, CFrame.new(0, 0, -0.1))
		return 5
	end,
	["Box Kite"] = function(m, a, b)
		for _, y in { 1.6, -1.6 } do
			for _, s in { { 0, 1.25, a }, { 0, -1.25, a }, { 1.25, 0, b }, { -1.25, 0, b } } do
				local w = if s[1] == 0
					then Vector3.new(2.6, 1.2, 0.15)
					else Vector3.new(0.15, 1.2, 2.6)
				part(m, BLOCK, w, s[3], CFrame.new(s[1], y, s[2]))
			end
		end
		for _, x in { -1.25, 1.25 } do
			for _, z in { -1.25, 1.25 } do
				part(m, BLOCK, Vector3.new(0.15, 4.6, 0.15), C.black, CFrame.new(x, 0, z))
			end
		end
		return 4
	end,
	["Sky Dragon"] = function(m, a, b)
		part(m, BALL, Vector3.new(3, 2.6, 3.4), a, CFrame.new())
		part(m, BLOCK, Vector3.new(1.6, 0.6, 1.4), b, CFrame.new(0, -0.6, -1.9))
		for _, x in { -0.8, 0.8 } do
			part(m, BALL, Vector3.new(0.6, 0.6, 0.6), C.white, CFrame.new(x, 0.6, -1.4))
			part(m, BALL, Vector3.new(0.3, 0.3, 0.3), C.black, CFrame.new(x, 0.65, -1.7))
			part(
				m,
				BLOCK,
				Vector3.new(0.3, 1.4, 0.3),
				C.yellow,
				CFrame.new(x * 0.8, 1.6, 0.4) * CFrame.Angles(math.rad(-30), 0, 0)
			)
			part(
				m,
				BLOCK,
				Vector3.new(3, 0.15, 2),
				b,
				CFrame.new(x * 2.6, 0.3, 0.6) * CFrame.Angles(0, 0, math.rad(x * 20))
			)
		end
		return 9 -- a long segmented body as its tail
	end,
	["Giant Rubber Duck"] = function(m, a, b)
		part(m, BALL, Vector3.new(4.4, 3.6, 5), C.yellow, CFrame.new(0, -0.6, 0.4))
		part(m, BALL, Vector3.new(2.8, 2.8, 2.8), C.yellow, CFrame.new(0, 1.8, -1.2))
		part(m, BLOCK, Vector3.new(1.6, 0.5, 1.2), C.orange, CFrame.new(0, 1.5, -2.8))
		for _, x in { -0.7, 0.7 } do
			part(m, BALL, Vector3.new(0.5, 0.5, 0.5), C.black, CFrame.new(x, 2.3, -2.4))
		end
		part(m, BLOCK, Vector3.new(0.2, 1.6, 0.2), C.black, CFrame.new(0, 3.6, -1.2))
		part(m, BALL, Vector3.new(0.9, 0.9, 0.9), a, CFrame.new(0, 4.4, -1.2)) -- a tiny party hat bobble
		return 5
	end,
	["Flying Whale"] = function(m, a, b)
		part(m, BALL, Vector3.new(4.5, 3.6, 8), C.blue, CFrame.new())
		part(m, BALL, Vector3.new(3.6, 1.6, 6.4), C.white, CFrame.new(0, -1.2, -0.3))
		part(m, BLOCK, Vector3.new(4.5, 0.3, 1.6), C.blue, CFrame.new(0, 0.4, 4.6))
		for _, x in { -1.6, 1.6 } do
			part(m, BALL, Vector3.new(0.5, 0.5, 0.5), C.black, CFrame.new(x, 0.3, -2.8))
			part(
				m,
				BLOCK,
				Vector3.new(2.4, 0.25, 1.2),
				C.blue,
				CFrame.new(x * 1.6, -0.8, -0.8) * CFrame.Angles(0, 0, math.rad(x * 12))
			)
		end
		part(
			m,
			CYL,
			Vector3.new(2, 0.4, 0.4),
			C.white,
			CFrame.new(0, 2.6, -1) * CFrame.Angles(0, 0, math.rad(90)),
			{ Transparency = 0.3 }
		)
		return 4
	end,
	["Toaster of Destiny"] = function(m, a, b)
		part(
			m,
			BLOCK,
			Vector3.new(5, 3.6, 3),
			C.steel,
			CFrame.new(),
			{ Material = Enum.Material.Metal, Reflectance = 0.2 }
		)
		part(m, BLOCK, Vector3.new(0.5, 0.9, 0.5), C.black, CFrame.new(2.75, 0.6, 0))
		for _, x in { -1.1, 1.1 } do
			part(m, BLOCK, Vector3.new(1.6, 2.4, 0.4), C.bread, CFrame.new(x, 2.4, 0))
		end
		for _, x in { -3.5, 3.5 } do
			part(
				m,
				BLOCK,
				Vector3.new(3, 0.2, 1.8),
				C.white,
				CFrame.new(x, 0.8, 0.4) * CFrame.Angles(0, 0, math.rad(if x < 0 then 15 else -15))
			)
		end
		part(m, BLOCK, Vector3.new(0.1, 0.1, 0.1), a, CFrame.new(), { Transparency = 1 })
		return 7
	end,
}

BUILD["Hot Dog Zeppelin"] = function(m, a, b)
	local bun = Color3.fromRGB(235, 175, 95)
	part(m, CYL, Vector3.new(7, 2.6, 2.6), Color3.fromRGB(200, 70, 50), CFrame.new(0, 0.4, 0))
	part(m, BALL, Vector3.new(6.4, 1.8, 3), bun, CFrame.new(0, -0.5, 0.9))
	part(m, BALL, Vector3.new(6.4, 1.8, 3), bun, CFrame.new(0, -0.5, -0.9))
	for i = -3, 3 do
		part(
			m,
			BLOCK,
			Vector3.new(0.7, 0.25, 0.4),
			C.yellow,
			CFrame.new(i * 0.85, 1.75, 0)
				* CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 30 else -30))
		)
	end
	part(
		m,
		BLOCK,
		Vector3.new(0.3, 2, 2.4),
		C.red,
		CFrame.new(3.6, 0.6, 0),
		{ Material = Enum.Material.Fabric }
	) -- a little rudder
	return 3
end
BUILD["Spin-Cycle Washer"] = function(m, a, b)
	part(m, BLOCK, Vector3.new(4.4, 4.8, 4.2), C.white, CFrame.new())
	part(
		m,
		CYL,
		Vector3.new(0.4, 3.2, 3.2),
		C.steel,
		CFrame.new(0, -0.3, -2.1) * CFrame.Angles(0, math.rad(90), 0),
		{ Material = Enum.Material.Metal }
	)
	part(
		m,
		CYL,
		Vector3.new(0.45, 2.6, 2.6),
		Color3.fromRGB(120, 200, 255),
		CFrame.new(0, -0.3, -2.15) * CFrame.Angles(0, math.rad(90), 0),
		{ Material = Enum.Material.Glass, Transparency = 0.35 }
	)
	part(m, BALL, Vector3.new(1.4, 1.4, 1.4), a, CFrame.new(-0.3, -0.6, -1.6)) -- a sock, tumbling
	part(m, BALL, Vector3.new(1.1, 1.1, 1.1), b, CFrame.new(0.5, 0, -1.6))
	for i = 0, 2 do
		part(
			m,
			CYL,
			Vector3.new(0.3, 0.5, 0.5),
			if i == 1 then C.red else C.black,
			CFrame.new(-1.2 + i * 0.9, 2, -2.1) * CFrame.Angles(0, math.rad(90), 0)
		)
	end
	return 6 -- bubbles for a tail
end
BUILD["Shark in Sunglasses"] = function(m, a, b)
	local grey = Color3.fromRGB(120, 140, 160)
	part(m, BALL, Vector3.new(3.4, 3, 8), grey, CFrame.new())
	part(m, BALL, Vector3.new(2.8, 1.6, 6.6), C.white, CFrame.new(0, -0.8, -0.2))
	part(m, WEDGE, Vector3.new(0.4, 2.4, 2.4), grey, CFrame.new(0, 2.2, 0.4))
	part(
		m,
		WEDGE,
		Vector3.new(0.4, 2.6, 2),
		grey,
		CFrame.new(0, 0.9, 4.6) * CFrame.Angles(math.rad(20), 0, 0)
	)
	part(
		m,
		WEDGE,
		Vector3.new(0.4, 2.2, 1.8),
		grey,
		CFrame.new(0, -0.9, 4.4) * CFrame.Angles(math.rad(160), 0, 0)
	)
	for _, x in { -0.75, 0.75 } do
		part(
			m,
			BLOCK,
			Vector3.new(1.1, 0.6, 0.2),
			C.black,
			CFrame.new(x, 0.55, -3.6),
			{ Reflectance = 0.4 }
		)
	end
	part(m, BLOCK, Vector3.new(0.5, 0.15, 0.2), C.black, CFrame.new(0, 0.65, -3.65))
	part(m, BLOCK, Vector3.new(1.6, 0.15, 0.2), C.white, CFrame.new(0, -0.4, -3.75)) -- a grin
	return 4
end
BUILD["The Actual Moon"] = function(m, a, b)
	local moon = Color3.fromRGB(235, 230, 200)
	part(m, BALL, Vector3.new(6, 6, 6), moon, CFrame.new(), { Material = Enum.Material.Slate })
	for _, c in
		{
			{ 1.4, 1.2, 0.6 },
			{ -1.6, -0.6, 0.8 },
			{ 0.6, -1.8, 0.5 },
			{ -0.4, 1.9, 0.45 },
			{ 2, -0.8, 0.4 },
		}
	do
		part(
			m,
			BALL,
			Vector3.one * c[3] * 2,
			Color3.fromRGB(190, 185, 160),
			CFrame.new(c[1], c[2], -2.6)
		)
	end
	for _, x in { -0.9, 0.9 } do
		part(m, BLOCK, Vector3.new(0.9, 0.18, 0.2), C.black, CFrame.new(x, 0.6, -3)) -- sleepy eyes
	end
	part(m, BALL, Vector3.new(1.2, 0.5, 0.3), C.pink, CFrame.new(0, -0.6, -2.95))
	part(
		m,
		BLOCK,
		Vector3.new(0.12, 1.6, 0.12),
		C.black,
		CFrame.new(2.6, 2.8, 0) * CFrame.Angles(0, 0, math.rad(-30))
	)
	part(
		m,
		BALL,
		Vector3.one * 0.9,
		C.yellow,
		CFrame.new(3.1, 3.5, 0),
		{ Material = Enum.Material.Neon }
	) -- a nightcap bobble
	return 0
end

-- Brainrot tier: original mash-ups, sillier the higher you go.
BUILD["Croissant Crocodile"] = function(m, a, b)
	local pastry, dark = Color3.fromRGB(230, 170, 80), Color3.fromRGB(170, 110, 45)
	for i = -2, 2 do -- the croissant body, in curled segments
		local r = 1.8 - math.abs(i) * 0.25
		part(
			m,
			BALL,
			Vector3.new(1.8, r * 1.5, r * 1.5),
			if i % 2 == 0 then pastry else dark,
			CFrame.new(i * 1.4, -math.abs(i) * 0.35, 0)
		)
	end
	part(m, BLOCK, Vector3.new(1.6, 0.6, 2.8), C.green, CFrame.new(0, 0.6, -2.3)) -- crocodile snout
	part(
		m,
		BLOCK,
		Vector3.new(1.6, 0.4, 2.6),
		C.green,
		CFrame.new(0, -0.1, -2.2) * CFrame.Angles(math.rad(-12), 0, 0)
	)
	for x = -0.6, 0.6, 0.3 do
		part(m, WEDGE, Vector3.new(0.15, 0.3, 0.2), C.white, CFrame.new(x, 0.15, -3.4))
	end
	for _, x in { -0.5, 0.5 } do
		part(m, BALL, Vector3.one * 0.6, C.white, CFrame.new(x, 1.2, -1.4))
		part(m, BALL, Vector3.one * 0.3, C.black, CFrame.new(x, 1.25, -1.7))
	end
	part(
		m,
		BLOCK,
		Vector3.new(1.2, 0.3, 0.3),
		C.black,
		CFrame.new(0, 1.7, -1.4),
		{ Reflectance = 0.4 }
	) -- a beret band
	part(
		m,
		CYL,
		Vector3.new(0.4, 1.6, 1.6),
		C.black,
		CFrame.new(0, 2, -1.2) * CFrame.Angles(0, 0, math.rad(90))
	)
	return 5
end
BUILD["Pickle King"] = function(m, a, b)
	local pickle = Color3.fromRGB(110, 170, 60)
	part(
		m,
		CYL,
		Vector3.new(5.5, 2.6, 2.6),
		pickle,
		CFrame.new() * CFrame.Angles(0, 0, math.rad(90))
	)
	for _, y in { 2.75, -2.75 } do
		part(m, BALL, Vector3.new(2.6, 1.6, 2.6), pickle, CFrame.new(0, y, 0))
	end
	for i = 1, 8 do -- bumps
		local ang = i * 0.8
		part(
			m,
			BALL,
			Vector3.one * 0.5,
			Color3.fromRGB(140, 200, 80),
			CFrame.new(math.cos(ang) * 1.3, -2 + i * 0.5, math.sin(ang) * 1.3)
		)
	end
	part(
		m,
		CYL,
		Vector3.new(0.9, 2.2, 2.2),
		C.yellow,
		CFrame.new(0, 3.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		{ Material = Enum.Material.Neon }
	)
	for i = 0, 4 do -- crown points
		local ang = i * math.pi * 2 / 5
		part(
			m,
			WEDGE,
			Vector3.new(0.3, 0.8, 0.5),
			C.yellow,
			CFrame.new(math.cos(ang) * 0.9, 4.6, math.sin(ang) * 0.9) * CFrame.Angles(0, -ang, 0)
		)
	end
	for _, x in { -0.6, 0.6 } do
		part(m, BALL, Vector3.one * 0.8, C.white, CFrame.new(x, 1.4, -1.2))
		part(m, BALL, Vector3.one * 0.4, C.black, CFrame.new(x, 1.4, -1.55))
		part(m, CYL, Vector3.new(1.8, 0.25, 0.25), pickle, CFrame.new(x * 3, -0.2, 0)) -- tiny arms
	end
	part(m, BLOCK, Vector3.new(1.2, 0.2, 0.2), C.black, CFrame.new(0, 0.5, -1.35)) -- a stern royal mouth
	return 0
end
BUILD["Disco Octopus"] = function(m, a, b)
	part(m, BALL, Vector3.new(4.2, 4.6, 4.2), C.purple, CFrame.new(0, 1, 0))
	part(
		m,
		BALL,
		Vector3.one * 2.2,
		C.steel,
		CFrame.new(0, 4, 0),
		{ Material = Enum.Material.Glass, Reflectance = 0.8 }
	) -- a disco ball hat
	for i = 0, 7 do
		local ang = i * math.pi / 4
		for j = 1, 3 do
			part(
				m,
				BALL,
				Vector3.one * (1 - j * 0.2),
				if j % 2 == 0 then C.pink else C.purple,
				CFrame.new(
					math.cos(ang) * (1.4 + j * 0.7),
					-1 - j * 0.6,
					math.sin(ang) * (1.4 + j * 0.7)
				)
			)
		end
	end
	for _, x in { -0.8, 0.8 } do
		part(
			m,
			BLOCK,
			Vector3.new(1.1, 0.7, 0.2),
			if x < 0 then C.red else C.blue,
			CFrame.new(x, 1.4, -2.1),
			{ Material = Enum.Material.Neon }
		) -- 3D glasses
	end
	return 0
end
BUILD["Goose in a Taco"] = function(m, a, b)
	local shell = Color3.fromRGB(240, 200, 90)
	part(
		m,
		CYL,
		Vector3.new(0.4, 6, 6),
		shell,
		CFrame.new(0.9, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	)
	part(
		m,
		CYL,
		Vector3.new(0.4, 6, 6),
		shell,
		CFrame.new(-0.9, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	)
	part(m, BALL, Vector3.new(1.6, 1.2, 5), C.green, CFrame.new(0, 0.4, 0)) -- lettuce
	part(m, BALL, Vector3.new(1.4, 1.6, 2.4), C.white, CFrame.new(0, 1.6, 0.6)) -- the goose
	part(
		m,
		CYL,
		Vector3.new(2.4, 0.6, 0.6),
		C.white,
		CFrame.new(0, 3, -0.6) * CFrame.Angles(0, 0, math.rad(90))
	)
	part(m, BALL, Vector3.one * 1, C.white, CFrame.new(0, 4.2, -0.8))
	part(
		m,
		WEDGE,
		Vector3.new(0.5, 0.4, 0.9),
		C.orange,
		CFrame.new(0, 4.1, -1.5) * CFrame.Angles(math.rad(180), 0, 0)
	)
	part(m, BALL, Vector3.one * 0.25, C.black, CFrame.new(0.3, 4.4, -1.1))
	part(m, BALL, Vector3.one * 0.25, C.black, CFrame.new(-0.3, 4.4, -1.1))
	for i = 1, 5 do -- salsa splats
		part(m, BALL, Vector3.one * 0.45, C.red, CFrame.new(0, 0.9, -2.4 + i * 0.8))
	end
	return 4
end
BUILD["Grandma's Sofa Rocket"] = function(m, a, b)
	local floral = Color3.fromRGB(230, 120, 160)
	part(
		m,
		BLOCK,
		Vector3.new(6, 1.4, 3),
		floral,
		CFrame.new(0, -0.6, 0),
		{ Material = Enum.Material.Fabric }
	)
	part(
		m,
		BLOCK,
		Vector3.new(6, 2.6, 0.9),
		floral,
		CFrame.new(0, 1, 1.1),
		{ Material = Enum.Material.Fabric }
	)
	for _, x in { -3.2, 3.2 } do
		part(
			m,
			BLOCK,
			Vector3.new(0.6, 2, 3),
			floral,
			CFrame.new(x, 0.2, 0),
			{ Material = Enum.Material.Fabric }
		)
		part(
			m,
			CYL,
			Vector3.new(2.4, 1.2, 1.2),
			C.steel,
			CFrame.new(x * 0.6, -0.4, 2.4) * CFrame.Angles(0, math.rad(90), 0),
			{ Material = Enum.Material.Metal }
		)
		part(
			m,
			BALL,
			Vector3.new(1, 1, 1.8),
			C.orange,
			CFrame.new(x * 0.6, -0.4, 3.9),
			{ Material = Enum.Material.Neon }
		) -- rocket flames
	end
	for _, x in { -1.5, 1.5 } do
		part(
			m,
			BLOCK,
			Vector3.new(2.6, 0.6, 2.4),
			C.yellow,
			CFrame.new(x, 0.35, -0.1),
			{ Material = Enum.Material.Fabric }
		) -- cushions
	end
	part(m, BALL, Vector3.one * 1.1, C.purple, CFrame.new(1.8, 1.3, -0.4)) -- a knitted ball
	part(
		m,
		CYL,
		Vector3.new(1.6, 0.1, 0.1),
		C.steel,
		CFrame.new(1.9, 1.5, -0.6) * CFrame.Angles(0, 0, math.rad(40))
	) -- needles
	part(m, BLOCK, Vector3.new(1, 1.4, 0.15), C.white, CFrame.new(-1.8, 1.1, -0.6)) -- a doily
	return 6 -- smoke puffs for a tail
end

-- Generated kite models (ReplicatedStorage.KiteMeshes): a tier with `mesh` flies that model, its
-- parts laid out in kite space like a builder's, sized to `MESH_SPAN` studs across; the part-built
-- builder stays as the fallback while the models load or if one is missing.
local MESH_SPAN = 6
local function buildMesh(m, meshName)
	local store = ReplicatedStorage:FindFirstChild("KiteMeshes")
	local source = store and store:FindFirstChild(meshName)
	if not source then
		return nil
	end
	local pivot, size = source:GetBoundingBox()
	local k = MESH_SPAN / math.max(size.X, size.Y, size.Z)
	for _, src in source:GetDescendants() do
		if src:IsA("BasePart") then
			local p = src:Clone()
			for _, child in p:GetChildren() do
				if
					not (
						child:IsA("SurfaceAppearance")
						or child:IsA("Decal")
						or child:IsA("Texture")
					)
				then
					child:Destroy()
				end
			end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow =
				true, false, false, false, false
			local rel = pivot:ToObjectSpace(src.CFrame)
			p.Size = src.Size * k
			p:SetAttribute("Offset", CFrame.new(rel.Position * k) * (rel - rel.Position))
			p.Parent = m
		end
	end
	return 4
end

-- Event kites (#981), original and code-built: a disc frisbee, a cartoon hammer with lightning
-- bolts and a tin cape. Each returns its tail length, like BUILD.
local EVENT_BUILD = {
	frisbee = function(m)
		local flat = CFrame.Angles(0, math.rad(90), 0) -- the disc faces the player
		part(m, CYL, Vector3.new(0.5, 5, 5), Color3.fromRGB(60, 70, 95), flat)
		local rim = { Material = Enum.Material.Neon }
		part(m, CYL, Vector3.new(0.4, 5.5, 5.5), C.purple, CFrame.new(0, 0, 0.1) * flat, rim)
		part(m, CYL, Vector3.new(0.6, 1.6, 1.6), C.steel, CFrame.new(0, 0, -0.1) * flat)
		return 0
	end,
	hammer = function(m)
		part(m, BLOCK, Vector3.new(4, 2.4, 2.4), C.steel, CFrame.new(0, 1.4, 0))
		part(m, BLOCK, Vector3.new(0.6, 4, 0.6), C.bread, CFrame.new(0, -1.4, 0))
		local bolt = { Material = Enum.Material.Neon }
		for _, x in { -1, 1 } do
			for i, y in { 2.6, 1.6, 0.6 } do
				local tilt = CFrame.Angles(0, 0, math.rad(x * (if i % 2 == 0 then -35 else 35)))
				local at = CFrame.new(x * (2.6 + i * 0.3), y, 0) * tilt
				part(m, BLOCK, Vector3.new(0.3, 1.2, 0.2), C.yellow, at, bolt)
			end
		end
		return 3
	end,
	cloak = function(m)
		local foil = { Material = Enum.Material.Foil }
		part(m, BLOCK, Vector3.new(4.4, 5, 0.15), C.steel, CFrame.new(0, -0.4, 0), foil)
		part(m, BLOCK, Vector3.new(3, 0.5, 0.3), C.purple, CFrame.new(0, 2.2, -0.1))
		for _, x in { -1.6, 1.6 } do
			part(m, BALL, Vector3.one * 0.9, C.steel, CFrame.new(x, 2.2, -0.1), foil)
		end
		return 4
	end,
	-- The Spice-Breeze kites (#1017): a mechanical dragonfly whose glassy wings flap (`Flap`), a
	-- little hover barge on a glowing spice keel, and a golden sand-wurm with glowing blue eyes.
	thopter = function(m)
		local up = CFrame.Angles(0, 0, math.rad(90))
		part(m, CYL, Vector3.new(4.6, 0.7, 0.7), C.steel, up, { Material = Enum.Material.Metal })
		part(m, BALL, Vector3.one * 1.3, C.steel, CFrame.new(0, 2.6, 0))
		for _, x in { -0.35, 0.35 } do
			part(
				m,
				BALL,
				Vector3.one * 0.45,
				C.blue,
				CFrame.new(x, 2.8, -0.5),
				{ Material = Enum.Material.Neon }
			)
		end
		for _, wing in { { -1, 1.3 }, { 1, 1.3 }, { -1, 0.3 }, { 1, 0.3 } } do
			local at = CFrame.new(wing[1] * 1.9, wing[2], 0)
				* CFrame.Angles(0, 0, math.rad(wing[1] * 8))
			local glass = { Material = Enum.Material.Glass, Transparency = 0.35 }
			part(m, BLOCK, Vector3.new(3.2, 0.9, 0.1), Color3.fromRGB(205, 235, 255), at, glass):SetAttribute(
				"Flap",
				wing[1]
			)
		end
		return 0
	end,
	skiff = function(m)
		local wood = { Material = Enum.Material.WoodPlanks }
		part(m, BLOCK, Vector3.new(4.6, 1.2, 2), C.bread, CFrame.new(0, -0.6, 0), wood) -- the hull
		part(
			m,
			WEDGE,
			Vector3.new(0.2, 3.2, 2.4),
			C.white,
			CFrame.new(0, 1.4, 0),
			{ Material = Enum.Material.Fabric }
		)
		part(
			m,
			CYL,
			Vector3.new(4.4, 0.25, 0.25),
			C.bread,
			CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		local glow = { Material = Enum.Material.Neon }
		part(
			m,
			BLOCK,
			Vector3.new(4, 0.2, 1.6),
			Color3.fromRGB(255, 140, 40),
			CFrame.new(0, -1.3, 0),
			glow
		)
		return 2
	end,
	wurm_rider = function(m)
		local gold = { Material = Enum.Material.Metal }
		for i = 0, 4 do -- an S of golden segments, the head on top
			local at = CFrame.new(math.sin(i * 1.3) * 0.9, 2.2 - i * 1.1, 0)
			part(m, BALL, Vector3.one * (1.9 - i * 0.22), C.yellow, at, gold)
		end
		for _, x in { -0.45, 0.45 } do
			part(
				m,
				BALL,
				Vector3.one * 0.5,
				C.blue,
				CFrame.new(x, 2.5, -0.8),
				{ Material = Enum.Material.Neon }
			)
		end
		return 0
	end,
}

-- The Cloak's crinkly silver foil trail, on the character's root (every client draws it).
local function foilTrail(root, on)
	for _, name in { "FoilTrail", "FoilTop", "FoilBottom" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if not on then
		return
	end
	local trail = Instance.new("Trail")
	trail.Name = "FoilTrail"
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "FoilTop", "FoilBottom"
	a0.Position, a1.Position = Vector3.new(0, 1.5, 0.6), Vector3.new(0, -1.5, 0.6)
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime, trail.LightEmission, trail.MinLength = 0.7, 0.5, 0.2
	-- The Golden Wurm-Rider's `trail: spice` is orange spice-dust instead (#1017).
	local spice = on == "spice"
	trail.Color = if spice
		then ColorSequence.new(Color3.fromRGB(255, 150, 50), Color3.fromRGB(160, 82, 45))
		else ColorSequence.new(C.white, C.steel)
	local crinkle = {} -- jagged width: the foil crumples along its length
	for i = 0, 8 do
		table.insert(crinkle, NumberSequenceKeypoint.new(i / 8, 0.1 + (i % 2) * 0.35))
	end
	trail.Transparency, trail.WidthScale = NumberSequence.new(0.1, 1), NumberSequence.new(crinkle)
	trail.Parent = root
	a0.Parent, a1.Parent = root, root
	return trail
end

local kites = {}

local function colours(player)
	local list = { C.red, C.yellow, C.blue, C.green, C.pink, C.purple }
	return list[player.UserId % #list + 1], list[(player.UserId + 2) % #list + 1]
end

-- Rainbow Trail pass (cosmetic only): a full-spectrum trail on the kite and a tag over the
-- owner's name. The server sets the RainbowTrail attribute from pass ownership.
local TEXT = { rainbow = "🌈 Rainbow" }
local function rainbow(core, player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	local old = head and head:FindFirstChild("RainbowTag")
	if old then
		old:Destroy()
	end
	if player:GetAttribute("RainbowTrail") ~= true then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, -1, 0), Vector3.new(0, 1, 0)
	a0.Parent, a1.Parent = core, core
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 7, 0.9, 1)))
	end
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "RainbowTrail", a0, a1
	trail.Color, trail.Lifetime, trail.LightEmission = ColorSequence.new(keys), 1.2, 0.5
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = core
	if head then
		local tag = Instance.new("BillboardGui")
		tag.Name, tag.Size, tag.StudsOffset =
			"RainbowTag", UDim2.fromOffset(120, 28), Vector3.new(0, 3.2, 0)
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(1, 1), 1, true
		label.Text, label.TextColor3, label.Font = TEXT.rainbow, C.white, Enum.Font.GothamBold
		local fit = Instance.new("UITextSizeConstraint")
		fit.MinTextSize, fit.MaxTextSize, fit.Parent = 14, 24, label
		label.Parent, tag.Parent = tag, head
	end
	return trail
end

-- The template's Kite Locker preview (#1191): a fresh model of any locker entry, in kite space
-- around the origin with a short bow tail, built from the same builders the sky flies. Set on
-- the shared KiteTiers table the HUD already holds; built only when the locker's pick changes.
KiteTiers.preview = function(entry)
	local model, a, b = Instance.new("Model"), colours(me)
	local tier = TIERS[entry.index or 1] or TIERS[1]
	local build = entry.id and EVENT_BUILD[entry.id]
	local tail = if build
		then build(model)
		else tier.mesh and buildMesh(model, tier.mesh) or BUILD[tier.name](model, a, b)
	for i = 1, math.min(tail, 5) do
		local at = CFrame.new(0, -3 - i * 1.1, 0) * CFrame.Angles(0, 0, math.rad(i % 2 * 30 - 15))
		part(model, BLOCK, Vector3.new(0.9, 0.5, 0.15), if i % 2 == 0 then a else b, at)
	end
	for _, p in model:GetChildren() do
		p.CFrame = p:GetAttribute("Offset") or CFrame.new() -- the flyer applies it each frame
	end
	return model
end

local function dress(kite, player, tier)
	if kite.model then
		kite.model:Destroy()
	end
	local a, b = colours(player)
	local model = Instance.new("Model")
	model.Name = "Kite_" .. player.Name
	model:SetAttribute("Flyer", player.UserId) -- the template's KiteWorld strings it (#1143)
	local event = eventOf(player)
	event = event and EVENT_BUILD[event.id] and event
	local name = if event then event.id else tier.name
	local tailCount = if event
		then EVENT_BUILD[event.id](model)
		else tier.mesh and buildMesh(model, tier.mesh) or BUILD[tier.name](model, a, b)
	-- Foil, rainbow and rebirth trails stream geometry every frame: juice like the
	-- sparkles (#1569), so the RenderStepped loop drops them under Lite and reduced motion.
	kite.trails = { foilTrail(kite.root, event and event.trail) }
	kite.parts = model:GetChildren()
	kite.tail = {}
	for i = 1, tailCount do
		local dragon = name == "Sky Dragon"
		local bubble = name == "Spin-Cycle Washer"
		local bow = part(
			model,
			if dragon or bubble then BALL else BLOCK,
			if dragon
				then Vector3.new(1.6, 1.6, 1.6)
				elseif bubble then Vector3.one * 0.8
				else Vector3.new(0.9, 0.5, 0.15),
			if bubble then Color3.fromRGB(200, 235, 255) else if i % 2 == 0 then a else b,
			nil,
			if bubble then { Material = Enum.Material.Glass, Transparency = 0.4 } else nil
		)
		kite.tail[i] = bow
	end
	local knot = Instance.new("Attachment")
	knot.Name = "Knot"
	knot.Parent = kite.parts[1]
	local last = kite.tail[tailCount]
	if last then
		last.Name = "TailTip" -- KiteWorld streams its Trail from here
	end
	-- Rebirths show on the kite: sparkles, and from the second a trail whose colour turns
	-- every ten rebirths (#976's kiteTrail rung), both growing.
	local stars = player:GetAttribute("Rebirths") or 0
	if stars > 0 then
		local core = kite.parts[1]
		local fx = Instance.new("ParticleEmitter")
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Rate, fx.LightEmission = math.min(6 + stars * 4, 40), 1
		fx.Lifetime, fx.Speed = NumberRange.new(0.8, 1.4), NumberRange.new(1, 3)
		fx.Color = ColorSequence.new(C.yellow, C.pink)
		fx.Size = NumberSequence.new(1 + math.min(stars, 10) * 0.2, 0)
		-- Up to 40/s on every rebirthed kite in view: juice, so Lite and reduced motion stop
		-- it (the RenderStepped loop below follows the gate as it changes) (#1569).
		fx.Enabled, kite.sparkle = flutter.world.juice(), fx
		fx.Parent = core
		if stars >= 2 then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0)
			a0.Parent, a1.Parent = core, core
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Lifetime, trail.LightEmission = math.min(0.4 + stars * 0.1, 1.5), 0.6
			local decade = (stars // 10) % 6 / 6 -- a new colour every 10 rebirths (#976)
			trail.Color = ColorSequence.new(
				Color3.fromHSV(decade, 0.85, 1),
				Color3.fromHSV((decade + 1 / 6) % 1, 0.85, 1)
			)
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.Enabled = flutter.world.juice()
			trail.Parent = core
			table.insert(kite.trails, trail)
		end
	end
	local bow = rainbow(kite.parts[1], player)
	if bow then
		table.insert(kite.trails, bow)
	end
	model.Parent = workspace
	kite.model, kite.tier, kite.dragon = model, tier, name == "Sky Dragon"
end

-- A pop-up when the local player's kite changes: its name and what it lets them do.
local toastGui = Instance.new("ScreenGui")
toastGui.Name, toastGui.ResetOnSpawn, toastGui.DisplayOrder = "KiteToast", false, 20
toastGui.Parent = me:WaitForChild("PlayerGui")
local toast = Instance.new("Frame")
-- #973: a slim toast under the notice line instead of a big card over the character.
toast.AnchorPoint, toast.Position, toast.Size =
	Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.24), UDim2.new(0.6, 0, 0, 74)
toast.BackgroundColor3, toast.Visible = Color3.fromRGB(255, 150, 40), false
toast.Parent = toastGui
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 20)
local stroke = Instance.new("UIStroke", toast)
stroke.Thickness, stroke.Color = 4, Color3.fromRGB(40, 30, 60)
local wide = Instance.new("UISizeConstraint")
wide.MaxSize, wide.Parent = Vector2.new(480, math.huge), toast
local toastScale = Instance.new("UIScale", toast)
local function line(y, h, size)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.Size, t.Position =
		1, UDim2.new(1, -20, 0, h), UDim2.new(0, 10, 0, y)
	t.Font, t.TextScaled, t.TextColor3 = Enum.Font.FredokaOne, true, Color3.new(1, 1, 1)
	local s = Instance.new("UIStroke", t)
	s.Thickness, s.Color = 2.5, Color3.fromRGB(40, 30, 60)
	Instance.new("UITextSizeConstraint", t).MaxTextSize = size
	t.Parent = toast
	return t
end
local toastName, toastPerk = line(8, 30, 22), line(40, 26, 18)
local toastSeq = 0
-- One moment at a time (Persia, 12-27): while the level-up card holds the screen, a kite it
-- already names needs no toast of its own; any other waits until the card closes.
local function levelUpCard(): GuiObject?
	local fx = me.PlayerGui:FindFirstChild("SimulatorFX")
	local card = fx and fx:FindFirstChild("LevelUp")
	return if card and card:IsA("GuiObject") and card.Visible then card else nil
end
local function namedBy(card: GuiObject, name: string): boolean
	for _, d in card:GetDescendants() do
		if d:IsA("TextLabel") and string.find(d.Text, name, 1, true) then
			return true
		end
	end
	return false
end
local showToast
local function announce(tier)
	local card = levelUpCard()
	if not card then
		showToast(tier)
	elseif not namedBy(card, tier.name) then
		task.delay(0.5, announce, tier)
	end
end
function showToast(tier)
	toastSeq += 1
	local seq = toastSeq
	toastName.Text, toastPerk.Text = `New kite! {tier.name}`, tier.perk
	toast.Visible, toastScale.Scale = true, 0
	-- The game's new-kite sound, unless the player turned sound effects off.
	local SoundService = game:GetService("SoundService")
	-- A brainrot kite has its own sound (sfx_<sound>); every other kite the new-kite one.
	local id = tier.sound and SoundService:GetAttribute(`sfx_{tier.sound}`)
		or SoundService:GetAttribute("sfx_newKite")
	if id and not SoundService:GetAttribute("sfxMuted") then
		-- #1567: ride the SfxFader bus when the template's Sfx built one, so the toast
		-- follows the sound-effects slider; the lone output is the pre-bus fallback.
		local out = SoundService:FindFirstChild("KiteOut") or Instance.new("AudioDeviceOutput")
		out.Name, out.Parent = "KiteOut", SoundService
		local player = Instance.new("AudioPlayer")
		player.Asset = if type(id) == "number" then `rbxassetid://{id}` else id
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = SoundService:FindFirstChild("SfxFader") or out
		wire.Parent = player
		player.Parent = SoundService
		player:Play()
		task.delay(4, player.Destroy, player)
	end
	TweenService:Create(
		toastScale,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
	task.delay(3, function()
		if seq == toastSeq then
			TweenService:Create(toastScale, TweenInfo.new(0.25), { Scale = 0 }):Play()
			task.wait(0.3)
			if seq == toastSeq then
				toast.Visible = false
			end
		end
	end)
end

-- Abilities for the local player.
local perks = perksFor(1)
local glide = glideFor(1)
local gliding = false -- this player's kite is carrying them (#968)
local baseSpeed, baseJump
local jumpsLeft = 1
local myKite = nil -- the event kite this player flies, if any (#981)
local bounces, airPeak, jumpHeld, diving = 0, nil, false, false
local glidedAt, divedAt = -math.huge, -math.huge
local function setAbilities(index)
	myKite = eventOf(me)
	perks = KiteTiers.eventPerks(perksFor(index), myKite)
	glide = KiteTiers.eventGlide(glideFor(index), myKite)
end
-- A landing: the Frisbee bounces a fall back up (a chain of `bounces`), and a Hammer dive
-- that lands fires the raid's dive tap (the server counts it only on a shield pad).
local function landed(humanoid, root)
	local drop = (airPeak or root.Position.Y) - root.Position.Y
	airPeak = nil
	if os.clock() - divedAt < 0.3 then -- whichever of this and the glide step runs first
		divedAt = -math.huge
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local raidTap = remotes and remotes:FindFirstChild("RaidTap") -- the raid's dive weighting
		if raidTap then
			raidTap:FireServer(true)
		end
	end
	local jumpV = if humanoid.UseJumpPower
		then humanoid.JumpPower
		else math.sqrt(2 * workspace.Gravity * humanoid.JumpHeight)
	local up
	up, bounces = KiteTiers.bounce(myKite, jumpV, bounces, drop)
	if up then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
	end
end
local function applyPerks(humanoid)
	baseSpeed = baseSpeed or humanoid.WalkSpeed
	baseJump = baseJump
		or (if humanoid.UseJumpPower then humanoid.JumpPower else humanoid.JumpHeight)
	humanoid.WalkSpeed = baseSpeed * perks.speed
	if humanoid.UseJumpPower then
		humanoid.JumpPower = baseJump * perks.jump
	else
		humanoid.JumpHeight = baseJump * perks.jump
	end
end

local function track(player)
	local function onCharacter(character)
		local old = kites[player]
		if old then
			if old.model then
				old.model:Destroy()
			end
			if old.conn then
				old.conn:Disconnect()
			end
		end
		local hand = character:WaitForChild("RightHand", 10)
			or character:WaitForChild("Right Arm", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not (hand and root and humanoid) then
			return
		end
		local kite = { root = root, lift = 0 }
		local grip = Instance.new("Attachment")
		grip.Name, grip.Position, grip.Parent = "KiteGrip", Vector3.new(0, -0.5, 0), hand
		local tier, index = tierFor(player:GetAttribute("Upgrade") or 0)
		dress(kite, player, tier)
		kite.index = index
		local stats = player:WaitForChild("leaderstats", 10)
		local breeze = stats and stats:FindFirstChildWhichIsA("ValueBase")
		if breeze then
			local last = breeze.Value
			kite.conn = breeze.Changed:Connect(function(v)
				if v > last then
					kite.lift = math.min(kite.lift + 2.5, 14)
				end
				last = v
			end)
		end
		kites[player] = kite
		if player == me then
			setAbilities(index)
			baseSpeed, baseJump = nil, nil
			applyPerks(humanoid)
			humanoid.StateChanged:Connect(function(_, new)
				if new == Enum.HumanoidStateType.Landed then
					landed(humanoid, root)
				end
				if
					new == Enum.HumanoidStateType.Landed
					or new == Enum.HumanoidStateType.Running
				then
					jumpsLeft = perks.jumps - 1
				end
			end)
		end
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	player:GetAttributeChangedSignal("RainbowTrail"):Connect(function()
		local kite = kites[player]
		if kite then
			dress(kite, player, kite.tier)
		end
	end)
	player:GetAttributeChangedSignal("Rebirths"):Connect(function()
		local kite = kites[player]
		if kite then
			dress(kite, player, kite.tier)
		end
	end)
	player:GetAttributeChangedSignal("EventKite"):Connect(function()
		local kite = kites[player]
		if kite then
			dress(kite, player, kite.tier) -- every client flies the event kite's look
			if player == me then
				setAbilities(kite.index)
			end
		end
	end)
	player:GetAttributeChangedSignal("Upgrade"):Connect(function()
		local kite = kites[player]
		if not kite then
			return
		end
		local tier, index = tierFor(player:GetAttribute("Upgrade") or 0)
		if index ~= kite.index then
			local grew = index > kite.index
			kite.index = index
			dress(kite, player, tier)
			if player == me then
				setAbilities(index)
				local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					applyPerks(humanoid)
				end
				if grew then
					announce(tier)
				end
			end
		end
	end)
end

-- Double jump: a jump press in the air spends one of the extra jumps.
UserInputService.JumpRequest:Connect(function()
	local character = me.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or perks.jumps <= 1 or KiteTiers.canDive(myKite, os.clock() - glidedAt) then
		return -- a Hammer press right after a glide dives instead
	end
	local state = humanoid:GetState()
	if
		(state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
		and jumpsLeft > 0
	then
		jumpsLeft -= 1
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			root.AssemblyLinearVelocity = Vector3.new(
				root.AssemblyLinearVelocity.X,
				55 * perks.jump,
				root.AssemblyLinearVelocity.Z
			)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local kite = kites[player]
	if kite then
		if kite.model then
			kite.model:Destroy()
		end
		if kite.conn then
			kite.conn:Disconnect()
		end
		kites[player] = nil
	end
end)
for _, p in Players:GetPlayers() do
	track(p)
end
Players.PlayerAdded:Connect(track)

RunService.RenderStepped:Connect(function(dt)
	local t, still = os.clock(), not flutter.world.juice()
	for player, kite in kites do
		local root = kite.root
		if not (root and root.Parent and kite.model and kite.model.Parent) then
			continue
		end
		if kite.sparkle then
			kite.sparkle.Enabled = not still
		end
		for _, trail in kite.trails or {} do
			trail.Enabled = not still
		end
		local level = player:GetAttribute("Upgrade") or 0
		local scale, flyAhead, flyUp = KiteTiers.fly( -- yours smaller and higher (#1170)
			kite.tier.size * (1 + math.min(level - kite.tier.at, 4) * 0.05),
			player == me
		)
		kite.lift = math.max(kite.lift - dt * 2, 0)
		local seed = player.UserId % 100
		-- Out in front of the player (along the camera for yourself) so it stays on screen.
		local ahead = if player == me then camera.CFrame.LookVector else root.CFrame.LookVector
		ahead = Vector3.new(ahead.X, 0, ahead.Z)
		ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
		local right = ahead:Cross(Vector3.yAxis)
		local carryAhead, carrySide, carryUp = KiteTiers.carry(scale)
		local goal = if player == me and gliding
			then root.Position
				+ ahead * carryAhead
				+ right * carrySide
				+ Vector3.new(0, carryUp, 0) -- carrying you, in frame
			else root.Position
				+ ahead * flyAhead
				+ right * (7 + math.sin(t * 0.7 + seed) * 3)
				+ Vector3.new(0, flyUp + kite.lift * 0.5 + math.sin(t * 1.3 + seed) * 1.5, 0)
		kite.pos = if kite.pos then kite.pos:Lerp(goal, math.min(dt * 3, 1)) else goal
		if player == me then
			me:SetAttribute("KiteAt", kite.pos) -- local only: Sky Rings checks it against each ring
		end
		local facing = CFrame.lookAt(kite.pos, root.Position + Vector3.new(0, 4, 0))
		-- The wind eases, so a streak's jump or break swells the flutter instead of popping it.
		local gust = flutter.wind(player:GetAttribute("GustCombo"), nil)
		kite.wind = if kite.wind then kite.wind + (gust - kite.wind) * math.min(dt * 2, 1) else gust
		local pitch, yaw = flutter.rules.sail(t, seed, kite.wind, still)
		local roll = if still then 0 else math.rad(math.sin(t * 2 + seed) * 10)
		local body = facing * CFrame.Angles(math.rad(-20) + pitch, yaw, roll)
		for _, p in kite.parts do
			local o = p:GetAttribute("Offset")
			if o then
				local base = p:GetAttribute("Base") or p.Size
				p:SetAttribute("Base", base)
				p.Size = base * scale
				local flap = p:GetAttribute("Flap") -- the Thopter-Wing's wings beat (#1017)
				local beat = if flap
					then CFrame.Angles(0, 0, flap * math.sin(t * 18) * 0.5)
					else CFrame.new()
				p.CFrame = body * CFrame.new(o.Position * scale) * beat * (o - o.Position)
			end
		end
		local tipY = if kite.dragon then 0 else -2.9
		local tip = body * CFrame.new(0, tipY * scale, if kite.dragon then 1.8 * scale else 0)
		for i, bow in kite.tail do
			local wave = flutter.rules.tail(t, i, seed, kite.wind, still)
			local base = bow:GetAttribute("Base") or bow.Size
			bow:SetAttribute("Base", base)
			local shrink = if kite.dragon then (1 - i * 0.07) else 1
			bow.Size = base * scale * 0.8 * shrink
			if kite.dragon then
				bow.CFrame = tip * CFrame.new(wave, -i * 0.6 * scale, i * 1.3 * scale)
			else
				bow.CFrame = tip
					* CFrame.new(wave, -i * 1.4 * scale, 0)
					* CFrame.Angles(0, 0, wave * 0.4)
			end
		end
	end
end)

-- Kite gliding (#968): hold jump in the air and your kite carries you. The default controls
-- write Humanoid.Jump from the jump key, the gamepad's A and the phone's jump button each
-- frame at Input priority, so reading it just after covers every device. A LinearVelocity on
-- the root flies you where you steer at the kite's glide speed and caps the fall at its sink
-- rate (KiteTiers.glideFor); the Humanoid's own air control would hold you to walking pace.
local function carrier(root: BasePart): LinearVelocity
	local pull = root:FindFirstChild("KiteGlide") :: LinearVelocity?
	if pull then
		return pull
	end
	local hold = Instance.new("Attachment")
	hold.Name, hold.Parent = "KiteGlideAttachment", root
	local made = Instance.new("LinearVelocity")
	made.Name, made.Attachment0, made.Enabled = "KiteGlide", hold, false
	made.RelativeTo = Enum.ActuatorRelativeTo.World
	made.MaxForce = 1e6
	made.Parent = root
	return made
end
-- Spice-Wind thermals (#1017): a glider inside one of the dune place's glowing columns rides
-- it up (the island model streams Persistent, so its thermals are always here to read).
-- It returns the top of the column the root is in, or nil.
local function updraft(pos: Vector3): number?
	local dune = workspace:FindFirstChild("DuneCloud")
	local thermals = dune and dune:FindFirstChild("Thermals")
	for _, column in if thermals then thermals:GetChildren() else {} do
		if column.Name == "Thermal" and column:IsA("BasePart") then
			local top = column:GetAttribute("Top") or 0
			local at = column.Position
			if Rules.inThermal(pos, at.X, at.Z, top, column.Size.Y / 2) then
				return top
			end
		end
	end
	return nil
end
local riding = {} -- Rules.thermalLift's memory: the last column and how long its lift carries
RunService:BindToRenderStep("KiteGlide", Enum.RenderPriority.Input.Value + 1, function()
	local character = me.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		gliding = false
		return
	end
	local v = root.AssemblyLinearVelocity
	local state = humanoid:GetState()
	local falling = state == Enum.HumanoidStateType.Freefall
	if falling or state == Enum.HumanoidStateType.Jumping then
		airPeak = math.max(airPeak or root.Position.Y, root.Position.Y)
	end
	-- The Hammer (#981): pressing jump again just after a glide dives straight down.
	local pressed = humanoid.Jump and not jumpHeld
	jumpHeld = humanoid.Jump
	diving = falling and (diving or pressed and KiteTiers.canDive(myKite, os.clock() - glidedAt))
	gliding = not diving and falling and humanoid.Jump and (gliding or v.Y < 0)
	glidedAt = if gliding then os.clock() else glidedAt
	local pull = carrier(root)
	pull.Enabled = gliding or diving
	if diving then
		divedAt = os.clock()
		pull.VectorVelocity = Vector3.new(0, -KiteTiers.DIVE, 0)
		return
	elseif not gliding then
		return
	end
	local steer = humanoid.MoveDirection
	local flat = Vector3.new(v.X, 0, v.Z)
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local heading = if steer.Magnitude > 0.1
		then steer.Unit
		elseif flat.Magnitude > 1 then flat.Unit
		else look.Unit
	-- ease toward glide speed so a turn banks instead of snapping
	local next = flat:Lerp(heading * glide.speed, 0.08)
	local lifted = Rules.thermalLift(riding, updraft(root.Position), root.Position.Y, os.clock())
	local rise = if lifted then Rules.THERMAL.lift else -glide.sink
	pull.VectorVelocity = Vector3.new(next.X, rise, next.Z)
end)
