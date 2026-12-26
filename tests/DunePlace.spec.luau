-- The dune place (#1017): the world builds, a join mirrors the save to leaderstats and the kite
-- client's attributes, training pays flat Spice on the cooldown, and the way home teleports.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local Dune = require("../templates/simulator/src/server/Dune")
local EventKites = require("../templates/simulator/src/shared/EventKites")
local Rules = require("../templates/simulator/src/shared/Rules")

local function signal()
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
		end,
		fire = function(...)
			for _, fn in fns do
				fn(...)
			end
		end,
	}
end

local function rig()
	local game = roblox.Instance.new("DataModel")
	local data = Rules.defaults(Config)
	data.upgrade, data.eventKite, data.eventKites = 7, "frisbee", { frisbee = true }
	local r = { handlers = {}, teleports = {}, earned = 0, now = 100, data = data }
	r.players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
	function r.players.GetPlayers(self)
		return self.list
	end
	r.economy = require("../packages/framework/src/Economy").new(Config.currencies)
	r.workspace = game:GetService("Workspace")
	r.dune = Dune.start({
		config = Rules.eventView(Config, "dune"),
		rules = Rules,
		rbx = roblox,
		workspace = r.workspace,
		lighting = game:GetService("Lighting"),
		players = r.players,
		saves = {
			load = function()
				return data
			end,
			release = function() end,
		},
		economy = r.economy,
		eventKites = EventKites,
		remote = function(name, _schema, handler)
			r.handlers[name] = handler
		end,
		teleport = function(placeId, who)
			table.insert(r.teleports, { placeId = placeId, player = who })
		end,
		clock = function()
			return r.now
		end,
		earned = function(_player, _data, amount)
			r.earned += amount
		end,
	})
	r.who = roblox.Instance.new("Model")
	table.insert(r.players.list, r.who)
	r.players.PlayerAdded.fire(r.who)
	return r
end

return function(t)
	t.test("the Dune-Cloud builds and a join mirrors the save", function()
		local r = rig()
		t.expect(r.workspace:FindFirstChild("DuneCloud") ~= nil)
		local stats = r.who:FindFirstChild("leaderstats")
		t.expect(stats and stats:FindFirstChild("Spice") and stats:FindFirstChild("Breeze"))
		t.expect(
			r.who:GetAttribute("Upgrade") == 7 and r.who:GetAttribute("EventKite") == "frisbee"
		)
		t.expect(r.who:GetAttribute("EventKites") == "frisbee", "a Tempest kite flies here too")
	end)
	t.test("training pays flat Spice, once per train cooldown", function()
		local r = rig()
		r.handlers.DuneTrain(r.who, r.data)
		r.handlers.DuneTrain(r.who, r.data) -- the same instant: refused
		t.expect(r.economy:balance(r.data, "Spice") == 1 and r.earned == 1)
		r.now += Config.train.cooldown
		r.handlers.DuneTrain(r.who, r.data)
		t.expect(r.economy:balance(r.data, "Spice") == 2, "never Breeze-scaled")
		t.expect(r.economy:balance(r.data, "Breeze") == 0)
	end)
	t.test("Back to Kite Rush teleports to the live place", function()
		local r = rig()
		r.handlers.DuneBack(r.who, r.data)
		t.expect(#r.teleports == 1 and r.teleports[1].placeId == Config.publish.livePlaceId)
	end)
end
