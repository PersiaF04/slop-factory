-- Index milestones (#888): different critters held unlock +Breeze (the `index` multiplier
-- source) and extra equip slots; reached milestones stack, duplicates don't count.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rules = require("../templates/simulator/src/shared/Rules")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

-- A save holding the first `n` different critters, each twice.
local function holding(n: number): any
	local inventory = {}
	for i = 1, n do
		local id = config.collection.collectibles[i].id
		inventory[`a{i}`], inventory[`b{i}`] = { id = id }, { id = id }
	end
	return { inventory = inventory, rebirths = 0, upgrade = 0 }
end

return function(t)
	t.test("kite-rush: 25 adds +10% Breeze, 50 a slot, 100 both", function()
		local at = {}
		for _, milestone in config.index.milestones do
			table.insert(at, milestone.at)
		end
		t.expect(table.concat(at, ",") == "25,50,100", table.concat(at, ","))
	end)

	t.test("milestones count different critters and stack", function()
		t.expect(Rules.indexCount(holding(24)) == 24, "copies count once")
		local below, at25, at50 = holding(24), holding(25), holding(50)
		t.expect(Rules.indexBuff(config, below).breeze == 0, "nothing under 25")
		t.expect(
			Rules.indexBuff(config, at25).breeze == 0.1 and Rules.indexBuff(config, at25).slots == 0
		)
		t.expect(
			Rules.indexBuff(config, at50).slots == 1 and Rules.indexBuff(config, at50).breeze == 0.1
		)
		t.expect(
			Rules.indexNext(config, below).at == 25 and Rules.indexNext(config, at50).at == 100
		)
	end)

	t.test("the buff reaches training and the equip slots", function()
		local base = Multipliers.total(Rules.stack(config, holding(24), {}, 0))
		local boosted = Multipliers.total(Rules.stack(config, holding(25), {}, 0))
		t.expect(math.abs(boosted / base - 1.1) < 1e-9, `x{boosted / base}`)
		local slots = config.inventory.slots
		t.expect(Rules.equipSlots(config, 0, 0, holding(50)) == slots + 1, "+1 slot at 50")
		t.expect(Rules.equipSlots(config, 0, 0) == slots, "no save, no index slots")
		local plain = table.clone(config)
		plain.index = nil
		t.expect(Rules.indexBuff(plain, holding(50)).slots == 0, "no block, no buffs")
	end)
end
