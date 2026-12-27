-- CritterShelf (#1209): the critter inventory tools' pure rules. Equip Best and Release run on
-- the server's save; the client only draws the view and the capacity bar from them.
local CritterShelf = require("../templates/simulator/src/shared/CritterShelf")

local PETS = {
	puff = { id = "puff", rarity = "Common", bonus = 1 },
	gale = { id = "gale", rarity = "Rare", bonus = 3, zone = "cliffs" },
	nova = { id = "nova", rarity = "Legendary", bonus = 3, zone = "cliffs" },
}
local CONFIG = {
	collection = { rarities = { { name = "Common" }, { name = "Rare" }, { name = "Legendary" } } },
	zones = { { id = "meadow" }, { id = "cliffs" } },
	fuse = { forms = { { id = "golden", power = 2 } } },
	enchant = { enchants = { { id = "breeze", bonus = 0.5 } } },
}
local function petOf(_config, id)
	return PETS[id]
end
local function never()
	return false
end
local function save()
	return {
		i1 = { id = "puff", equipped = true },
		i2 = { id = "gale", equipped = false },
		i3 = { id = "nova", equipped = false },
		i4 = { id = "puff", equipped = false, form = "golden", enchant = "breeze" },
		i5 = { id = "gale", equipped = false, locked = true },
	}
end

return function(t)
	t.test("power counts the form and enchant like the server's stack", function()
		local item = save().i4
		t.expect(CritterShelf.power(CONFIG, item, PETS.puff) == 2.5, "golden x2 then +0.5")
		t.expect(CritterShelf.power(CONFIG, { id = "x" }, nil) == 0, "an unknown critter is 0")
		t.expect(CritterShelf.power({}, item, PETS.puff) == 1, "no fuse or enchant spec")
		t.expect(CritterShelf.power(CONFIG, { id = "puff", power = 7 }, PETS.puff) == 7, "own")
	end)

	t.test("equip best picks the strongest, rarer then older on a tie", function()
		local picked = CritterShelf.best(CONFIG, save(), 3, never, petOf)
		t.expect(picked[1] == "i3" and picked[2] == "i2", `rarer first: {picked[1]} {picked[2]}`)
		t.expect(picked[3] == "i5" and #picked == 3, `older gale: {picked[3]}`)
		local held = function(uid)
			return uid == "i3"
		end
		picked = CritterShelf.best(CONFIG, save(), 1, held, petOf)
		t.expect(picked[1] == "i2" and #picked == 1, "an offered critter is skipped")
		t.expect(#CritterShelf.best(CONFIG, save(), 0, never, petOf) == 0, "no slots")
		t.expect(#CritterShelf.best(CONFIG, nil, 3, never, petOf) == 0, "an empty save")
	end)

	t.test("release keeps equipped, locked, offered and unknown uids", function()
		local items = save()
		local held = function(uid)
			return uid == "i3"
		end
		local gone = CritterShelf.releasable(items, { "i1", "i2", "i2", "i3", "i5", "zz", 4 }, held)
		t.expect(#gone == 1 and gone[1] == "i2", `only i2 goes, once: {table.concat(gone, ",")}`)
		local many = table.create(CritterShelf.BATCH + 4, "i2")
		many[CritterShelf.BATCH + 1] = "i4"
		gone = CritterShelf.releasable(items, many, never)
		t.expect(#gone == 1, "nothing past the batch is read")
	end)
end
