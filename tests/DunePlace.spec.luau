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

local function rig(prep: ((any) -> ())?)
	local game = roblox.Instance.new("DataModel")
	local data = Rules.defaults(Config)
	data.upgrade, data.eventKite, data.eventKites = 7, "frisbee", { frisbee = true }
	local r = { handlers = {}, teleports = {}, earned = 0, now = 100, data = data, released = 0 }
	r.quested, r.wurmed = 0, 0
	if prep then
		prep(data)
	end
	r.players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
	function r.players.GetPlayers(self)
		return self.list
	end
	r.economy = require("../packages/framework/src/Economy").new(Config.currencies)
	r.prompts, r.synced, r.emitted = {}, {}, 0
	-- @lune/roblox's ProximityPrompt has no Triggered signal and its ParticleEmitter no Emit;
	-- the spec fakes just those classes.
	local rbx = table.clone(roblox)
	rbx.Instance = {
		new = function(class)
			if class == "ProximityPrompt" then
				local prompt = { Triggered = signal() }
				table.insert(r.prompts, prompt)
				return prompt
			elseif class == "ParticleEmitter" then
				return {
					Emit = function(_, n)
						r.emitted += n
					end,
					AddTag = function() end, -- the SpiceDust thermals tag WorldFx (#1569)
				}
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
			release = function()
				r.released += 1
			end,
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
					r.quested += if name == "EventQuestSync" then 1 else 0
					r.wurmed += if name == "WurmSync" then 1 else 0
					r.wurm = if name == "WurmSync" then kind else r.wurm
				end,
			}
		end,
		teleport = function(placeId, who)
			table.insert(r.teleports, { placeId = placeId, player = who })
		end,
		cutscene = function(players, id, anchor)
			r.cutscene = { count = #players, id = id, anchor = anchor }
			return #players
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
		sense = function()
			return r.seen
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
		push = function(player)
			r.pushed = (r.pushed or 0) + 1
			r.pushedWho = player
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
		local marker = r.dune.world.npc:FindFirstChild("Marker") -- the Desert Chosen's marker
		local lines = {}
		for _, label in marker:GetChildren() do
			if label:IsA("TextLabel") then
				lines[label.LayoutOrder] = label.Text
			end
		end
		t.expect(lines[1] == Rules.DUNE_TEXT.npcMark and lines[2] == Rules.DUNE_TEXT.npc)
		t.expect(marker.MaxDistance >= 200, "readable from across the island")
		local stats = r.who:FindFirstChild("leaderstats")
		t.expect(stats and stats:FindFirstChild("Spice") and stats:FindFirstChild("Breeze"))
		t.expect(
			r.who:GetAttribute("Upgrade") == 7 and r.who:GetAttribute("EventKite") == "frisbee"
		)
		t.expect(r.who:GetAttribute("EventKites") == "frisbee", "a Tempest kite flies here too")
		t.expect(r.pushed == 1 and r.pushedWho == r.who, "the saved settings sync on join")
	end)
	t.test("training pays flat Spice on the island, once per train cooldown", function()
		local r = rig()
		r.seen = { pos = roblox.Vector3.new(0, 3, 0) }
		r.handlers.DuneTrain(r.who, r.data)
		r.handlers.DuneTrain(r.who, r.data) -- the same instant: refused
		t.expect(r.economy:balance(r.data, "Spice") == 1)
		t.expect(r.data.eventQuests.progress.hoarder == 1, "earned Spice moves Spice Hoarder")
		r.now += Config.train.cooldown
		r.handlers.DuneTrain(r.who, r.data)
		t.expect(r.economy:balance(r.data, "Spice") == 2, "never Breeze-scaled")
		r.now += Config.train.cooldown
		r.seen.pos = roblox.Vector3.new(0, -300, 0) -- fallen off the island
		r.handlers.DuneTrain(r.who, r.data)
		t.expect(r.economy:balance(r.data, "Spice") == 2, "off the island: no storm")
	end)
	t.test(
		"the visit is online time: away pay on arrival, lastSeen kept, the save released",
		function()
			local r = rig(function(data)
				data.lastSeen = os.time() - 600
			end)
			local breeze = r.economy:balance(r.data, "Breeze")
			t.expect(breeze > 0 and r.data.lastSeen >= os.time() - 1, `away pay {breeze}`)
			r.data.lastSeen = 0
			r.dune.poll()
			t.expect(r.data.lastSeen >= os.time() - 1, "poll keeps it current")
			r.players.PlayerRemoving.fire(r.who)
			t.expect(r.released == 1, "leaving releases the save")
		end
	)
	-- Persia's playtest (#1164) read `Mega-Wurm! 0/0 HP`: a join mid-eruption whose DuneReady
	-- came before its save loaded (the remote drops it) never heard the Wurm's HP.
	t.test("a join mid-eruption hears the Wurm's HP once its save loads", function()
		local r = rig() -- joins at 100 s, inside the first eruption (warn 60, length 180)
		t.expect(Rules.wurm(Rules.eventView(Config, "dune").event, r.now) == "erupt")
		t.expect(r.wurm and r.wurm.phase == "erupt", "the Wurm's state on join, no DuneReady")
		t.expect(r.wurm.max > 0 and r.wurm.hp == r.wurm.max, `{r.wurm.hp}/{r.wurm.max} HP`)
	end)
	t.test("DuneReady replays the quest rows and the Wurm as it is", function()
		local r = rig()
		local wurmed = r.wurmed -- the join's own push (above) comes first
		r.handlers.DuneReady(r.who, r.data)
		t.expect(r.quested >= 2 and r.wurmed == wurmed + 1, `{r.quested} {r.wurmed}`)
	end)
	t.test("Back to Kite Rush teleports to the live place", function()
		local r = rig()
		r.handlers.DuneBack(r.who, r.data)
		t.expect(#r.teleports == 1 and r.teleports[1].placeId == Config.publish.livePlaceId)
	end)
	t.test("a mesa chest's prompt pays once a refill; a thermal glide pays once a gap", function()
		local r = rig()
		roblox.Instance.new("PlayerGui").Parent = r.who
		t.expect(#r.prompts == 5 and r.prompts[2].ActionText == Rules.DUNE_TEXT.open)
		r.prompts[1].Triggered.fire(r.who) -- the Desert Chosen opens the questline card
		t.expect(r.prompts[1].ObjectText == Rules.DUNE_TEXT.npc and r.synced[1] == "openQuests:0")
		table.remove(r.synced, 1)
		local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
		local m, V = DuneWorld.MESAS[1], roblox.Vector3.new
		r.seen = { pos = V(0, 3, 0), velocity = V(0, 0, 0), floor = roblox.Enum.Material.Sand }
		r.prompts[2].Triggered.fire(r.who)
		t.expect(r.economy:balance(r.data, "Spice") == 0, "a prompt fired from the spawn: refused")
		r.seen.pos = V(m[1] + 6, m[2] + 3, m[3] + 8) -- beside the chest
		local chest = r.dune.world.chests[1]
		r.prompts[2].Triggered.fire(r.who)
		local function lid(want)
			return (chest.lid.CFrame.Position - want.Position).Magnitude < 0.01
		end
		t.expect(lid(chest.open) and r.emitted == 40, "the lid swings open in a spice burst")
		r.now += 30
		r.prompts[2].Triggered.fire(r.who)
		t.expect(r.economy:balance(r.data, "Spice") == 250 and r.synced[1] == "chest:250")
		t.expect(r.synced[2] == "chestWait:9:30", `claimed: says when it's back ({r.synced[2]})`)
		r.dune.poll()
		local timer = r.who.PlayerGui:FindFirstChild("ChestTimer")
		t.expect(timer and timer.Adornee == chest.box and lid(chest.shut))
		t.expect(timer.TextLabel.Text == string.format(Rules.DUNE_TEXT.chestBack, "9:30"))
		r.now += 570
		r.dune.poll()
		t.expect(r.who.PlayerGui:FindFirstChild("ChestTimer") == nil, "refilled: the timer goes")
		r.prompts[2].Triggered.fire(r.who)
		t.expect(r.economy:balance(r.data, "Spice") == 500 and r.synced[#r.synced] == "chest:250")
		-- Thermals, through poll: a glide at kite speed rides one, a jump at its foot doesn't.
		local th = DuneWorld.THERMALS[1]
		local air = roblox.Enum.Material.Air
		r.seen = { pos = V(th[1] + 3, th[3] - 20, th[2]), velocity = V(10, 30, 0), floor = air }
		r.dune.poll()
		t.expect(r.economy:balance(r.data, "Spice") == 500, "a walking-pace jump: no ride")
		r.seen.velocity = V(40, -3, 0)
		r.dune.poll()
		r.dune.poll()
		t.expect(r.economy:balance(r.data, "Spice") == 550 and r.synced[#r.synced] == "thermal:50")
		r.now += 8
		r.seen.pos = V(th[1], th[3] + 13, th[2])
		r.dune.poll()
		t.expect(r.economy:balance(r.data, "Spice") == 550, "over its top: no ride")
	end)
	t.test("while the sand rumbles, plumes run along the path the Wurm will surface on", function()
		local r = rig()
		local WurmPath = require("../templates/simulator/src/shared/WurmPath")
		local wurm = Config.events[1].wurm
		r.now = wurm.every * 50 + 10 -- rumbling: it surfaces in 50 s
		r.cutscene = nil -- the join at 100 s surfaced the first eruption's Wurm
		r.dune.poll()
		local head = WurmPath.head(r.now // wurm.every, r.now)
		local first = r.dune.world.trail[1]
		t.expect(first.plume.Enabled and #r.dune.world.trail == 4, "the plumes are on")
		local at = first.part.CFrame.Position
		t.expect(math.abs(at.X - head.X) < 0.01 and math.abs(at.Z - head.Z) < 0.01)
		local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
		local floor = DuneWorld.floor(head.X, head.Z)
		t.expect(floor < 0 and math.abs(at.Y - floor - 0.5) < 0.01, "on the breach pit's bowl")
		t.expect(r.cutscene == nil, "no breach beat while it rumbles")
		r.now += 50 -- it erupts: the client draws the Wurm itself, the plumes stop
		r.dune.poll()
		t.expect(not first.plume.Enabled and not r.dune.world.trail[4].plume.Enabled)
		local beat, pit = r.cutscene, DuneWorld.REGIONS.breachPit -- everyone watches it breach
		t.expect(beat and beat.id == "breach" and beat.count == 1, "the breach beat plays")
		t.expect(beat.anchor.X == pit[1] and beat.anchor.Z == pit[2], "at the breach pit")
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
		local V = roblox.Vector3.new
		r.seen = {
			pos = V(ring.X + 3, ring.Y, ring.Z),
			velocity = V(5, 0, 0),
			floor = roblox.Enum.Material.Air,
		}
		r.dune.poll()
		t.expect(r.dune.wurm.state(r.now).hp == 28, "falling through it, not gliding")
		r.seen.velocity = V(0, -4, 45)
		r.dune.poll()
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
		r.data.eventHatches, r.data.eventPity = 1, 7 -- the Tempest's banked hatch and pity
		local got = r.handlers.HatchEventEgg(r.who, r.data, false)
		t.expect(r.data.eventHatches == 1 and r.data.eventPity == 7, "the Tempest's are untouched")
		t.expect(r.data.eventPity_dune == 0, "the Dune egg counts its own pity")
		t.expect(got[1] == "baby_wurm" and r.data.currencies.Spice == 0, table.concat(got, ","))
		t.expect(r.synced[#r.synced] == "hatch:Baby Mega-Wurm")
		r.data.currencies.Spice = 5000
		r.data.currencies.Static = 99999
		r.handlers.BuyEventKite(r.who, r.data, "hammer") -- an unowned Tempest kite: not sold here
		t.expect(not r.data.eventKites.hammer and r.data.currencies.Static == 99999, "refused")
		r.handlers.BuyEventKite(r.who, r.data, "thopter")
		t.expect(
			r.who:GetAttribute("EventKites") == "thopter,frisbee",
			"owned: thopter (+ frisbee)"
		)
		r.handlers.EquipEventKite(r.who, r.data, "thopter")
		t.expect(r.who:GetAttribute("EventKite") == "thopter" and r.data.currencies.Spice == 0)
	end)
	t.test("init.server hands the dune server every engine global it builds with", function()
		local fs = require("@lune/fs")
		local init = fs.readFile("templates/simulator/src/server/init.server.luau")
		local from = string.find(init, "require(script.Dune).start({", 1, true)
		local block = string.match(init, "rbx = (%b{})", from)
		t.expect(
			string.find(init, "terrain = workspace.Terrain,", from, true),
			"the desert's Terrain"
		)
		t.expect(
			string.find(init, 'FindFirstChild("ChosenMeshes")', from, true)
				and string.find(init, 'FindFirstChild("DesertChosen")', from, true),
			"the Blender DesertChosen"
		)
		for _, file in { "Dune", "DuneWorld", "DuneLoot", "DuneGround", "DuneQuests", "Wurm" } do
			local source = fs.readFile(`templates/simulator/src/server/{file}.luau`)
			for name in string.gmatch(source, "rbx%.([%u][%w]*)") do
				local passed = string.find(block, `{name} = {name},`, 1, true)
				t.expect(passed, `{file} uses rbx.{name}, which init.server never passes`)
			end
		end
	end)
end
