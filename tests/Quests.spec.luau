-- Quests (#849): seeded daily and weekly picks, server-only progress, claim pays once.
local fs = require("@lune/fs")

local Quests = require("../packages/framework/src/Quests")

local function pool(prefix: string, n: number): { any }
	local list = {}
	for i = 1, n do
		local kind = Quests.KINDS[(i - 1) % #Quests.KINDS + 1]
		local reward = { currency = "Gems", amount = i }
		table.insert(list, { id = `{prefix}{i}`, kind = kind, goal = 10, reward = reward })
	end
	return list
end
local SPEC =
	{ daily = { picks = 3, pool = pool("d", 12) }, weekly = { picks = 5, pool = pool("w", 8) } }
local MON = 1798416000 -- Monday 28 Dec 2026, 00:00 UTC

local function ids(slate: any): string
	local out = {}
	for _, pick in slate.picks do
		table.insert(out, pick.id)
	end
	return table.concat(out, ",")
end

return function(t)
	t.test("periods reset at 00:00 UTC daily and Monday 00:00 UTC weekly", function()
		t.expect(os.date("!%A %H:%M", MON) == "Monday 00:00", "the fixture is a Monday")
		t.expect(Quests.period("daily", MON - 1) + 1 == Quests.period("daily", MON))
		t.expect(Quests.period("weekly", MON - 1) + 1 == Quests.period("weekly", MON), "Monday")
		t.expect(Quests.period("weekly", MON + 6 * 86400 + 86399) == Quests.period("weekly", MON))
		t.expect(Quests.resetsIn("daily", MON + 60) == 86340, "tomorrow at midnight")
		t.expect(Quests.resetsIn("weekly", MON + 86400) == 6 * 86400, "next Monday")
	end)

	t.test("picks are distinct and the same all period for the same player", function()
		local a, b, c = {}, {}, {}
		Quests.refresh(a, SPEC, 42, MON + 10)
		Quests.refresh(b, SPEC, 42, MON + 80000)
		Quests.refresh(c, SPEC, 43, MON + 10)
		t.expect(#a.quests.daily.picks == 3 and #a.quests.weekly.picks == 5)
		t.expect(ids(a.quests.daily) == ids(b.quests.daily), "same player, same day, same picks")
		t.expect(ids(a.quests.weekly) == ids(b.quests.weekly), "and the same week")
		local seen = {}
		for _, pick in a.quests.daily.picks do
			t.expect(not seen[pick.id], "no repeats")
			seen[pick.id] = true
		end
		local other = ids(c.quests.daily) ~= ids(a.quests.daily)
		Quests.refresh(b, SPEC, 42, MON + 86400)
		t.expect(other or ids(b.quests.daily) ~= ids(a.quests.daily), "picks vary")
		t.expect(ids(b.quests.weekly) == ids(a.quests.weekly), "a new day keeps the week")
	end)

	t.test("progress counts only real amounts, capped; a claim pays once", function()
		local data = {}
		Quests.progress(data, "train", 5) -- an old save with no slates yet
		local slate = Quests.refresh(data, SPEC, 7, MON).daily
		local pick = slate.picks[1]
		t.expect(Quests.claim(data, pick.id) == nil, "not done yet")
		for _, bogus in { -5, 0, 0 / 0, math.huge } do
			Quests.progress(data, pick.kind, bogus)
		end
		t.expect((slate.progress[pick.id] or 0) == 0, "bogus amounts never count")
		Quests.progress(data, pick.kind, 25)
		t.expect(slate.progress[pick.id] == 10, "capped at the goal")
		local reward = Quests.claim(data, pick.id)
		t.expect(reward ~= nil and reward == pick.reward, "pays its reward")
		t.expect(Quests.claim(data, pick.id) == nil, "claim twice pays once")
		t.expect(Quests.claim(data, "nope") == nil, "unknown id")
		Quests.refresh(data, SPEC, 7, MON + 86400)
		t.expect(next(data.quests.daily.claimed) == nil, "a new day starts unclaimed")
	end)

	t.test("validate names a bad pick count, duplicate id, kind or reward", function()
		t.expect(#Quests.validate(SPEC, { "Gems" }) == 0, "the fixture is valid")
		local bad = {
			daily = {
				picks = 3,
				pool = {
					{
						id = "a",
						kind = "fly",
						goal = 1,
						reward = { currency = "Gems", amount = 1 },
					},
					{ id = "a", kind = "train", goal = 1, reward = {} },
				},
			},
			weekly = { picks = 1 },
		}
		local errors = table.concat(Quests.validate(bad, { "Gems" }), "; ")
		t.expect(string.find(errors, "daily.picks: must be 1 to 2", 1, true) ~= nil, errors)
		t.expect(string.find(errors, "daily.pool[1].kind: unknown fly", 1, true) ~= nil, errors)
		t.expect(string.find(errors, "daily.pool[2].id: duplicate a", 1, true) ~= nil, errors)
		t.expect(string.find(errors, "weekly: needs a pool", 1, true) ~= nil, errors)
		local errs = Quests.validate(SPEC, { "Breeze" })
		t.expect(
			string.find(errs[1] or "", ".reward: a known currency", 1, true) ~= nil,
			"Gems unknown"
		)
	end)

	t.test("the simulator server refreshes, counts every kind and serves ClaimQuest", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
			-- HatchServer/ClaimsServer (#1756): the buy roll and the claim remote moved.
			.. fs.readFile("templates/simulator/src/server/HatchServer.luau")
			.. fs.readFile("templates/simulator/src/server/ClaimsServer.luau")
			-- ZonesServer (#1756): the unlockZone progress moved with enterZone.
			.. fs.readFile("templates/simulator/src/server/ZonesServer.luau")
		for _, needle in
			{
				'remote("ClaimQuest"',
				'questProgress(player, data, "train"',
				'questProgress(player, data, "earn"',
				'progress(player, data, "hatch"',
				'progress(player, data, "unlockZone"',
				'questProgress(player, data, "rebirth"',
				'Quests.progress(saved, "playMinutes"',
			}
		do
			t.expect(string.find(server, needle, 1, true) ~= nil, `server lacks {needle}`)
		end
		-- QuestServer (#1756): the sync remote and the join refresh moved with the block.
		local questServer = fs.readFile("templates/simulator/src/server/QuestServer.luau")
		for _, needle in { "Quests.refresh(data, Config.quests", '"QuestSync"' } do
			t.expect(string.find(questServer, needle, 1, true) ~= nil, `QuestServer lacks {needle}`)
		end
	end)
end
