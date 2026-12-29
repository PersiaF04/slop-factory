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

	t.test("on the island: the footprint plus a 14 stud lip, 24 studs up or down", function()
		local v = function(x, y, z)
			return { X = x, Y = y, Z = z }
		end
		local centre, size = v(100, 50, -200), v(200, 10, 160) -- r = 100 + 14
		t.expect(Defence.onIsland(centre :: any, size :: any, v(100, 54, -200) :: any), "centre")
		t.expect(Defence.onIsland(centre :: any, size :: any, v(213, 54, -200) :: any), "lip")
		t.expect(
			not Defence.onIsland(centre :: any, size :: any, v(215, 54, -200) :: any),
			"past it"
		)
		t.expect(not Defence.onIsland(centre :: any, size :: any, v(100, 75, -200) :: any), "above")
	end)
end
