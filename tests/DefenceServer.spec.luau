-- Critter Defence wiring (#1611 Part 2d): the uid's tower row comes from the save, not
-- the client — species key, plate level and the collection rarity bonus.
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")
local DefenceServer = require("../templates/simulator/src/server/DefenceServer")
local Defence = require("../templates/simulator/src/shared/Defence")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local COLLECTION = { byId = { gale_moth = { bonus = 0.5 }, duck = { bonus = 0.1 } } }

return function(t)
	t.test("a tower species resolves its key, level and bonus", function()
		local id, level, bonus = DefenceServer.critter({ id = "gale_moth" }, COLLECTION)
		t.expect(id == "gale_moth" and level == 1 and bonus == 0.5, "base critter")
		local item = { id = "thunder_ray", power = 0.9, form = "golden", enchant = "zip" }
		id, level, bonus = DefenceServer.critter(item, COLLECTION)
		t.expect(id == "thunder_ray" and level == 3 and bonus == 0.9, "fused + enchanted")
	end)
	t.test("non-tower species and empty items resolve to nil", function()
		local id = DefenceServer.critter({ id = "duck" }, COLLECTION)
		t.expect(id == nil, "a duck holds no tower")
		t.expect(DefenceServer.critter(nil, COLLECTION) == nil, "no item")
	end)
	t.test("a solo run pays through the economy and finishes the Defence tutorial", function()
		local save, paid = { tutorials = {} }, {}
		local tutorials = Tutorials.new({
			save = function()
				return save
			end,
			push = function() end,
		})
		local ctx = {
			saves = {
				get = function()
					return save
				end,
			},
			economy = {
				apply = function(_, _, _, grant)
					table.insert(paid, grant)
				end,
			},
			tutorials = tutorials,
		}
		local body = { spawned = function() end, park = function() end }
		local api, run = DefenceRun.new(DefenceServer.deps(ctx, body, true))
		t.expect(DefenceServer.deps(ctx, body).tutorial == nil, "the shared run is no tutorial")
		t.expect(tutorials.enter("ana", "defence") and api.state().step == "place", "guided")
		api.join("ana" :: any)
		api.place("ana" :: any, "leaf_glider", Defence.TUTORIAL.pad, 1, 0, "u1")
		for _ = 1, 4000 do
			api.tick(0.25)
			api.nextWave("ana" :: any)
			if run.phase == "done" then
				break
			end
		end
		t.expect(save.tutorials.defence and not tutorials.active("ana", "defence"), "finished")
		t.expect(#paid == 1 and paid[1].amount == Defence.reward(3).breeze, "the normal reward")
	end)

	-- #1893: the session attribute that hides the plaza HUD follows the client's HUD gate.
	t.test("the session holds while in a live run on the island, and lets go otherwise", function()
		t.expect(DefenceServer.keepsSession(true, false, true), "playing on the island")
		t.expect(not DefenceServer.keepsSession(true, false, false), "walked off the island")
		t.expect(not DefenceServer.keepsSession(true, true, true), "the run is over")
		t.expect(not DefenceServer.keepsSession(false, false, true), "dropped from the run")
	end)

	t.test("on the island: the footprint box plus a 14 stud lip, 24 studs up or down", function()
		local v = function(x, y, z)
			return { X = x, Y = y, Z = z }
		end
		-- The live arena's box (Studio, 12-29): centre (160, 98, -180.5), 180 x 28.5 x 141.
		local centre, size = v(160, 98, -180.5), v(180, 28.5, 141)
		local function on(x, y, z)
			return Defence.onIsland(centre :: any, size :: any, v(x, y, z) :: any)
		end
		t.expect(on(160, 104, -180.5), "centre")
		t.expect(on(80, 106, -246), "the join pad, near a corner (outside the old circle's reach)")
		t.expect(on(78, 106, -248), "the pad with a landing wobble")
		t.expect(on(160 + 90 + 14, 104, -180.5), "the lip's edge")
		t.expect(not on(160 + 90 + 15, 104, -180.5), "past the lip")
		t.expect(not on(160, 98 + 24, -180.5), "above")
	end)

	-- Persia, 12-29: "the place button doesnt work" (the tray opens for anyone on the board,
	-- and the run dropped a place from a player who hadn't joined through the pad).
	t.test("a place from a player not yet in the run joins them first", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("templates/simulator/src/server/DefenceServer.luau")
		local handler = src:match('"DefencePlace",(.-)local placed')
		t.expect(handler ~= nil, "the DefencePlace handler is found")
		t.expect(
			(handler :: string):find("joinRun(player)", 1, true) ~= nil,
			"it joins the player before placing"
		)
	end)

	-- Playtest, 12-30: Respawn mid-run brought the hub HUD back while the run (and its
	-- "Drones want the Anchor" line) kept going. A new body ends the run as a quit does.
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
	local function fakePlayer()
		local attrs = {}
		return {
			CharacterAdded = signal(),
			GetAttribute = function(_, k)
				return attrs[k]
			end,
			SetAttribute = function(_, k, v)
				attrs[k] = v
			end,
		}
	end
	local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")

	t.test("a respawn or death ends the run: solo, Breeze row and session cleared", function()
		local player = fakePlayer()
		local api, run = DefenceRun.new({})
		api.join(player :: any)
		MinigameSession.enter(player, "defence")
		local ended = {}
		local function endRun(p)
			DefenceServer.endRun(p, function(q)
				table.insert(ended, q)
			end, api, MinigameSession)
		end
		DefenceServer.onRespawn(player, endRun)
		local died = signal()
		local character = {
			FindFirstChildOfClass = function(_, class)
				return if class == "Humanoid" then { Died = died } else nil
			end,
		}
		player.CharacterAdded.fire(character) -- the Respawn button's new body
		t.expect(ended[1] == player, "the guided run is torn down")
		t.expect(run.breeze[player] == nil, "dropped from the shared run")
		t.expect(MinigameSession.active(player) == nil, "the session mark is cleared")
		api.join(player :: any)
		MinigameSession.enter(player, "defence")
		died.fire() -- the next death mid-run
		t.expect(#ended == 2 and run.breeze[player] == nil, "a death ends it too")
		t.expect(MinigameSession.active(player) == nil, "and clears the mark")
	end)

	t.test("the server hooks every player's respawn to end their run", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("templates/simulator/src/server/DefenceServer.luau")
		local start = src:match("function DefenceServer%.start(.*)") :: string
		local _, hooks = start:gsub("DefenceServer%.onRespawn%(player, endRun%)", "")
		t.expect(hooks == 2, "players already here and every PlayerAdded")
	end)
end
