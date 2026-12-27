-- QuestLine (#1144): every goal on the quest line shows how far along it is, "3.2K/5.0K".
local Config = require("../templates/simulator/src/shared/Config")
local QuestLine = require("../templates/simulator/src/shared/QuestLine")
local Rules = require("../templates/simulator/src/shared/Rules")

local function seen(balance: number, rebirths: number?): any
	local s = { balance = balance, rebirths = rebirths or 0, unlocked = {}, pets = {} }
	s.hatched, s.upgrade = 0, 0
	return s
end

return function(t)
	local format, abbr = Rules.GOAL_TEXT, Rules.abbreviate

	t.test("each currency goal carries the amounts behind its progress", function()
		local queue = Rules.goals(Config, seen(30))
		for _, goal in queue do
			if goal.id ~= "index" then
				local need = goal.need
				t.expect(type(goal.have) == "number" and type(need) == "number", goal.id)
				t.expect(
					need <= 0 or math.abs(goal.progress - math.min(1, goal.have / need)) < 1e-9
				)
			end
		end
		t.expect(queue[#queue].id ~= "index" or queue[#queue].need == nil, "index counts in text")
	end)

	t.test("the count reads have/need, abbreviated, held inside 0..need", function()
		t.expect(QuestLine.count({ have = 3200, need = 5000 }, format, abbr) == "3.2K/5.0K")
		t.expect(
			QuestLine.count({ have = 9e9, need = 5000 }, format, abbr) == "5.0K/5.0K",
			"capped"
		)
		t.expect(QuestLine.count({ have = 12.7, need = 40 }, format, abbr) == "12/40", "whole")
		t.expect(
			QuestLine.count({ have = -3, need = 40 }, format, abbr) == "0/40",
			"never negative"
		)
		t.expect(
			QuestLine.count({ text = "Find every pet: 1/9" }, format, abbr) == nil,
			"no amounts"
		)
		t.expect(QuestLine.count({ have = 0, need = 0 }, format, abbr) == nil, "nothing to need")
		t.expect(QuestLine.count(nil, format, abbr) == nil, "no goal yet")
		t.expect(QuestLine.count({ have = 1120, need = 1150 }, format, abbr) == "30 to go", "short")
		t.expect(QuestLine.count({ have = 1150, need = 1150 }, format, abbr) == "1.1K/1.1K", "paid")
	end)

	t.test("a rebirth-gated zone counts its rebirths, and ready means in reach", function()
		local config = table.clone(Config)
		local gate = table.clone(config.zones[#config.zones])
		gate.cost, gate.rebirths = 100, 3
		config.zones = { config.zones[1], gate }
		local zone
		for _, goal in Rules.goals(config, seen(1e9, 1)) do
			zone = if goal.id == `zone:{gate.id}` then goal else zone
		end
		t.expect(zone and QuestLine.count(zone, format, abbr) == "1/3", "rebirths, not coins")
		t.expect(QuestLine.ready({ progress = 1 }) and not QuestLine.ready({ progress = 0.99 }))
		t.expect(not QuestLine.ready(nil), "nothing shown, nothing ready")
	end)
end
