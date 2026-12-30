local Milestones = require("../packages/framework/src/Milestones")
local Badges = require("../packages/framework/src/Badges")
local Leaderboards = require("../packages/framework/src/Leaderboards")
local Moments = require("../packages/framework/src/Moments")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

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

	-- Templates that wire Milestones and the leaderboard panel (#324 adds to WIRED;
	-- #327 carries the rest).
	local WIRED = { "simulator", "tycoon", "obby" }

	for _, template in WIRED do
		t.test(`{template} server starts Milestones and serves its boards`, function()
			-- MetaServer/BoardsServer (#1756): the simulator's Milestones.start and
			-- Leaderboards.serve moved with their blocks.
			local meta = `templates/{template}/src/server/MetaServer.luau`
			local boards = `templates/{template}/src/server/BoardsServer.luau`
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
				.. (fs.isFile(meta) and fs.readFile(meta) or "")
				.. (fs.isFile(boards) and fs.readFile(boards) or "")
			t.expect(
				string.find(server, "Milestones.start(", 1, true) ~= nil,
				`{template} server never calls Milestones.start`
			)
			t.expect(
				string.find(server, "Leaderboards.serve(", 1, true) ~= nil,
				`{template} server never serves its boards`
			)
		end)
		t.test(`{template} client mounts the leaderboard panel`, function()
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect( -- the simulator's own card (#1210) replaces the framework panel
				string.find(client, "LeaderboardPanel.mount(", 1, true) ~= nil
					or string.find(client, "ui.LeaderMount).mount(", 1, true) ~= nil,
				`{template} client never mounts LeaderboardPanel`
			)
		end)
		t.test(`{template} save defaults hold badges and a v1 save migrates`, function()
			local config = require(`../templates/{template}/src/shared/Config`)
			local rules = require(`../templates/{template}/src/shared/Rules`)
			local defaults = rules.defaults(config)
			defaults.badges = {} -- injected by the server's saves wrapper (#324)
			local save = SaveSchema.new({
				version = config.saveVersion,
				defaults = defaults,
				migrations = rules.migrations,
			})
			local old = serde.decode("json", fs.readFile(`tests/fixtures/saves/{template}/v1.json`))
			local data = save:load(old)
			t.expect(type(data.badges) == "table", "v1 save lost the badges table")
		end)
	end

	-- Every template's save defaults hold earned badges (#324, then #327 for the rest).
	-- `DEFAULTS` names the shared module whose `defaults`/`migrations` build the schema
	-- when it is not Rules (defense keeps its rules in Meta).
	local DEFAULTS: { [string]: string } = { defense = "Meta" }
	for _, template in fs.readDir("templates") do
		local function schema()
			local config = require(`../templates/{template}/src/shared/Config`)
			local rules =
				require(`../templates/{template}/src/shared/{DEFAULTS[template] or "Rules"}`)
			local defaults = rules.defaults(config)
			defaults.badges = {}
			return SaveSchema.new({
				version = config.saveVersion,
				defaults = defaults,
				migrations = rules.migrations,
			})
		end

		t.test(`{template} save defaults start with no badges`, function()
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
			t.expect(
				string.find(server, "defaults.badges = {}", 1, true) ~= nil,
				`{template} save defaults lack badges`
			)
		end)

		t.test(`{template}: every old save gains badges and keeps earned ones`, function()
			local save = schema()
			for v = 1, save.version do
				local path = `tests/fixtures/saves/{template}/v{v}.json`
				local data = save:load(serde.decode("json", fs.readFile(path)))
				t.expect(data and type(data.badges) == "table", `{path} lost badges`)
				t.expect(next(data.badges) == nil, `{path} starts with badges earned`)
			end
			local fixture = `tests/fixtures/saves/{template}/v{save.version}.json`
			local earned = serde.decode("json", fs.readFile(fixture))
			earned.badges = { firstSteal = true }
			local data = save:load(earned)
			t.expect(data and data.badges.firstSteal == true, "a reload re-awards nothing")
		end)
	end

	-- Servers serve boards and award badges on marked moments (#327; #324 wired the rest).
	for _, template in { "collector", "defense", "fighter", "raise", "rng", "rpg" } do
		local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
		t.test(`{template} serves boards and starts milestones`, function()
			t.expect(
				string.find(server, "Milestones.start(", 1, true) ~= nil,
				`{template} server never calls Milestones.start`
			)
			t.expect(
				string.find(server, "Leaderboards.serve(", 1, true) ~= nil,
				`{template} server never serves its boards`
			)
		end)
		t.test(`{template} client mounts the leaderboard panel`, function()
			local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
			t.expect(
				string.find(client, "LeaderboardPanel.mount(", 1, true) ~= nil,
				`{template} client never mounts LeaderboardPanel`
			)
		end)
	end
end
