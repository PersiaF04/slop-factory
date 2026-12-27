-- The Desert Chosen's questline in the dune place (#1017): progress resyncs, a claim pays once.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local DuneQuests = require("../templates/simulator/src/server/DuneQuests")
local Economy = require("../packages/framework/src/Economy")
local EventQuests = require("../templates/simulator/src/shared/EventQuests")
local Rules = require("../templates/simulator/src/shared/Rules")

local function rig()
	local r = { synced = 0, handlers = {}, data = Rules.defaults(Config) }
	r.economy = Economy.new(Config.currencies)
	r.who = roblox.Instance.new("Player")
	r.quests = DuneQuests.start({
		config = Rules.eventView(Config, "dune"),
		rules = Rules,
		eventQuests = EventQuests,
		economy = r.economy,
		remote = function(name, _schema, handler)
			r.handlers[name] = handler
		end,
		event = function()
			return {
				FireClient = function()
					r.synced += 1
				end,
			}
		end,
		income = function()
			return 3
		end,
		now = function()
			return 1000
		end,
	})
	return r
end

return function(t)
	t.test("the five dune steps track their kinds and claim once", function()
		local r = rig()
		r.quests.progress(r.who, r.data, "thermals", 2)
		r.quests.progress(r.who, r.data, "beacons", 2) -- a Tempest kind: no dune step moves
		t.expect(r.synced == 1, "only real moves resync")
		r.handlers.ClaimEventQuest(r.who, r.data, "sand_shoes")
		t.expect(r.economy:balance(r.data, "Spice") == 0, "2 of 3: not yet")
		r.quests.progress(r.who, r.data, "thermals", 1)
		r.handlers.ClaimEventQuest(r.who, r.data, "sand_shoes")
		r.handlers.ClaimEventQuest(r.who, r.data, "sand_shoes")
		t.expect(r.economy:balance(r.data, "Spice") == 500, "500 Spice, once")
	end)
	t.test("rewards: income minutes, a hatch, the title, the hat and the boost", function()
		local r = rig()
		for kind, n in { sandGlide = 1000, mesaChests = 3, earnEvent = 5000, wurmHits = 5 } do
			r.quests.progress(r.who, r.data, kind, n)
		end
		for _, id in { "no_floor", "mesa_raider", "hoarder", "whisperer" } do
			r.handlers.ClaimEventQuest(r.who, r.data, id)
		end
		t.expect(r.economy:balance(r.data, "Spice") == 1500 + 2000 + 5000)
		t.expect(r.economy:balance(r.data, "Breeze") == 3 * 60 * 5, "5 min of own income")
		t.expect(
			r.data.eventHatches_dune == 1 and r.data.eventHatches == nil,
			"a Dune hatch, banked"
		)
		t.expect(
			r.data.eventTitle == "Dune Drifter"
				and r.who:GetAttribute("EventTitle") == "Dune Drifter"
		)
		t.expect(
			r.data.eventHat == "desert_mask" and r.who:GetAttribute("EventHat") == "desert_mask"
		)
		t.expect(r.data.questBoosts.breeze == 1000 + 30 * 60, "30 min of x2 Breeze")
	end)
end
