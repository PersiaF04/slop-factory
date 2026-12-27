-- Simulator art prompts (#756): each piece's box matches what World.luau builds at its anchor,
-- so a generated model fits where the placeholder parts stood.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Markers = require("../packages/framework/src/Markers")
local Prompts = require("../tools/factory/art/prompts")
local Spec = require("../tools/factory/spec")
local Rules = require("../templates/simulator/src/shared/Rules")
local World = require("../templates/simulator/src/server/World")

-- The axis-aligned box (x, y, z studs) around a part or every part inside a model.
local function box(instance: any): { number }
	local parts = if instance:IsA("BasePart") then { instance } else instance:GetDescendants()
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, part in parts do
		if part:IsA("BasePart") then
			local at, size = part.CFrame.Position, part.Size
			for i, axis in { "X", "Y", "Z" } do
				low[i] = math.min(low[i], at[axis] - size[axis] / 2)
				high[i] = math.max(high[i], at[axis] + size[axis] / 2)
			end
		end
	end
	return { high[1] - low[1], high[2] - low[2], high[3] - low[3] }
end

return function(t)
	local text = fs.readFile("games/kite-rush/spec.yaml")
	local spec = Spec.parse(text, "simulator")
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
	local world = World.build(config, Rules, MapKit, roblox, nil).root
	local pieces = {}
	for _, piece in Prompts.build("simulator", spec).pieces do
		pieces[piece.anchor] = piece
	end
	local plaza, zones = world:FindFirstChild("Plaza"), world:FindFirstChild("Zones")

	t.test("every station's box matches the world it replaces", function()
		local egg = roblox.Instance.new("Model")
		plaza:FindFirstChild("EggPedestal"):Clone().Parent = egg
		plaza:FindFirstChild("Egg"):Clone().Parent = egg
		local built = {
			Spawn = plaza:FindFirstChild("Spawn"),
			TrainPad = plaza:FindFirstChild("TrainSpot"),
			HatchStation = egg,
			Shop = plaza:FindFirstChild("ShopStand"),
		}
		for anchor, instance in built do
			local want, got = box(instance), pieces[anchor].size
			t.expect(
				table.concat(want, "x") == table.concat(got, "x"),
				`{anchor}: {table.concat(got, "x")}`
			)
		end
	end)

	t.test(
		"each zone gets an island the size of its ground and a gate the size of its arch",
		function()
			-- A cylinder floor's part.X is its thickness: the plaza's span is the Z diameter.
			local floor = box(plaza:FindFirstChild("Floor"))
			t.expect(pieces.Plaza.size[1] == math.max(floor[1], floor[3]))
			for index, zone in spec.zones do
				local area = zones:FindFirstChild(zone.id)
				local island, gate = pieces[`Zone:{index}`], pieces[`ZoneGate:{index}`]
				t.expect(island.size[1] == box(area:FindFirstChild("Ground"))[1], zone.id)
				t.expect(
					table.concat(gate.size, "x")
						== table.concat(box(area:FindFirstChild("Gate")), "x")
				)
				t.expect(string.find(island.prompt, zone.name, 1, true) ~= nil, island.prompt)
			end
		end
	)

	t.test("every collectible gets a pet the size of its in-game ball", function()
		for _, pet in spec.collection.collectibles do
			local piece = pieces[`Pet:{pet.id}`]
			t.expect(
				piece and piece.tool == "mesh" and table.concat(piece.size, "x") == "2x2x2",
				pet.id
			)
			t.expect(string.find(piece.prompt, pet.name, 1, true) ~= nil)
		end
	end)

	t.test(
		"the store gets a 512 icon and three 1080p scenes, the breach only with a wurm",
		function()
			local want = { icon = "512x512", thumbnail = "1920x1080", thumbnailHatch = "1920x1080" }
			want.thumbnailWurm = "1920x1080"
			for key, size in want do
				local piece = pieces[`Store:{key}`]
				t.expect(
					piece and piece.tool == "image" and table.concat(piece.size, "x") == size,
					key
				)
				t.expect(string.find(piece.prompt, "no existing characters", 1, true) ~= nil, key)
			end
			t.expect(string.find(pieces["Store:thumbnailWurm"].prompt, "Mega-Wurm", 1, true) ~= nil)
			local calm = table.clone(spec)
			calm.events = nil
			for _, piece in Prompts.build("simulator", calm).pieces do
				t.expect(
					piece.anchor ~= "Store:thumbnailWurm",
					"no wurm event, no breach thumbnail"
				)
			end
		end
	)

	t.test("station anchors are the #755 marker tags, gates keyed by zone number", function()
		for _, tag in Markers.REQUIRED do
			t.expect(pieces[tag] ~= nil, `{tag} has a piece`)
		end
		for index in spec.zones do
			t.expect(Markers.ZONED.ZoneGate and pieces[`ZoneGate:{index}`] ~= nil, `gate {index}`)
		end
	end)
end
