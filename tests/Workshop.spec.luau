-- Kite Workshop (#852 lane F): crafting a kite from one owned part per slot, validate, shiny
-- parts, and the v5 save fields.
local fs = require("@lune/fs")
local Config = require("../templates/simulator/src/shared/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local Multipliers = require("../packages/framework/src/Multipliers")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Workshop = require("../templates/simulator/src/shared/Workshop")

local RARITIES = { "Common", "Rare" }

local function spec()
	local parts = {}
	for _, slot in Workshop.SLOTS do
		table.insert(
			parts,
			{ id = `{slot}_a`, name = slot, slot = slot, rarity = "Common", bonus = 0.1 }
		)
	end
	table.insert(
		parts,
		{ id = "sail_b", name = "Storm Sail", slot = "sail", rarity = "Rare", bonus = 0.5 }
	)
	return { dropChance = 0.25, parts = parts }
end

local PICK = { sail = "sail_b", frame = "frame_a", tail = "tail_a", charm = "charm_a" }

return function(t)
	t.test("craft spends one part per slot and saves a kite with the summed bonus", function()
		local data = { parts = { sail_b = 2, frame_a = 1, tail_a = 1, charm_a = 1 } }
		local kite = Workshop.craft(spec(), data, PICK)
		t.expect(kite ~= nil and math.abs(kite.bonus - 0.8) < 1e-9, "0.5 + 3 x 0.1")
		t.expect(kite.parts.sail == "sail_b" and data.kites[1] == kite, "saved")
		t.expect(data.parts.sail_b == 1 and data.parts.frame_a == 0, "one of each spent")
	end)

	t.test("a refused craft names why and spends nothing", function()
		local function refused(pick: any, parts: any): string
			local data = { parts = parts }
			local kite, why = Workshop.craft(spec(), data, pick)
			t.expect(kite == nil and data.kites == nil, "no kite")
			t.expect(parts.sail_b == 1, "the sail is kept")
			return why :: string
		end
		local full = { sail_b = 1, frame_a = 1, tail_a = 1, charm_a = 1 }
		t.expect(refused({ sail = "sail_b" }, full) == "no frame chosen")
		local wrong = table.clone(PICK)
		wrong.charm = "tail_a"
		t.expect(refused(wrong, full) == "tail_a is not a charm")
		t.expect(refused(PICK, { sail_b = 1, frame_a = 1, tail_a = 1 }) == "no charm_a owned")
		t.expect(
			select(2, Workshop.craft(spec(), {}, PICK)) == "no sail_b owned",
			"a save with no parts"
		)
	end)

	t.test(
		"validate names a duplicate id, unknown slot or rarity, a bad bonus and an empty slot",
		function()
			t.expect(#Workshop.validate(spec(), RARITIES) == 0, "the fixture is valid")
			local bad = spec()
			bad.parts[2] = { id = "sail_a", slot = "frame", rarity = "Common", bonus = 1 }
			bad.parts[3].slot = "string"
			bad.parts[4].rarity = "Mythic"
			bad.parts[5].bonus = 0
			bad.dropChance = 2
			local errors = table.concat(Workshop.validate(bad, RARITIES), "; ")
			for _, needle in
				{
					"parts[2].id: duplicate sail_a",
					"parts[3].slot: unknown string",
					"parts[4].rarity: unknown Mythic",
					"parts[5].bonus: needs a positive number",
					"parts: no frame part",
					"dropChance: needs a number above 0",
				}
			do
				t.expect(string.find(errors, needle, 1, true) ~= nil, `{needle} in {errors}`)
			end
		end
	)

	t.test(
		"a v4 save migrates to v5 with no parts or kites, and a craft can then save one",
		function()
			local schema = SaveSchema.new({
				version = 5,
				defaults = Rules.defaults(Config),
				migrations = Rules.migrations,
			})
			local d = schema:load({ _version = 4, currencies = {}, zones = {}, redeemed = {} })
			t.expect(d ~= nil and next(d.parts) == nil and #d.kites == 0, "empty workshop")
			d.parts = { sail_b = 1, frame_a = 1, tail_a = 1, charm_a = 1 }
			t.expect(
				Workshop.craft(spec(), d, PICK) ~= nil and #d.kites == 1,
				"crafted on a v5 save"
			)
		end
	)

	t.test("a Perfect Pull drops a part under the drop chance, weighted by rarity", function()
		local weights = { Common = 3, Rare = 1 } -- four Commons (12) then sail_b (1) of 13
		t.expect(Workshop.drop(spec(), weights, 0.25, 0) == nil, "chance at dropChance: no part")
		t.expect(Workshop.drop(spec(), weights, 0.2, 0).id == "sail_a", "the first part")
		t.expect(Workshop.drop(spec(), weights, 0.2, 11.9 / 13).id == "charm_a", "the last Common")
		t.expect(Workshop.drop(spec(), weights, 0.2, 12.5 / 13).id == "sail_b", "the Rare")
	end)

	t.test("one flown kite's bonus is the gain stack's kite source", function()
		local data = Rules.defaults(Config)
		t.expect(not Workshop.fly(data, 1) and Workshop.flown(data) == 0, "no kite to fly")
		data.kites = { { parts = {}, bonus = 0.5 }, { parts = {}, bonus = 1 } }
		t.expect(Workshop.fly(data, 2) and Workshop.flown(data) == 1, "the second kite")
		t.expect(Workshop.fly(data, 1) and data.kites[2].flown == nil, "one at a time")
		local stack = Rules.stack(Config, data, {}, 0)
		t.expect(stack.kite[1] == 0.5 and Multipliers.total(stack) == 1.5, "x1.5 from the kite")
	end)

	t.test("a shiny: block makes its rarities' drops shiny under its chance", function()
		local s = spec()
		local rare, common = s.parts[5], s.parts[1]
		t.expect(not Workshop.isShiny(s, rare, 0), "no shiny: block, no shiny")
		s.shiny = { chance = 0.1, mult = 2, rarities = { "Rare" } }
		t.expect(Workshop.isShiny(s, rare, 0.05), "a Rare under the chance")
		t.expect(not Workshop.isShiny(s, rare, 0.1), "at the chance: plain")
		t.expect(not Workshop.isShiny(s, common, 0), "a Common never")
		t.expect(#Workshop.validate(s, RARITIES) == 0, "the shiny fixture is valid")
		s.shiny = { chance = 0, mult = 1, rarities = { "Mythic" } }
		local errors = table.concat(Workshop.validate(s, RARITIES), "; ")
		for _, needle in
			{
				"shiny.chance: needs a number above 0",
				"shiny.mult: needs a number above 1",
				"shiny.rarities: unknown Mythic",
			}
		do
			t.expect(string.find(errors, needle, 1, true) ~= nil, `{needle} in {errors}`)
		end
		s.shiny.rarities = {}
		errors = table.concat(Workshop.validate(s, RARITIES), "; ")
		t.expect(string.find(errors, "shiny.rarities: needs at least one", 1, true) ~= nil, errors)
	end)

	t.test("a shiny part crafts apart from its plain twin, its bonus times the mult", function()
		local s = spec()
		s.shiny = { chance = 0.1, mult = 2, rarities = { "Rare" } }
		local shinySail = "sail_b" .. Workshop.SHINY
		local data =
			{ parts = { sail_b = 1, [shinySail] = 1, frame_a = 1, tail_a = 1, charm_a = 1 } }
		local pick = table.clone(PICK)
		pick.sail = shinySail
		local kite = Workshop.craft(s, data, pick)
		t.expect(kite ~= nil and math.abs(kite.bonus - 1.3) < 1e-9, "0.5 x 2 + 3 x 0.1")
		t.expect(kite.parts.sail == shinySail, "the kite names its shiny sail")
		t.expect(
			data.parts[shinySail] == 0 and data.parts.sail_b == 1,
			"the shiny is spent, not the plain"
		)
		local again = { parts = { sail_b = 1, frame_a = 1, tail_a = 1, charm_a = 1 } }
		t.expect(
			select(2, Workshop.craft(s, again, pick)) == `no {shinySail} owned`,
			"a plain is no shiny"
		)
		local plain = table.clone(pick)
		plain.frame = "frame_a" .. Workshop.SHINY
		again.parts[shinySail], again.parts["frame_a" .. Workshop.SHINY] = 1, 1
		t.expect(
			select(2, Workshop.craft(s, again, plain)) == "frame_a has no shiny",
			"a Common has none"
		)
	end)

	t.test(
		"a Perfect Pull and a finished Sky Rings run both drop parts through dropPart",
		function()
			-- WorkshopServer/GustServer (#1756): the drop and the pull moved with the block.
			local server = fs.readFile("templates/simulator/src/server/init.server.luau")
				.. fs.readFile("templates/simulator/src/server/WorkshopServer.luau")
				.. fs.readFile("templates/simulator/src/server/GustServer.luau")
			local function count(pattern: string): number
				return select(2, string.gsub(server, pattern, ""))
			end
			t.expect(count("Workshop%.drop%(") == 1, "one Workshop.drop call, inside dropPart")
			t.expect(count("if pull%.perfect then%s+dropPart%(player, data%)") == 1, "Perfect Pull")
			local ring =
				"inventorySync:FireClient%(player, data%.inventory%)%s+end%s+workshop%.dropPart%("
			t.expect(count(ring) == 1, "the Sky Rings pay drops after its rare critter")
		end
	)

	t.test("Kite Rush's shiny block is valid and the server rolls it on each drop", function()
		local kite = require("../games/kite-rush/Config")
		local rarities = {}
		for _, rarity in kite.collection.rarities do
			table.insert(rarities, rarity.name)
		end
		local errors = Workshop.validate(kite.workshop, rarities)
		t.expect(kite.workshop.shiny ~= nil and #errors == 0, table.concat(errors, "; "))
		local server = fs.readFile("templates/simulator/src/server/WorkshopServer.luau")
		t.expect(
			string.find(server, "Workshop.isShiny(Config.workshop, part, math.random())", 1, true)
				~= nil,
			"a dropped part rolls shiny"
		)
		t.expect(
			string.find(server, "table.insert(ids, part.id .. Workshop.SHINY)", 1, true) ~= nil,
			"CraftKite takes the shiny ids"
		)
	end)

	t.test("the card's best craft takes the top owned part per slot, a shiny at mult", function()
		local s = spec()
		s.shiny = { chance = 0.1, mult = 2, rarities = { "Rare" } }
		local shinySail = "sail_b" .. Workshop.SHINY
		local owned = { sail_a = 3, sail_b = 1, frame_a = 1, tail_a = 1 }
		local pick, bonus, missing = Workshop.best(s, owned)
		t.expect(pick == nil and bonus == 0 and missing == "charm", "names the empty slot")
		owned.charm_a, owned[shinySail], owned["frame_a" .. Workshop.SHINY] = 1, 1, 1
		pick, bonus = Workshop.best(s, owned)
		t.expect(pick ~= nil and pick.sail == shinySail, "the shiny Rare sail beats the plain")
		t.expect(pick.frame == "frame_a", "a Common's shiny mark is no part")
		t.expect(math.abs(bonus - 1.3) < 1e-9, "0.5 x 2 + 3 x 0.1")
		local data = { parts = owned }
		local kite = Workshop.craft(s, data, pick)
		t.expect(kite ~= nil and math.abs(kite.bonus - bonus) < 1e-9, "the server crafts it")
		local rows = Workshop.owned(s, { sail_b = 0, [shinySail] = 2, sail_a = 1 })
		t.expect(#rows == 2 and rows[1].id == "sail_a", "owned only, in spec order")
		t.expect(rows[2].shiny and rows[2].count == 2 and rows[2].part.id == "sail_b", "shiny")
		local text = Rules.WORKSHOP_TEXT
		t.expect(string.format(text.craft, 130) == "Craft best kite +130%", "string table")
		t.expect(string.format(text.need, missing) == "Find a charm part to craft", text.need)
	end)

	t.test("the simulator's Workshop card crafts, flies and opens from the Shop", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			init:find("require(script.WorkshopView).mount(env)", 1, true) ~= nil,
			"init mounts it"
		)
		local client = fs.readFile("templates/simulator/src/client/WorkshopView.luau")
		for _, needle in
			{
				"Workshop.best(Config.workshop, owned)",
				"craftRemote:FireServer(table.unpack(ids))",
				"flyRemote:FireServer(i)",
				'remotes:WaitForChild("WorkshopSync")',
				'Panels.toggle(roots, "workshop")',
			}
		do
			t.expect(string.find(client, needle, 1, true) ~= nil, needle)
		end
	end)
end
