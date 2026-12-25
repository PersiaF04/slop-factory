local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Rules = require("../templates/collector/src/shared/Rules")
local View = require("../templates/collector/src/shared/View")
local Visits = require("../packages/framework/src/Visits")

local collection = Collectibles.new(Config.collection)

return function(t)
	t.test("belt rows: live offers only, cheapest first, priced against cash", function()
		local offers = {
			o1 = { id = "bagelphant", expires = 10 },
			o2 = { id = "wobblesock", expires = 10 },
			o3 = { id = "moon_muffin", expires = 5 },
		}
		local rows = View.belt(collection, offers, 6, 100)
		t.expect(#rows == 2 and rows[1].uid == "o2" and rows[1].canBuy, "o3 expired")
		t.expect(rows[1].text == "Sir Wobblesock (Common)  $50" and not rows[2].canBuy)
	end)

	t.test("inventory rows list placed characters first", function()
		local rows = View.inventory(collection, {
			i1 = { id = "wobblesock", equipped = false },
			i2 = { id = "bagelphant", equipped = true },
			i3 = { id = "pickle_pharaoh", equipped = false },
		})
		t.expect(rows[1].uid == "i2" and rows[1].placed and rows[2].uid == "i3")
	end)

	t.test("bases sit in a row and only someone else's base offers grabs", function()
		local x, z = Rules.baseCenter(2)
		t.expect(x == 70 and z == 60)
		local base = {
			plot = 2,
			placed = { i1 = "bagelphant", i2 = "toastronaut" },
			carried = { i2 = true },
		}
		local bases = { ["1"] = { plot = 1 }, ["2"] = base }
		t.expect(
			View.baseAt(bases, "1", 75, 50, 30) == "2"
				and View.baseAt(bases, "2", 75, 50, 30) == nil
		)
		t.expect(View.baseAt(bases, "1", 0, 60, 30) == nil, "standing in your own base")
		local rows = View.grabbable(collection, base)
		t.expect(#rows == 1 and rows[1].text == "Grab Bagelphant (Rare)", "i2 is being carried")
		base.locked = true
		t.expect(#View.grabbable(collection, base) == 0, "locked")
	end)

	t.test("tag aims at players in reach, nearest first", function()
		local others = {
			{ userId = 1, offset = { 6, 0, 0 } },
			{ userId = 2, offset = { 0, 3, 4 } },
			{ userId = 3, offset = { 8, 1, 0 } },
		}
		local ids = View.inReach(others, Config.steal.tagRange)
		t.expect(#ids == 2 and ids[1] == 2 and ids[2] == 1, "3 is just out of reach")
	end)

	t.test("trade panel: stored characters to offer, their offer and confirm status", function()
		local items = {
			i1 = { id = "bagelphant", equipped = true },
			i2 = { id = "wobblesock", equipped = false },
			i3 = { id = "toastronaut", equipped = false },
		}
		local state = { mine = { "i2" }, theirs = { "moon_muffin" }, confirmed = { false, true } }
		local panel = View.trade(collection, items, state)
		t.expect(
			#panel.mine == 2 and panel.mine[1].text == "[x] Sir Wobblesock (Common)",
			"i1 placed"
		)
		t.expect(panel.mine[1].offered and not panel.mine[2].offered)
		t.expect(
			panel.theirs == "Moon Muffin Supreme (Legendary)" and panel.status == "They confirmed"
		)
		state.confirmed = { true, false }
		t.expect(View.trade(collection, items, state).status == "Waiting for them")
		local offer = View.toggle({ "i2" }, "i3")
		t.expect(
			#offer == 2 and #View.toggle(offer, "i2") == 1 and View.toggle(offer, "i2")[1] == "i3"
		)
	end)

	t.test("the rebirth button shows the next rebirth's cost", function()
		t.expect(View.rebirth(45000, "Cash") == "Rebirth (45000 Cash)")
	end)

	t.test("goal lines: the next buy's wait, then the rebirth and the index", function()
		local goals = {
			next = { name = "Bagelphant", cost = 900, seconds = 150 },
			rebirth = { cost = 30000 },
			found = 2,
			total = 5,
		}
		local short, long = View.goals(goals, "Cash")
		t.expect(
			short == "Next: Bagelphant (3 min)" and long == "Rebirth: 30000 Cash · Index 2/5 (40%)"
		)
		goals.next.seconds, goals.rebirth.seconds = 0, 45
		short, long = View.goals(goals, "Cash")
		t.expect(short == "Next: Bagelphant (ready)" and string.find(long, "Rebirth: 45s", 1, true))
		goals.next = nil
		t.expect(View.goals(goals, "Cash") == "Base maxed: rebirth")
	end)

	t.test("the away note names what the base earned", function()
		t.expect(View.away(900, "Cash") == "While you were away your base earned 900 Cash")
	end)

	t.test("feedback kinds: rare characters wow, losing one wobbles", function()
		t.expect(View.fx(collection, "Buy", "wobblesock") == "reward")
		t.expect(View.fx(collection, "Deliver", "moon_muffin") == "wow")
		t.expect(View.fx(collection, "Steal", "moon_muffin") == "fail")
		t.expect(View.fx(collection, "Grab", "toastronaut") == "tap")
		t.expect(View.fx(collection, "Tag") == "reward" and View.fx(collection, "Tagged") == "fail")
		t.expect(View.fx(collection, "Rebirth") == "wow")
	end)

	t.test("every visit setting has a label", function()
		for _, setting in Visits.SETTINGS do
			t.expect(type(View.VISIT.setting[setting]) == "string", setting)
		end
	end)

	-- The server's Visits uses Rules.visitSetting: the host's choice, then the spec, then friends.
	t.test("the host's visit setting decides who may come and look", function()
		local saves = { host = {}, stranger = {}, friend = {} }
		local visits = Visits.new({
			settingOf = function(host)
				return Rules.visitSetting(Config, saves[host]) :: any
			end,
			isFriends = function(a, b)
				return a == "friend" and b == "host"
			end,
			spawnOf = function()
				return "base"
			end,
		})
		local default = (Config.social and Config.social.visits) or "friends"
		t.expect(Rules.visitSetting(Config, saves.host) == default)
		saves.host.visits = "friends"
		t.expect(
			visits.request("friend", "host") == "base" and not visits.request("stranger", "host")
		)
		saves.host.visits = "nobody"
		t.expect(not visits.request("friend", "host"), "closed to everyone")
		saves.host.visits = "everyone"
		t.expect(
			visits.request("stranger", "host") == "base" and not visits.request("host", "host")
		)
	end)

	t.test("goal rail: the next buy and the rebirth fill with the Cash in hand", function()
		local goals = {
			next = { name = "Bagelphant", cost = 900, seconds = 150 },
			rebirth = { cost = 30000, seconds = 600 },
			found = 2,
			total = 5,
			cash = 450,
		}
		local rail = View.rail(goals, "Cash")
		t.expect(rail[1].id == "next:Bagelphant" and rail[1].progress == 0.5)
		t.expect(rail[2].id == "rebirth:30000" and rail[2].progress == 0.015)
		t.expect(rail[1].text == "Next: Bagelphant (3 min)")
		goals.next = nil
		rail = View.rail(goals, "Cash")
		t.expect(rail[1].id == "rebirth:30000" and rail[2].id == "index:2", "base maxed")
		t.expect(rail[2].progress == 0.4)
	end)
end
