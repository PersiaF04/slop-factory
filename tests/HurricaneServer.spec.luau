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
		storm.tick(1055)
		t.expect(storm.at() == 1055, "queued straight after")
		storm.tick(1055)
		t.expect(storm.on and log.starts == 2, "and it starts")
	end)

	t.test("storm eggs float in a ring at the lifted height", function()
		local spawn = roblox.CFrame.new(0, 10, 0)
		local eggs = Hurricane.eggs(roblox, roblox.Instance.new("Folder"), spawn, 6, 120)
		t.expect(#eggs == 6 and eggs[1].Anchored and not eggs[1].CanCollide, "six eggs")
		t.expect(math.abs(eggs[1].CFrame.Position.Y - 130) < 1e-6, "at the lift height")
	end)
end
