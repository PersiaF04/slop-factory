-- The endless world's first 500 zones (#1756), spec and generated together: every price, bonus
-- and rebirth gate finite and climbing, every id and name unique, no island or islet on top of
-- another, and every dressed island (ZoneWorld + ZoneKit) and tier egg (ZonePool) in budget.
local roblox = require("@lune/roblox")
local Collectibles = require("../packages/framework/src/Collectibles")
local MapKit = require("../packages/framework/src/MapKit")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local ZonePool = require("../templates/simulator/src/shared/ZonePool")
local World = require("../templates/simulator/src/server/World")
local ZoneWorld = require("../templates/simulator/src/server/ZoneWorld")

local TOP = 500
local LAST = #Config.zones
local PARTS = 150 -- an island's budget (it streams in whole)

local function zones(): { any }
	local list = {}
	for n = 1, TOP do
		table.insert(list, Config.zones[n] or ZoneGen.zone(Config, n))
	end
	return list
end

local function finite(x: any): boolean
	return type(x) == "number" and x == x and x >= 0 and x < math.huge
end

local function radius(zone: any): number
	return if zone.landmark then ZoneWorld.RADIUS.landmark else ZoneWorld.RADIUS.zone
end

local function apart(a: any, b: any, room: number): boolean
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= room
end

return function(t)
	t.test("endless zones: 1..500 are finite and climb", function()
		local list = zones()
		t.expect(#list == TOP, `{#list} zones`)
		for n, zone in list do
			local ok = finite(zone.cost) and finite(zone.bonus) and finite(zone.rebirths or 0)
			t.expect(ok and zone.cost <= ZoneGen.CAP, `zone {n} is finite`)
			local before = list[n - 1]
			if before then
				t.expect(zone.cost > before.cost, `zone {n} costs more than zone {n - 1}`)
				t.expect(zone.bonus >= before.bonus, `zone {n} pays at least zone {n - 1}`)
				t.expect((zone.rebirths or 0) >= (before.rebirths or 0), `zone {n}'s gate`)
			end
			t.expect(Rules.abbreviate(zone.cost) ~= "", `zone {n}'s price prints`)
		end
	end)

	t.test("endless zones: 1..500 have unique ids and names", function()
		local ids, names = {}, {}
		for n, zone in zones() do
			t.expect(not ids[zone.id], `zone {n}'s id {zone.id} is zone {ids[zone.id]}'s`)
			t.expect(not names[zone.name], `zone {n}: {zone.name} is zone {names[zone.name]}'s`)
			t.expect(ZoneGen.number(Config, zone.id) == n, `{zone.id} resolves to zone {n}`)
			ids[zone.id], names[zone.name] = n, n
		end
	end)

	t.test("endless zones: no island or islet overlaps another", function()
		local list = zones()
		for i = LAST + 1, TOP do
			local a = list[i]
			for j = i + 1, TOP do
				local b = list[j]
				t.expect(apart(a, b, radius(a) + radius(b)), `{a.id} overlaps {b.id}`)
			end
			for j = LAST + 1, TOP do
				for _, islet in if j ~= i then list[j].waystations else {} do
					local room = radius(a) + ZoneWorld.RADIUS.islet
					t.expect(apart(a, islet, room), `{list[j].id}'s islet is on {a.id}`)
				end
			end
		end
	end)

	t.test("endless zones: every island and tier egg up to 500 stays in budget", function()
		local world = World.build(Config, Rules, MapKit, roblox, nil)
		local sky =
			ZoneWorld.start(Config, roblox, MapKit, roblox.Instance.new("Model"), world.dress)
		for n = LAST + 1, TOP do
			local id = ZoneGen.id(n)
			t.expect(sky.landing(id) ~= nil, `{id} builds`)
			local parts = 0
			for _, d in sky.root[id]:GetDescendants() do
				parts += if d:IsA("BasePart") then 1 else 0
			end
			t.expect(parts < PARTS, `{id} has {parts} parts`)
			sky.root[id]:Destroy()
			local pool = ZonePool.pool(Config, n) :: any
			t.expect(#pool.collectibles > 0 and #pool.rarities > 0, `{id}'s tier egg hatches`)
			Collectibles.new(pool)
		end
	end)
end
