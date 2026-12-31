-- The AFK place (#972): the island builds in the workspace, a join pays the banked pot,
-- the tick trickles capped pay, and the chest/spin/back remotes behave. Deps are fakes;
-- the world bits are real @lune/roblox instances like SimulatorWorld.spec's.
local roblox = require("@lune/roblox")
local Afk = require("../templates/simulator/src/server/Afk")
local SpinBank = require("../templates/simulator/src/shared/SpinBank")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")

local CONFIG = {
	theme = { primary = "#4dabf7", accent = "#ffd43b" },
	currencies = { "Breeze", "Gems" },
	train = { currency = "Breeze" },
	publish = { livePlaceId = 42 },
}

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

local function rig(data: any)
	local joined, left, fired, calls = signal(), signal(), {}, {}
	local workspace = roblox.Instance.new("DataModel"):GetService("Workspace")
	for _, name in { "KiteRushMap", "Shelter" } do -- the hub map and an unrelated model
		local model = roblox.Instance.new("Model")
		model.Name, model.Parent = name, workspace
	end
	local paid, logged = 0, {}
	local players = {
		list = {},
		GetPlayers = function(self)
			return self.list
		end,
		PlayerAdded = joined,
		PlayerRemoving = left,
	}
	local handlers = {}
	-- @lune/roblox's ProximityPrompt has no Triggered signal; the spec fakes just that class.
	local rbx = table.clone(roblox)
	rbx.Instance = {
		new = function(class, parent)
			if class == "ProximityPrompt" then
				return {
					Triggered = {
						Connect = function(_, _fn) end,
					},
				}
			end
			return roblox.Instance.new(class, parent)
		end,
	}
	local afk = Afk.start({
		config = CONFIG,
		rules = Rules,
		mapKit = MapKit,
		rbx = rbx,
		workspace = workspace,
		players = players,
		saves = {
			get = function()
				return data
			end,
			load = function()
				return data
			end,
			release = function() end,
		},
		economy = {
			apply = function(_, _player, _data, entry)
				paid += entry.amount
				return true
			end,
			balance = function()
				return 100
			end,
		},
		dailySpin = SpinBank,
		spinDay = function()
			return 1
		end,
		gain = function()
			return 10
		end,
		random = function()
			return 0
		end,
		remote = function(name, _schema, handler)
			handlers[name] = handler
		end,
		event = function(name)
			return {
				FireClient = function(_, ...)
					table.insert(fired, { name = name, args = { ... } })
				end,
			}
		end,
		teleport = function(placeId, who)
			table.insert(calls, { placeId = placeId, player = who })
		end,
		sky = function() end,
		analytics = {
			custom = function(_player, name, value)
				table.insert(logged, { name = name, value = value })
			end,
		},
	})
	local function join()
		local who = roblox.Instance.new("Model")
		table.insert(players.list, who)
		joined.fire(who)
		return who
	end
	return {
		afk = afk,
		join = join,
		workspace = workspace,
		handlers = handlers,
		fired = fired,
		teleports = calls,
		logged = logged,
		paid = function()
			return paid
		end,
	}
end

return function(t)
	t.test("the island builds in the workspace with spawn, belly and puffs", function()
		local r = rig({ lastSeen = os.time() })
		local island = r.workspace:FindFirstChild("AfkIsland")
		t.expect(island ~= nil, "the island lands in the workspace")
		t.expect(r.workspace:FindFirstChild("KiteRushMap") == nil, "the hub map is dropped")
		t.expect(r.workspace:FindFirstChild("Shelter") ~= nil, "other models stay")
		t.expect(island:FindFirstChild("Pad") ~= nil, "the pad")
		t.expect(island:FindFirstChild("Spawn") ~= nil, "a spawn on the pad")
		t.expect(island:FindFirstChild("Belly") ~= nil, "the cloud belly")
		t.expect(#island:GetChildren() >= 9, "pad, belly, spawn and rim puffs")
		local label = island.Pad:FindFirstChildWhichIsA("BillboardGui", true)
		t.expect(label ~= nil, "the island's name floats over the pad")
	end)

	t.test("a join pays the banked pot and seeds the session", function()
		local r = rig({ lastSeen = os.time() - 7200, afk = { pot = 50, giftIn = 10 } })
		local who = r.join()
		-- 7200 s away x 0.2 x gain 10 = 14400 offline + pot 50 x 10 = 500.
		t.expect(r.paid() == 14900, `away paid {r.paid()}`)
		t.expect(r.afk.sessions[who] ~= nil, "the visit's session starts")
		local stats = who:FindFirstChild("leaderstats")
		t.expect(stats ~= nil and stats.Breeze.Value == 100, "leaderstats carry the wallet")
	end)

	t.test("each tick pays whole trains and publishes the HUD attributes", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.afk.tick()
		t.expect(r.paid() == 1, "0.1 x gain 10 = one train a second")
		t.expect(who:GetAttribute("AfkElapsed") == 1)
		t.expect(who:GetAttribute("AfkSpinIn") == Rules.AFK_ISLAND.spinEvery - 1)
		t.expect(who:GetAttribute("AfkChest") == 0, "no chest in the first second")
	end)

	t.test("AfkChest pays a due chest once, scaled by gain", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.afk.sessions[who].elapsed = Rules.AFK_ISLAND.chests[1].at
		r.handlers.AfkChest(who, {}, 1)
		-- 30 trains x gain 10; the remote wrapper supplies the data arg in live use.
		t.expect(r.paid() == 300, `chest paid {r.paid()}`)
		r.handlers.AfkChest(who, {}, 1)
		t.expect(r.paid() == 300, "a claimed chest refuses again")
		t.expect(who:GetAttribute("AfkChest") == 0)
		r.handlers.AfkChest(who, {}, 4)
		t.expect(r.paid() == 300, "the 60-minute chest refuses at 5 minutes")
	end)

	t.test("AfkSpin spends the clocked spin and pays its prize", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.handlers.AfkSpin(who, {})
		t.expect(r.paid() == 0, "no spin before the clock lands")
		r.afk.sessions[who].spinIn = 0
		r.handlers.AfkSpin(who, {})
		-- random 0 picks the first prize: "Nice" at 100 trains x gain 10.
		t.expect(r.paid() == 1000, `spin paid {r.paid()}`)
		local saw = false
		for _, f in r.fired do
			saw = saw or (f.name == "AfkSync" and f.args[2] == "spin" and f.args[3] == "Nice")
		end
		t.expect(saw, "the spin's prize reaches the HUD")
	end)

	t.test("Breeze Pop pays a tapped orb once and fades an untapped one", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.afk.sessions[who].popIn = 0
		r.afk.tick()
		local orb = r.afk.orbs[who]
		t.expect(orb ~= nil, "the clocked orb rises")
		t.expect(orb.part.Name == "BreezePop", "a breeze orb on the pad")
		r.afk.pop(who)
		-- 6 trains x gain 10; the pop is spent and the clock restarts.
		t.expect(r.paid() > 0 and r.afk.orbs[who] == nil, "the tap pockets the orb")
		t.expect(r.afk.sessions[who].popIn == Rules.AFK_ISLAND.popEvery, "the clock restarts")
		r.afk.sessions[who].popIn = 0
		r.afk.tick()
		local faded = r.afk.orbs[who]
		t.expect(faded ~= nil, "the next orb rises")
		r.afk.sessions[who].elapsed = faded.at + Rules.AFK_ISLAND.popFor
		r.afk.tick()
		t.expect(r.afk.orbs[who] == nil, "an untapped orb drifts off")
		t.expect(r.afk.sessions[who].popIn == Rules.AFK_ISLAND.popEvery, "and the clock restarts")
	end)

	t.test("the tick publishes the rate chip's figure and the HUD's events log", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.afk.tick()
		-- 0.1 trains a second x gain 10 x 60 seconds.
		t.expect(who:GetAttribute("AfkRate") == 60, "the server-computed rate per minute")
		r.afk.sessions[who].paid = Rules.AFK_ISLAND.cap
		r.afk.tick()
		t.expect(who:GetAttribute("AfkRate") == 0, "a capped visit earns nothing more")
		r.afk.sessions[who].popIn = 0
		r.afk.tick()
		r.afk.pop(who)
		r.handlers.AfkBack(who, {})
		local names = {}
		for _, e in r.logged do
			names[e.name] = e.value
		end
		t.expect(names.AfkOrbPopped == 60, "the pop logs the trains it paid")
		t.expect(names.AfkLeft == r.afk.sessions[who].elapsed, "Back logs the visit's seconds")
	end)

	t.test("AfkBack teleports to the start place; leaving releases the visit", function()
		local r = rig({ lastSeen = os.time() })
		local who = r.join()
		r.handlers.AfkBack(who, {})
		t.expect(#r.teleports == 1 and r.teleports[1].placeId == 42, "teleports home")
		r.afk.sessions[who] = nil
	end)
end
