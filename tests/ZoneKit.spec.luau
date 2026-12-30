-- Generated zones' themed dressing kits (#1756): each island wears its biome's (then its tint's)
-- props from the map's own builders, placed from its zone id alone, inside its grass, clear of
-- the landing, gate and egg, and within the island's part budget.
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local World = require("../templates/simulator/src/server/World")
local ZoneKit = require("../templates/simulator/src/server/ZoneKit")
local ZoneWorld = require("../templates/simulator/src/server/ZoneWorld")

local LAST = #Config.zones
local RESERVED = { { 0, 0 }, { 40, 0 } }

local function spec(id: string): any
	for index, zone in Config.zones do
		if zone.id == id then
			return zone.scenery or { World.PROPS[(index - 1) % #World.PROPS + 1] }
		end
	end
	return {}
end

local function parts(model: any): number
	local count = 0
	for _, d in model:GetDescendants() do
		count += if d:IsA("BasePart") then 1 else 0
	end
	return count
end

return function(t)
	t.test("zone kit: a zone's kit is its biome's props, then its tint's", function()
		for n = LAST + 1, LAST + 60 do
			local zone = ZoneGen.zone(Config, n) :: any
			local kinds, own = ZoneKit.kinds(Config, zone), spec(zone.biome)
			t.expect(#kinds > 0 and kinds[1] == own[1], `{zone.id}: leads with its biome's`)
			for _, kind in kinds do
				local themed = table.find(own, kind) or table.find(spec(zone.tint), kind)
				t.expect(themed and table.find(World.SCENERY_KINDS, kind), `{zone.id}: {kind}`)
			end
		end
	end)

	t.test("zone kit: the same zone is always dressed the same, inside its grass", function()
		for n = LAST + 1, LAST + 60 do
			local zone = ZoneGen.zone(Config, n) :: any
			local radius = if zone.landmark
				then ZoneWorld.RADIUS.landmark
				else ZoneWorld.RADIUS.zone
			local plan = ZoneKit.plan(Config, zone, MapKit, radius, RESERVED)
			local again = ZoneKit.plan(Config, zone, MapKit, radius, RESERVED)
			t.expect(#plan == ZoneKit.COUNT and #again == ZoneKit.COUNT, `{zone.id}: {#plan} props`)
			for i, prop in plan do
				t.expect(
					prop.x == again[i].x and prop.z == again[i].z and prop.prop == again[i].prop
				)
				t.expect(math.sqrt(prop.x ^ 2 + prop.z ^ 2) <= radius - ZoneKit.RIM, "on the grass")
				for _, spot in RESERVED do
					local d = math.sqrt((prop.x - spot[1]) ^ 2 + (prop.z - spot[2]) ^ 2)
					t.expect(d >= ZoneKit.CLEAR, `{zone.id}: clear of the landing and the gate`)
				end
			end
		end
		local a = ZoneKit.plan(Config, ZoneGen.zone(Config, LAST + 2), MapKit, 60, RESERVED)
		local b = ZoneKit.plan(Config, ZoneGen.zone(Config, LAST + 3), MapKit, 60, RESERVED)
		t.expect(a[1].x ~= b[1].x, "each zone its own layout")
	end)

	t.test("zone kit: dressed islands stand their props and stay within the budget", function()
		local world = World.build(Config, Rules, MapKit, roblox, nil)
		local dressed =
			ZoneWorld.start(Config, roblox, MapKit, roblox.Instance.new("Model"), world.dress)
		local plain = ZoneWorld.start(Config, roblox, MapKit, roblox.Instance.new("Model"))
		dressed.ensure(LAST + 4)
		plain.ensure(LAST + 4)
		for n = LAST + 1, LAST + 6 do
			local id = ZoneGen.id(n)
			local with, without = parts(dressed.root[id]), parts(plain.root[id])
			t.expect(with >= without + ZoneKit.COUNT, `{id}: {with - without} prop parts`)
			t.expect(with < 150, `{id} has {with} parts`)
		end
	end)
end
