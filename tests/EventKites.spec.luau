-- Event kites on the server (#981): buy while the event runs, equip owned, the bonus group.
local Config = require("../games/kite-rush/Config")
local Economy = require("../packages/framework/src/Economy")
local EventKites = require("../templates/simulator/src/shared/EventKites")
local fs = require("@lune/fs")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rules = require("../templates/simulator/src/shared/Rules")

local function setup()
	local data = Rules.defaults(Config)
	data.currencies.Static, data.currencies.Breeze = 25000, 1e9
	return Economy.new(Config.currencies), data
end

return function(t)
	t.test("the spec lists frisbee, hammer and cloak by id", function()
		local ids = {}
		for _, kite in EventKites.list(Config) do
			table.insert(ids, kite.id)
			t.expect(kite.cost > 0 and kite.bonus >= 1 and kite.perk, kite.id)
		end
		t.expect(table.concat(ids, ",") == "frisbee,hammer,cloak", table.concat(ids, ","))
	end)

	t.test("buying spends Static only during the event, once, all or nothing", function()
		local economy, data = setup()
		t.expect(data.eventKites == nil, "a fresh save has no event kites (lazy init)")
		t.expect(not EventKites.buy(Config, economy, "p", data, "hammer", false), "off")
		t.expect(data.currencies.Static == 25000 and data.eventKites == nil, "nothing spent")
		t.expect(EventKites.buy(Config, economy, "p", data, "hammer", true), "bought")
		t.expect(data.currencies.Static == 5000 and data.eventKites.hammer == true, "20K")
		t.expect(not EventKites.buy(Config, economy, "p", data, "hammer", true), "owned")
		t.expect(not EventKites.buy(Config, economy, "p", data, "cloak", true), "short")
		t.expect(not EventKites.buy(Config, economy, "p", data, "cape", true), "unknown")
		t.expect(data.currencies.Static == 5000 and data.currencies.Breeze == 1e9, "unchanged")
		t.expect(EventKites.owned(Config, data) == "hammer", EventKites.owned(Config, data))
	end)

	t.test("equipping picks an owned kite or none, kept after the event", function()
		local economy, data = setup()
		t.expect(not EventKites.equip(Config, data, "frisbee") and data.eventKite == nil, "unowned")
		EventKites.buy(Config, economy, "p", data, "frisbee", true)
		t.expect(EventKites.equip(Config, data, "frisbee") and data.eventKite == "frisbee", "fly")
		t.expect(not EventKites.equip(Config, data, "nope") and data.eventKite == "frisbee", "bad")
		t.expect(EventKites.equip(Config, data, nil) and data.eventKite == nil, "none")
	end)

	t.test("the flown kite's bonus is its own group, multiplying everything", function()
		local economy, data = setup()
		local base = Multipliers.total(Rules.stack(Config, data, { 0.5 }, 1))
		EventKites.buy(Config, economy, "p", data, "hammer", true)
		t.expect(Multipliers.total(Rules.stack(Config, data, { 0.5 }, 1)) == base, "owned only")
		EventKites.equip(Config, data, "hammer")
		local stack = Rules.stack(Config, data, { 0.5 }, 1)
		t.expect(stack.eventKite[1] == 1, "x2 is +1 in its own group")
		t.expect(math.abs(Multipliers.total(stack) - base * 2) < 1e-9, "doubles the total")
		data.eventKites.hammer = nil -- a stale equip without ownership pays nothing
		t.expect(EventKites.bonus(Config, data) == 0, "not owned")
	end)

	t.test("the server wires both remotes and mirrors EventKite", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(string.find(server, 'remote("BuyEventKite"', 1, true), "buy")
		t.expect(string.find(server, 'remote("EquipEventKite", { "string(1,40)?" }', 1, true))
		t.expect(string.find(server, 'SetAttribute("EventKite", data.eventKite)', 1, true))
		t.expect(not string.find(server, "EventKites.buy(Config, economy, player, data, id, true)"))
	end)

	t.test("the Shop lists the event kites (owned ones after it), Buy then Equip", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(client, "itemRow(eventKites, i, HUE.egg", 1, true), "itemRow rows")
		t.expect(string.find(client, "remotes.BuyEventKite:FireServer(kite.id)", 1, true), "buy")
		t.expect(string.find(client, "EquipEventKite:FireServer(if flying then nil", 1, true))
		t.expect(string.find(client, "EventKites.shown(Config, owned, on)", 1, true), "shown rows")
		t.expect(string.find(client, "eventKites.Visible = next(shown) ~= nil", 1, true))
		t.expect(string.find(client, "row.item.row.Visible = shown[id] == true", 1, true))
		t.expect(string.find(client, "price(row.item, row.kite.cost", 1, true), "price helper")
		t.expect(string.find(client, "MinTextSize = 14", 1, true), "phone-legible rows")
		local text = Rules.TEMPEST_TEXT
		t.expect(
			text.equip and text.flying and string.format(text.kite, "Hammer", 2) == "Hammer ×2"
		)
	end)

	t.test("the Shop shows every kite during the event and only owned ones after", function()
		local config = { event = { kites = { { id = "frisbee" }, { id = "hammer" } } } }
		local during = EventKites.shown(config, {}, true)
		t.expect(during.frisbee and during.hammer, "all rows while the event runs")
		local after = EventKites.shown(config, { "hammer" }, false)
		t.expect(after.hammer and not after.frisbee, "after: the owned hammer only")
		t.expect(next(EventKites.shown(config, { "" }, false)) == nil, "owning none: no section")
		t.expect(next(EventKites.shown({}, {}, true)) == nil, "no event kites: nothing")
	end)

	t.test(
		"dune kites are kept: they fly and pay everywhere, sold only in their view (#1017)",
		function()
			local economy, data = setup()
			local dune = Rules.eventView(Config, "dune")
			data.currencies.Spice = 6000
			t.expect(
				not EventKites.buy(Config, economy, nil, data, "thopter", true),
				"not the hub's"
			)
			t.expect(EventKites.buy(dune, economy, nil, data, "thopter", true), "the dune place's")
			t.expect(
				not EventKites.buy(dune, economy, nil, data, "frisbee", true),
				"not the dune's"
			)
			t.expect(EventKites.equip(Config, data, "thopter"), "fly it back in the hub")
			t.expect(EventKites.bonus(Config, data) == 0.5 and EventKites.bonus(dune, data) == 0.5)
			data.currencies.Static = 5000
			t.expect(EventKites.buy(Config, economy, nil, data, "frisbee", true))
			t.expect(EventKites.equip(dune, data, "frisbee"), "a Tempest kite flies in the dune")
			t.expect(
				EventKites.owned(dune, data) == "thopter,frisbee",
				EventKites.owned(dune, data)
			)
		end
	)
	t.test(
		"the hub's rows: dune kites only once owned, during the Tempest or after (#1017)",
		function()
			local during = EventKites.shown(Config, {}, true)
			t.expect(
				during.frisbee and not during.thopter,
				"the Tempest's kites for sale, not the dune's"
			)
			local owner = EventKites.shown(Config, { "thopter" }, false)
			t.expect(owner.thopter and not owner.frisbee, "an owned Thopter-Wing keeps its row")
			local client = fs.readFile("templates/simulator/src/client/init.client.luau")
			t.expect(
				string.find(client, "for i, kite in EventKites.all(Config) do", 1, true),
				"all rows"
			)
		end
	)
end
