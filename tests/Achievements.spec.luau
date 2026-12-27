-- Achievements (#1201): what a save earns, the silent seed, and the log order.
local Achievements = require("../templates/simulator/src/shared/Achievements")
local GoalIcons = require("../templates/simulator/src/shared/GoalIcons")
local Config = require("../games/kite-rush/Config")

local function shut(_: string): boolean
	return false
end

return function(t)
	t.test("the list holds the spec's badges, both ladders and every paid zone", function()
		local ids = {}
		for _, def in Achievements.list(Config) do
			t.expect(def.title ~= "" and def.text ~= "", `{def.id} has words`)
			t.expect(not ids[def.id], `{def.id} is listed once`)
			ids[def.id] = true
		end
		t.expect(
			ids["badge:firstHatch"] and ids["hatch:10"] and ids["rebirth:25"],
			"badge and ladders"
		)
		t.expect(ids["zone:cliffs"] and not ids["zone:meadow"], "the free first zone is no feat")
	end)

	t.test("an old save seeds silently; later feats come back once, in log order", function()
		local data: any = { hatched = 12, rebirths = 0, badges = { firstHatch = true } }
		t.expect(
			#Achievements.record(Config, data, 100, shut) == 0,
			"no burst of toasts on the seed"
		)
		t.expect(
			data.achievements["hatch:10"] == 100 and data.achievements["badge:firstHatch"] == 100,
			"seeded"
		)
		data.hatched, data.rebirths = 150, 1
		local new = Achievements.record(Config, data, 200, function(id)
			return id == "cliffs"
		end)
		t.expect(
			table.concat(new, ",") == "hatch:100,rebirth:1,zone:cliffs",
			table.concat(new, ",")
		)
		t.expect(#Achievements.record(Config, data, 300, shut) == 0, "never twice")
		t.expect(data.achievements["zone:cliffs"] == 200, "a feat keeps its first time")
	end)

	t.test("a fresh save toasts its very first feat", function()
		local data: any = { hatched = 0, rebirths = 0, badges = {} }
		Achievements.record(Config, data, 1, shut)
		data.badges.firstHatch = true
		local new = Achievements.record(Config, data, 2, shut)
		t.expect(#new == 1 and new[1] == "badge:firstHatch", "the badge toasts")
	end)

	t.test("the log lists earned feats newest first, then the locked ones", function()
		local log, count = Achievements.log(Config, { ["hatch:10"] = 5, ["badge:firstHatch"] = 9 })
		t.expect(count == 2 and #log == #Achievements.list(Config), "every feat, two earned")
		t.expect(
			log[1].def.id == "badge:firstHatch" and log[2].def.id == "hatch:10",
			"newest first"
		)
		t.expect(log[3].at == nil and log[3].def.id == "hatch:100", "then locked, in list order")
		local tie = Achievements.log(Config, { ["rebirth:1"] = 7, ["hatch:10"] = 7 })
		t.expect(tie[1].def.id == "hatch:10", "a seed's ties keep list order")
	end)

	t.test("the tracker syncs on the first check and on new feats only", function()
		local tracker = Achievements.tracker(Config, function(_, zoneId)
			return zoneId == "cliffs"
		end)
		local data: any = { hatched = 0, rebirths = 0, badges = {} }
		local map, new = tracker.check("ava", data, 1)
		t.expect(
			map ~= nil and #new == 0 and map["zone:cliffs"] == 1,
			"the first sync carries the seed"
		)
		t.expect(tracker.check("ava", data, 2) == nil, "a quiet second sends nothing")
		data.hatched = 10
		map, new = tracker.check("ava", data, 3)
		t.expect(map ~= nil and new[1] == "hatch:10", "a new feat syncs and toasts")
		tracker.forget("ava")
		t.expect(tracker.check("ava", data, 4) ~= nil, "a rejoin syncs again")
	end)
	t.test("the queue drops repeats and keeps the newest QUEUE", function()
		local q = Achievements.queue()
		Achievements.push(q, { "a", "b", "a" })
		t.expect(#q == 2 and Achievements.pop(q) == "a", "first in, first out")
		for i = 1, Achievements.QUEUE + 2 do
			Achievements.push(q, { `x{i}` })
		end
		t.expect(#q == Achievements.QUEUE and q[#q] == `x{Achievements.QUEUE + 2}`, "capped")
		t.expect(Achievements.pop({}) == nil, "an empty queue pops nothing")
	end)

	t.test("every medallion keeps its shapes on the coin, in Theme tokens", function()
		for _, kind in { "badge", "egg", "rebirth", "zone" } do
			local art = Achievements.art(kind)
			t.expect(type(art.chit) == "string", `{kind} has a chit token`)
			for _, piece in art.pieces do
				local ex, ey = GoalIcons.extent(piece)
				t.expect(piece.x - ex >= 0 and piece.x + ex <= 1, `{kind} fits across`)
				t.expect(piece.y - ey >= 0 and piece.y + ey <= 1, `{kind} fits down`)
			end
		end
	end)
end
