local Milestones = require("../packages/framework/src/Milestones")
local Badges = require("../packages/framework/src/Badges")
local Leaderboards = require("../packages/framework/src/Leaderboards")
local Moments = require("../packages/framework/src/Moments")

local function rig(config)
	local awarded, submitted = {}, {}
	local player = { UserId = 7 }
	local data = { cash = 500 }
	local saves = {
		get = function()
			return data
		end,
	}
	local badges = {
		award = function(_player, pdata, name)
			pdata.badges = pdata.badges or {}
			if pdata.badges[name] then
				return true
			end
			pdata.badges[name] = true
			table.insert(awarded, name)
			return true
		end,
	}
	local boards = {
		topCash = {
			submit = function(userId, score)
				table.insert(submitted, { userId = userId, score = score })
				return true
			end,
		},
	}
	local moments = Moments.new()
	local clock = { t = 0 }
	Milestones.start({
		config = config,
		saves = saves,
		badges = badges,
		leaderboards = boards,
		moments = moments,
		now = function()
			return clock.t
		end,
	})
	return {
		player = player,
		moments = moments,
		awarded = awarded,
		submitted = submitted,
		clock = clock,
	}
end

local CONFIG = {
	badges = {
		{ id = "firstSteal", on = "steal" },
		{ id = "tripleHarvest", on = "harvest", count = 3 },
	},
	leaderboards = { { id = "topCash", stat = "cash" } },
}

return function(t)
	t.test("a badge awards once its mark count is reached, and never twice", function()
		local r = rig(CONFIG)
		r.moments.mark("steal", nil, r.player)
		r.moments.mark("harvest", nil, r.player)
		r.moments.mark("harvest", nil, r.player)
		t.expect(#r.awarded == 1 and r.awarded[1] == "firstSteal", "harvest count 2 < 3")
		r.moments.mark("harvest", nil, r.player)
		t.expect(#r.awarded == 2 and r.awarded[2] == "tripleHarvest")
		r.moments.mark("harvest", nil, r.player)
		t.expect(#r.awarded == 2, "the save already holds it")
	end)

	t.test("leaderboard stats write at most once per 60s per player per board", function()
		local r = rig(CONFIG)
		r.moments.mark("steal", nil, r.player)
		r.moments.mark("steal", nil, r.player)
		t.expect(#r.submitted == 1 and r.submitted[1].score == 500)
		r.clock.t = 61
		r.moments.mark("steal", nil, r.player)
		t.expect(#r.submitted == 2 and r.submitted[2].userId == 7)
	end)

	t.test("marks with no player still record but award nothing", function()
		local r = rig(CONFIG)
		r.moments.mark("steal")
		t.expect(#r.awarded == 0 and #r.submitted == 0)
		r.moments.start()
		r.moments.mark("steal")
		t.expect(#r.moments.stop() == 1, "capture timeline unchanged")
	end)

	t.test("a leaderstat beats the save field when both exist", function()
		local leaf = { Value = 900 }
		local folder = {
			FindFirstChild = function(_, n)
				return n == "cash" and leaf or nil
			end,
		}
		local player = {
			UserId = 7,
			FindFirstChild = function(_, n)
				return n == "leaderstats" and folder or nil
			end,
		}
		t.expect(Milestones.stat(player, { cash = 500 }, "cash") == 900)
		t.expect(Milestones.stat({ UserId = 7 }, { cash = 500 }, "cash") == 500)
		t.expect(Milestones.stat({ UserId = 7 }, nil, "cash") == 0)
	end)

	t.test("real Badges and Leaderboards work through the glue with fake services", function()
		local granted, stored = {}, {}
		local badges = Badges.new({ firstSteal = 11 }, {
			userHasBadge = function()
				return false
			end,
			awardBadge = function(userId, badgeId)
				table.insert(granted, { userId, badgeId })
				return true
			end,
		})
		local board = Leaderboards.new({
			SetAsync = function(_, key, value)
				stored[key] = value
			end,
		}, { pageSize = 10, maxPages = 1, ttl = 60, now = os.clock })
		local data = { cash = 42.7 }
		local player = { UserId = 7 }
		local moments = Moments.new()
		local glue = Milestones.start({
			config = CONFIG,
			saves = {
				get = function()
					return data
				end,
			},
			badges = badges,
			leaderboards = { topCash = board },
			moments = moments,
			now = function()
				return 0
			end,
		})
		moments.mark("steal", nil, player)
		t.expect(#granted == 1 and granted[1][1] == 7 and granted[1][2] == 11)
		t.expect(data.badges.firstSteal == true and stored["7"] == 42)
		glue.forget(player)
		data.cash = 99.2 -- the clock stays at 0, so only a reset throttle writes the new score
		moments.mark("steal", nil, player)
		t.expect(#granted == 1, "the save still holds the badge")
		t.expect(stored["7"] == 99, "the write throttle restarts after forget")
	end)
end
