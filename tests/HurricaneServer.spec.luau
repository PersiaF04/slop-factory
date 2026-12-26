-- MEGA HURRICANE's server clock (#888): a rolled calm, start and finish once each, the next
-- storm rolled after the last ends, and Skip the Wait starting one now or right after.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Hurricane = require("../templates/simulator/src/server/Hurricane")
local Rules = require("../templates/simulator/src/shared/Rules")

local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

local function clock(roll: number): (any, any)
	local log = { starts = 0, finishes = 0, published = {} }
	local storm = Hurricane.new(config, Rules, {
		roll = function()
			return roll
		end,
		publish = function(at, ends)
			table.insert(log.published, { at, ends })
		end,
		start = function()
			log.starts += 1
		end,
		finish = function()
			log.finishes += 1
		end,
	}, 1000)
	return storm, log
end

return function(t)
	t.test("a storm starts after the rolled calm, runs 45 s, then rolls the next", function()
		local storm, log = clock(0)
		t.expect(storm.at() == 1300 and log.published[1][2] == 1345, "5 minutes of calm")
		storm.tick(1299)
		t.expect(not storm.on and log.starts == 0, "calm")
		storm.tick(1300)
		storm.tick(1301)
		t.expect(storm.on and log.starts == 1, "on, started once")
		storm.tick(1345)
		t.expect(not storm.on and log.finishes == 1 and storm.at() == 1645, "the next in 5 min")
	end)

	t.test("Skip the Wait starts the next storm now, or right after the running one", function()
		local storm, log = clock(0.5)
		storm.skip(1010)
		storm.tick(1010)
		t.expect(storm.on and storm.at() == 1010 and log.published[2][1] == 1010, "now")
		storm.skip(1020)
		storm.skip(1030) -- a second purchase in the same storm
		storm.tick(1055)
		t.expect(storm.at() == 1055 and storm.on and log.starts == 2, "starts in the same tick")
		for second = 1056, 1100 do
			storm.tick(second)
			t.expect(storm.on, `still on at {second}`)
		end
		t.expect(storm.at() == 1100 and log.starts == 3, "the second purchase gets its own storm")
		storm.tick(1145)
		t.expect(not storm.on and storm.at() > 1145, "then a rolled calm again")
	end)

	t.test("the gain bonus is the storm's boost while on, nothing after", function()
		local storm = clock(0)
		t.expect(storm.bonus() == 0, "calm")
		storm.tick(1300)
		t.expect(storm.bonus() == 4, "x5 Breeze while on")
		storm.tick(1345)
		t.expect(storm.bonus() == 0, "over")
	end)

	t.test("storm eggs float in a ring at the lifted height", function()
		local spawn = roblox.CFrame.new(0, 10, 0)
		local eggs = Hurricane.eggs(roblox, roblox.Instance.new("Folder"), spawn, 6, 120)
		t.expect(#eggs == 6 and eggs[1].Anchored and not eggs[1].CanCollide, "six eggs")
		t.expect(math.abs(eggs[1].CFrame.Position.Y - 130) < 1e-6, "at the lift height")
	end)

	t.test("storm eggs sink toward the pad over the storm", function()
		local spawn = roblox.CFrame.new(0, 10, 0)
		local eggs = Hurricane.eggs(roblox, roblox.Instance.new("Folder"), spawn, 3, 120)
		Hurricane.drift(roblox, eggs, spawn, 120, 45, 45)
		t.expect(math.abs(eggs[1].CFrame.Position.Y - 13) < 1e-6, "within reach at the end")
	end)

	t.test("an egg goes only once a reward lands; policy picks Breeze or a hatch", function()
		local folder = roblox.Instance.new("Folder")
		local egg = Hurricane.eggs(roblox, folder, roblox.CFrame.new(), 1, 0)[1]
		local log, restricted, room, near = {}, false, false, true
		local deps = {
			restricted = function()
				return restricted
			end,
			breeze = function()
				table.insert(log, "breeze")
				return true
			end,
			hatch = function()
				table.insert(log, "hatch")
				return room
			end,
			near = function()
				return near
			end,
		}
		local held = {}
		t.expect(not Hurricane.collect(egg, "p1", {}, deps, held), "a full inventory takes nothing")
		t.expect(egg.Parent == folder and held[egg] == nil, "the egg stays for someone else")
		near = false
		t.expect(
			not Hurricane.collect(egg, "p2", {}, deps, held) and #log == 1,
			"too far: no reward"
		)
		near, restricted = true, true
		t.expect(
			Hurricane.collect(egg, "p3", {}, deps, held) and log[2] == "breeze",
			"restricted: Breeze"
		)
		t.expect(#folder:GetChildren() == 0 and held[egg], "taken once")
		t.expect(not Hurricane.collect(egg, "p4", {}, deps, held) and #log == 2, "never twice")
		local other = Hurricane.eggs(roblox, folder, roblox.CFrame.new(), 1, 0)[1]
		restricted, room = false, true
		t.expect(Hurricane.collect(other, "p5", {}, deps, {}) and log[3] == "hatch", "else a hatch")
	end)
end
