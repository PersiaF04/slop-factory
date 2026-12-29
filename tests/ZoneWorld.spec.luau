-- The generated zones' islands (#1756): built lazily, only near the farthest zone reached,
-- each an Atomic Model with its gate, egg pedestal, landing and islets, at ZoneGen's spot.
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Config = require("../games/kite-rush/Config")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local ZoneWorld = require("../templates/simulator/src/server/ZoneWorld")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
}
local LAST = #Config.zones

return function(t)
	t.test("zone world: nothing past the spec until its last zone is reached", function()
		local world = ZoneWorld.start(Config, rbx, MapKit, roblox.Instance.new("Model"))
		t.expect(world.ensure(5) == 0 and world.landing("final") == nil, "zone 5: none")
	end)

	t.test("zone world: reaching a zone builds the next two, once, and travel builds on", function()
		local world = ZoneWorld.start(Config, rbx, MapKit, roblox.Instance.new("Model"))
		t.expect(world.ensure(LAST) == 2 and world.ensure(LAST) == 2, "the next two, once")
		t.expect(world.ensure(LAST + 10) == ZoneWorld.AHEAD + 6, "from reach - BEHIND only")
		t.expect(world.root:FindFirstChild(ZoneGen.id(LAST + 5)) == nil, "far behind: not built")
		local zone, at = ZoneGen.zone(Config, LAST + 5) :: any, world.landing(ZoneGen.id(LAST + 5))
		t.expect(
			at and (at.Position - roblox.Vector3.new(zone.x, zone.y + 0.5, zone.z)).Magnitude < 0.01
		)
		t.expect(world.root:FindFirstChild(zone.id) ~= nil, "built for the trip")
	end)

	t.test("zone world: an island streams whole, gated, with its egg and its islets", function()
		local world = ZoneWorld.start(Config, rbx, MapKit, roblox.Instance.new("Model"))
		world.ensure(LAST)
		for _, n in { LAST + 1, LAST + 2 } do
			local zone = ZoneGen.zone(Config, n) :: any
			local island = world.root:FindFirstChild(zone.id)
			t.expect(island.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic, "atomic")
			t.expect(island:GetAttribute("Zone") == zone.id and island.PrimaryPart ~= nil)
			local gate = island:FindFirstChild(zone.id) -- GateWorld names the gate for its zone
			t.expect(gate and gate:HasTag(ZoneGates.TAG) and gate:GetAttribute("Zone") == zone.id)
			t.expect(island.EggPedestal:GetAttribute("Egg") == zone.biome, "its biome's egg")
			t.expect((island:FindFirstChild("Spire") ~= nil) == zone.landmark, "landmark spire")
			t.expect(#zone.waystations > 0 and island:FindFirstChild("Islet1") ~= nil, "islets")
			local parts = 0
			for _, d in island:GetDescendants() do
				parts += if d:IsA("BasePart") then 1 else 0
			end
			t.expect(parts < 150, `{zone.id} has {parts} parts`)
		end
	end)
end
