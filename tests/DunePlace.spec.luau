-- The dune place (#1017): the world builds, a join mirrors the save to leaderstats and the kite
-- client's attributes, training pays flat Spice on the cooldown, and the way home teleports.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local Collectibles = require("../packages/framework/src/Collectibles")
local Dune = require("../templates/simulator/src/server/Dune")
local EventEgg = require("../templates/simulator/src/shared/EventEgg")
local Inventory = require("../packages/framework/src/Inventory")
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
	r.prompts, r.synced = {}, {}
	-- @lune/roblox's ProximityPrompt has no Triggered signal; the spec fakes just that class.
	local rbx = table.clone(roblox)
	rbx.Instance = {
		new = function(class)
			if class == "ProximityPrompt" then
				local prompt = { Triggered = signal() }
				table.insert(r.prompts, prompt)
				return prompt
			end
			return roblox.Instance.new(class)
		end,
	}
	r.workspace = game:GetService("Workspace")
	r.dune = Dune.start({
		config = Rules.eventView(Config, "dune"),
		rules = Rules,
		rbx = rbx,
		workspace = r.workspace,
		lighting = game:GetService("Lighting"),
		players = r.players,
		saves = {
			load = function()
				return data
			end,
			get = function()
				return data
			end,
			release = function() end,
		},
		economy = r.economy,
		eventKites = EventKites,
		remote = function(name, _schema, handler)
			r.handlers[name] = handler
		end,
		event = function(name)
			return {
				FireClient = function(_, _who, kind, amount)
					if name == "DuneSync" then
						table.insert(r.synced, `{kind}:{amount}`)
					end
				end,
			}
		end,
		teleport = function(placeId, who)
			table.insert(r.teleports, { placeId = placeId, player = who })
		end,
		clock = function()
			return r.now
		end,
		serverNow = function()
			return r.now
		end,
		placeId = Config.publish.devPlaceId,
		wurmPath = require("../templates/simulator/src/shared/WurmPath"),
		income = function()
			return 2 -- Breeze a second
		end,
		spawn = function(fn)
			fn()
		end,
		eventQuests = require("../templates/simulator/src/shared/EventQuests"),
		critterEgg = require("../templates/simulator/src/server/CritterEgg"),
		eventEgg = EventEgg,
		inventory = Inventory.new({
			collection = Collectibles.new(EventEgg.collection(Config)),
			capacity = 50,
			slots = 3,
		}),
		random = function()
			return 0.999 -- the rarest roll: a Baby Mega-Wurm
		end,
		restricted = function()
			return false
		end,
	})
	r.who = roblox.Instance.new("Player")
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
		t.expect(r.economy:balance(r.data, "Spice") == 1)
		t.expect(r.data.eventQuests.progress.hoarder == 1, "earned Spice moves Spice Hoarder")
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
	t.test("a mesa chest's prompt pays once a visit; a thermal glide pays once a gap", function()
		local r = rig()
		t.expect(#r.prompts == 5 and r.prompts[2].ActionText == Rules.DUNE_TEXT.open)
		r.prompts[1].Triggered.fire(r.who) -- the Desert Chosen opens the questline card
		t.expect(r.prompts[1].ObjectText == Rules.DUNE_TEXT.npc and r.synced[1] == "quests:0")
		table.remove(r.synced, 1)
		r.prompts[2].Triggered.fire(r.who)
		r.prompts[2].Triggered.fire(r.who)
		t.expect(r.economy:balance(r.data, "Spice") == 250 and r.synced[1] == "chest:250")
		local th = require("../templates/simulator/src/server/DuneWorld").THERMALS[1]
		local inside = { X = th[1] + 3, Y = th[3] - 20, Z = th[2] }
		t.expect(not r.dune.loot.ride(r.who, r.data, inside, false, 0), "walking at its foot")
		t.expect(r.dune.loot.ride(r.who, r.data, inside, true, 0), "gliding in it")
		t.expect(not r.dune.loot.ride(r.who, r.data, inside, true, 7), "the same column, 7 s on")
		t.expect(r.dune.loot.ride(r.who, r.data, inside, true, 8), "8 s on")
		local above = { X = th[1], Y = th[3] + 13, Z = th[2] }
		t.expect(not r.dune.loot.ride(r.who, r.data, above, true, 99), "over its top")
		t.expect(r.economy:balance(r.data, "Spice") == 350 and r.synced[2] == "thermal:50")
	end)
	t.test("a glide through a head ring hits the Wurm; its end pays Spice and income", function()
		local r = rig()
		local WurmPath = require("../templates/simulator/src/shared/WurmPath")
		local wurm = Config.events[1].wurm
		r.now = wurm.every * 50 + wurm.warn + 0.5 -- just after it surfaces
		r.dune.poll()
		t.expect(r.dune.wurm.live() and r.dune.wurm.state(r.now).hp == 28, "20 + 8 for one")
		local seed = math.floor(r.now) // wurm.every
		local ring = WurmPath.ring(seed, r.now, 2)
		r.dune.rings(r.who, { X = ring.X + 3, Y = ring.Y, Z = ring.Z }, false, r.now)
		t.expect(r.dune.wurm.state(r.now).hp == 28, "standing, not gliding")
		r.dune.rings(r.who, { X = ring.X + 3, Y = ring.Y, Z = ring.Z }, true, r.now)
		t.expect(r.dune.wurm.state(r.now).hp == 27, "gliding 3 studs from its centre")
		r.now += wurm.length
		r.dune.poll() -- time runs out: it burrows, the hitter gets half
		t.expect(r.economy:balance(r.data, "Spice") == 1300, `{r.economy:balance(r.data, "Spice")}`)
		t.expect(r.economy:balance(r.data, "Breeze") == 2 * 60 * 5, "5 min of own income")
		t.expect(r.synced[#r.synced] == "burrowed:1300")
	end)
	t.test("the Dune Egg hatches for Spice and the dune kites sell for Spice, here", function()
		local r = rig()
		r.data.nextUid = 1
		r.data.currencies.Spice = 1499
		t.expect(#r.handlers.HatchEventEgg(r.who, r.data, false) == 0, "1,499 Spice: short")
		r.data.currencies.Spice = 1500
		local got = r.handlers.HatchEventEgg(r.who, r.data, false)
		t.expect(got[1] == "baby_wurm" and r.data.currencies.Spice == 0, table.concat(got, ","))
		t.expect(r.synced[#r.synced] == "hatch:Baby Mega-Wurm")
		r.data.currencies.Spice = 5000
		r.handlers.BuyEventKite(r.who, r.data, "frisbee") -- a Tempest kite: not sold here
		r.handlers.BuyEventKite(r.who, r.data, "thopter")
		t.expect(
			r.who:GetAttribute("EventKites") == "thopter,frisbee",
			"owned: thopter (+ frisbee)"
		)
		r.handlers.EquipEventKite(r.who, r.data, "thopter")
		t.expect(r.who:GetAttribute("EventKite") == "thopter" and r.data.currencies.Spice == 0)
	end)
end
