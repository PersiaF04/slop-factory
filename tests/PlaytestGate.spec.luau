local Collectibles = require("../packages/framework/src/Collectibles")
local Economy = require("../packages/framework/src/Economy")
local Inventory = require("../packages/framework/src/Inventory")
local Multipliers = require("../packages/framework/src/Multipliers")
local Odds = require("../packages/framework/src/Odds")
local Playtest = require("../packages/framework/src/Playtest")

-- Templates with a new-player bot in tests/playtest. A template still below the bar is listed
-- in PENDING with its #295 lift part; the list only shrinks: a listed template that now passes
-- fails this spec until it is removed.
local BOTS = { "simulator" }
local PENDING = {}

local function bot(template: string)
	local config = require(`../templates/{template}/src/shared/Config`)
	local collection = Collectibles.new(config.collection)
	local seed = 295 -- fixed seed (an LCG): the playtest is deterministic
	return require(`./playtest/{template}`).new(config, {
		economy = Economy.new(config.currencies),
		inventory = Inventory.new({
			collection = collection,
			capacity = config.inventory.capacity,
			slots = config.inventory.slots,
		}),
		roll = function()
			return Odds.roll(collection, 1, function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end)
		end,
		total = Multipliers.total,
	}),
		config
end

return function(t)
	for _, template in BOTS do
		t.test(`{template}: a new player meets the bar, or it is pending its lift`, function()
			local player, config = bot(template)
			local failures = Playtest.check(Playtest.run(player, 600, config.train.cooldown))
			local verdict = if #failures == 0 then "pass" else table.concat(failures, "; ")
			print(`playtest {template}: {verdict}`)
			if PENDING[template] then
				t.expect(#failures > 0, `{template} passes now: remove it from PENDING`)
			else
				t.expect(#failures == 0, `{template}: {verdict}`)
			end
		end)
	end

	t.test(
		"the simulator bot trains, upgrades, hatches and equips through the real rules",
		function()
			local player = bot("simulator")
			local events = player:step(0.2)
			t.expect(events[1] == "reward" and player.data.currencies.Breeze == 1, "one tap")
			t.expect(math.abs(player:goals().next - 24 / 5) < 1e-9, "first upgrade in 4.8 s at 5/s")
			player.data.currencies.Breeze = 524
			player:step(0.4)
			local uid = next(player.data.inventory)
			t.expect(player.data.upgrade == 1, "bought the upgrade first")
			t.expect(uid and player.data.inventory[uid].equipped, "then hatched and equipped")
			t.expect(player:goals().long == "Windy Cliffs")
		end
	)
end
