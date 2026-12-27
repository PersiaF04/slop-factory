-- Heroic Critter Egg (#981): seeded odds, exact pity and power relative to the best critter.
local Config = require("../games/kite-rush/Config")
local EventEgg = require("../templates/simulator/src/shared/EventEgg")
local Rules = require("../templates/simulator/src/shared/Rules")

local spec: any = Config
local EGG = spec.event.egg

-- Park-Miller minimal standard RNG: the same seed always gives the same rolls.
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = state * 16807 % 2147483647
		return state / 2147483647
	end
end

return function(t)
	t.test("the odds sum to 100 and seeded rolls land near them", function()
		local total, counts, random = 0, {}, seeded(42)
		for _, critter in EGG.critters do
			total += critter.odds
		end
		t.expect(math.abs(total - 100) < 1e-9, `odds sum {total}`)
		local n = 200000
		for _ = 1, n do
			local id = EventEgg.roll(EGG, random).id
			counts[id] = (counts[id] or 0) + 1
		end
		for _, critter in EGG.critters do
			local share = 100 * (counts[critter.id] or 0) / n
			local slack = math.max(0.06, critter.odds * 0.04)
			t.expect(math.abs(share - critter.odds) < slack, `{critter.id}: {share}%`)
		end
		local again = seeded(42)
		t.expect(EventEgg.roll(EGG, again).id == EventEgg.roll(EGG, seeded(42)).id, "seeded")
	end)

	t.test("pity fires on exactly every 25th hatch without a Thunder Frog or better", function()
		local function low()
			return 0 -- always the commonest critter unless pity narrows the pool
		end
		local pity, rares = 0, {}
		for hatch = 1, 75 do
			local critter
			critter, pity = EventEgg.hatch(EGG, pity, low)
			if critter.id ~= "caped_crow" then
				table.insert(rares, `{hatch}:{critter.id}`)
			end
		end
		t.expect(table.concat(rares, ",") == "25:storm_frog,50:storm_frog,75:storm_frog", "")
		t.expect(EventEgg.pityLeft(EGG, 24) == 1, "the next hatch is the pity one")
	end)

	t.test("a natural Thunder Frog or better resets the pity count", function()
		local critter, pity = EventEgg.hatch(EGG, 10, function()
			return 0.9 -- past 50 + 30: a Thunder Frog
		end)
		t.expect(critter.id == "storm_frog" and pity == 0, `{critter.id} {pity}`)
		critter, pity = EventEgg.hatch(EGG, 10, function()
			return 0.6 -- a Iron Pug: below the floor, so the count goes on
		end)
		t.expect(critter.id == "laser_pug" and pity == 11, `{critter.id} {pity}`)
	end)

	t.test("power is the critter's multiplier times the best owned critter", function()
		local data = {
			inventory = {
				i1 = { id = Config.collection.collectibles[1].id, equipped = true },
				i2 = { id = "laser_pug", equipped = false, power = 3 },
			},
		}
		local best = EventEgg.best(Config, data)
		t.expect(best == 3, `best {best}`)
		t.expect(EventEgg.power(EGG.critters[5], best) == 15, "Mini-Sovereign x5")
		t.expect(math.abs(EventEgg.power(EGG.critters[1], best) - 2.4) < 1e-9, "Crow x0.8")
		local first = Config.collection.collectibles[1].bonus
		t.expect(EventEgg.best(Config, {}) == first, "no pets: the first pet's bonus")
	end)

	t.test("critters become collectibles with a spec rarity", function()
		local rarity = {}
		for _, item in EventEgg.collectibles(Config) do
			rarity[item.id] = item.rarity
		end
		t.expect(rarity.caped_crow == "Common" and rarity.mini_sovereign == "Mythic", "")
		t.expect(#EventEgg.collectibles({ collection = Config.collection }) == 0, "no event")
		local pool = EventEgg.collection(Config).collectibles
		t.expect(#pool == #Config.collection.collectibles + 10, "pets, Tempest and Dune critters")
		t.expect(Rules.pet(Config, "laser_pug").name == "Iron Pug", "Rules.pet finds critters")
		-- Dune critters (#1017) stay known pets in the hub, and the dune view knows the Tempest's.
		t.expect(Rules.pet(Config, "baby_wurm").name == "Baby Mega-Wurm", "kept after the event")
		t.expect(rarity.baby_wurm == "Mythic" and rarity.spice_mouse == "Common")
		local dune = Rules.eventView(Config, "dune")
		t.expect(EventEgg.spec(dune).name == "Dune Critter Egg", "the view hatches its own egg")
		t.expect(#EventEgg.collection(dune).collectibles == #pool, "the same pets in both places")
	end)
	t.test(
		"Static-bought Tempest critters are paid items in trades, Dune ones not (#1566)",
		function()
			local Collectibles = require("../packages/framework/src/Collectibles")
			local Inventory = require("../packages/framework/src/Inventory")
			local Trades = require("../packages/framework/src/Trades")
			local collection = Collectibles.new(EventEgg.collection(Config, function(currency)
				return Rules.isPaid(Config, currency)
			end))
			t.expect(collection.byId.caped_crow.paid == true, "the Static Pack sells Static")
			t.expect(not collection.byId.spice_mouse.paid, "Spice is never sold")
			t.expect(not collection.byId[Config.collection.collectibles[1].id].paid, "Breeze pets")
			for _, item in EventEgg.collection(Config).collectibles do
				t.expect(item.paid == nil, "without paid() nothing is flagged")
			end
			local inventory = Inventory.new({ collection = collection, capacity = 9, slots = 1 })
			local saves = { a = {}, b = {} }
			local trades = Trades.new({
				inventory = inventory,
				paidTradingAllowed = function(player)
					return player == "a" -- b's PolicyService info disallows paid item trading
				end,
				getData = function(player)
					return saves[player]
				end,
			})
			local crow, mouse =
				inventory:add(saves.a, "caped_crow"), inventory:add(saves.a, "spice_mouse")
			local trade = trades.open("a", "b")
			t.expect(not trades.offer(trade, "a", { crow }), "a paid critter never reaches b")
			t.expect(trades.offer(trade, "a", { mouse }), "an earned critter trades freely")
			local server =
				require("@lune/fs").readFile("templates/simulator/src/server/init.server.luau")
			t.expect(string.find(server, "paidTradingAllowed = tradingAllowed", 1, true), "wired")
		end
	)
	t.test("a place event's egg with no critters yet never breaks the catalog (#1017)", function()
		local config = table.clone(Config) :: any
		config.events = { { id = "x", place = "x", egg = { name = "Unfinished" } } }
		t.expect(#EventEgg.collection(config).collectibles == #Config.collection.collectibles + 5)
	end)
	t.test("the hub's balance bar leaves out a place event's currency (#1017)", function()
		local client =
			require("@lune/fs").readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(client, "placeCurrency[event.currency] = event.place ~= nil", 1, true))
		t.expect(string.find(client, "if placeCurrency[currency] then\n\t\tcontinue", 1, true))
	end)
	t.test("every event critter, Tempest and Dune, has its own code-built look (#1017)", function()
		local fs = require("@lune/fs")
		local serde = require("@lune/serde")
		for _, event in Rules.events(Config) do
			for _, critter in event.egg.critters do
				local path = `games/kite-rush/assets/PetMeshes/{critter.id}.model.json`
				t.expect(fs.isFile(path), `{critter.id} has no look`)
				local model = serde.decode("json", fs.readFile(path))
				t.expect(model.className == "Model" and #model.children >= 5, critter.id)
				for _, part in model.children do
					t.expect(part.properties.Anchored and not part.properties.CanCollide, part.name)
				end
			end
		end
	end)
end
