-- Heroic Critter Egg on the server (#981): event-only, Static prices, triple, pity and power.
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/kite-rush/Config")
local CritterEgg = require("../templates/simulator/src/server/CritterEgg")
local fs = require("@lune/fs")
local Economy = require("../packages/framework/src/Economy")
local EventEgg = require("../templates/simulator/src/shared/EventEgg")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")

local function setup(on: boolean, restricted: boolean?)
	local inventory = Inventory.new({
		collection = Collectibles.new(EventEgg.collection(Config)),
		capacity = 50,
		slots = 3,
	})
	local log = { hatched = 0, synced = 0 }
	local egg = CritterEgg.new(Config, Rules, EventEgg, {
		economy = Economy.new(Config.currencies),
		inventory = inventory,
		on = function()
			return on
		end,
		random = function()
			return 0 -- always a Captain Caw, unless pity steps in
		end,
		held = function()
			return false
		end,
		hatched = function()
			log.hatched += 1
		end,
		sync = function()
			log.synced += 1
		end,
		restricted = function()
			return restricted == true
		end,
	})
	local data = Rules.defaults(Config)
	data.inventory.i1 = { id = Config.collection.collectibles[1].id, equipped = true }
	data.nextUid = 1
	return egg, data, log
end

return function(t)
	t.test("the egg sells only during the event", function()
		local egg, data = setup(false)
		data.currencies.Static = 99999
		t.expect(#egg.hatch("p", data, false) == 0 and data.currencies.Static == 99999, "off")
	end)

	t.test("players barred from paid random items can't hatch it (Static Pack)", function()
		local egg, data = setup(true, true)
		data.currencies.Static = 99999
		t.expect(#egg.hatch("p", data, true) == 0 and data.currencies.Static == 99999)
	end)

	t.test("one hatch costs 1500 Static, three cost 4200, all or nothing", function()
		local egg, data, log = setup(true)
		data.currencies.Static, data.currencies.Breeze = 5000, 1e9
		t.expect(#egg.hatch("p", data, false) == 1 and data.currencies.Static == 3500, "one")
		t.expect(#egg.hatch("p", data, true) == 0 and data.currencies.Static == 3500, "short")
		data.currencies.Static = 4200
		t.expect(#egg.hatch("p", data, true) == 3 and data.currencies.Static == 0, "three")
		t.expect(data.currencies.Breeze == 1e9, "Breeze is never spent")
		t.expect(log.hatched == 4 and log.synced == 2, `{log.hatched} {log.synced}`)
		t.expect(data.eventPity == 4, `pity {data.eventPity}`)
	end)

	t.test("a single hatch spends a banked questline hatch before Static", function()
		local egg, data = setup(true)
		data.currencies.Static, data.eventHatches = 0, 1
		t.expect(#egg.hatch("p", data, true) == 0 and data.eventHatches == 1, "triple keeps it")
		t.expect(#egg.hatch("p", data, false) == 1 and data.eventHatches == 0, "banked")
		t.expect(data.currencies.Static == 0, "free")
		t.expect(#egg.hatch("p", data, false) == 0, "then Static again")
		data.currencies.Static = 1500
		t.expect(#egg.hatch("p", data, false) == 1 and data.currencies.Static == 0, "paid")
	end)

	t.test("the pity hatch is saved and each critter stores its relative power", function()
		local egg, data = setup(true)
		data.currencies.Static, data.eventPity = 1500, 24
		local best = EventEgg.best(Config, data)
		t.expect(egg.hatch("p", data, false)[1] == "storm_frog" and data.eventPity == 0, "pity")
		local item = data.inventory.i2
		t.expect(math.abs(item.power - 1.3 * best) < 1e-9, `power {item.power}`)
	end)

	t.test("the server wires the egg behind spec.event and sells it for no Robux", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local egg = fs.readFile("templates/simulator/src/server/CritterEgg.luau")
		t.expect(string.find(server, "if spec.event and EventEgg.spec(spec) then", 1, true), "gate")
		t.expect(string.find(server, 'remote("HatchEventEgg"', 1, true), "the HUD's remote")
		t.expect(string.find(egg, '"PatchworkChunk"', 1, true), "stands on a chunk")
		t.expect(not string.find(egg, "MarketplaceService"), "no Robux purchase")
	end)
	t.test("on a PatchworkChunk Model the station stands on its first Patch", function()
		local roblox = require("@lune/roblox")
		local chunk = roblox.Instance.new("Model")
		local rock = roblox.Instance.new("Part")
		rock.Name, rock.Parent = "Rock", chunk
		t.expect(CritterEgg.spot(chunk) == nil, "no Patch yet: no spot")
		local patch = roblox.Instance.new("Part")
		patch.Name, patch.Parent = "Patch", chunk
		t.expect(CritterEgg.spot(chunk) == patch, "the chunk's Patch")
		t.expect(CritterEgg.spot(rock) == rock, "a tagged part is its own spot")
	end)
end
