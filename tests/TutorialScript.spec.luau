-- TutorialScript (#1756 C4): every scripted step is short and known, and Tutorials walks a
-- locked first run on the minigame's own events until the last one finishes it.
local MinigameList = require("../templates/simulator/src/shared/MinigameList")
local TutorialScript = require("../templates/simulator/src/shared/TutorialScript")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

return function(t)
	t.test("every script is a real minigame with short, unique steps", function()
		local ids = {}
		for _, row in MinigameList.TEXT.rows do
			ids[row[1]] = true
		end
		for id, steps in TutorialScript.STEPS do
			t.expect(ids[id], `{id} is a MinigameList id`)
			t.expect(#steps >= 2, `{id} has at least two steps`)
			local seen = {}
			for _, s in steps do
				for _, copy in { s.text, s.touch, s.gamepad } do
					local words = select(2, string.gsub(copy or "", "%S+", ""))
					t.expect(not copy or words <= 8, `{id}.{s.id}: {words} words`)
				end
				for _, copy in s.input or {} do
					t.expect(select(2, string.gsub(copy, "%S+", "")) <= 8, `{id}.{s.id} input`)
				end
				t.expect(not seen[s.id] and type(s["until"]) == "string", `{id}.{s.id}`)
				seen[s.id] = true
			end
			t.expect(steps[#steps]["until"] == "finish", `{id} ends on finish`)
		end
	end)

	t.test("input copy picks touch or gamepad, with keys as the default", function()
		local first = (TutorialScript.steps("obby") :: any)[1]
		local picked = TutorialScript.text(first, "touch") == first.touch
			and TutorialScript.text(first, "gamepad") == first.gamepad
		local keys = TutorialScript.text(first, nil) == first.text
		t.expect(picked and keys, "input wording")
		local hit = (TutorialScript.steps("raid") :: any)[2]
		local raidInput = TutorialScript.text(hit, "touch") == hit.touch
			and TutorialScript.text(hit, "gamepad") == hit.gamepad
		t.expect(raidInput, "raid input wording")
	end)
	t.test("advance only moves on the current step's event", function()
		t.expect(select(1, TutorialScript.advance("rings", 1, "finish")) == 1, "wrong event")
		t.expect(select(1, TutorialScript.advance("raid", 1, "join")) == 2, "raid joins")
		t.expect(select(2, TutorialScript.advance("raid", 3, "finish")), "raid finishes")
		local i, done = TutorialScript.advance("rings", 1, "ring")
		t.expect(i == 2 and not done, "on to step 2")
		i, done = TutorialScript.advance("rings", 3, "finish")
		t.expect(i == 4 and done, "the last event finishes")
		t.expect(select(1, TutorialScript.advance("afk", 1, "x")) == 1, "no script, no move")
	end)

	t.test("a first entry walks the steps, publishes each, and saves on the last", function()
		local save, pushes = { tutorials = {} }, {}
		local api = Tutorials.new({
			save = function()
				return save
			end,
			push = function(_, payload)
				table.insert(pushes, payload)
			end,
		})
		t.expect(api.enter("p", "rings"), "a first entry is the tutorial")
		t.expect(pushes[#pushes].step.id == "first" and pushes[#pushes].step.of == 3, "step 1 of 3")
		t.expect(not api.advance("p", "rings", "x"), "a wrong event does nothing")
		t.expect(not api.advance("p", "race", "steer"), "another minigame's event does nothing")
		t.expect(api.advance("p", "rings", "ring") and pushes[#pushes].step.index == 2, "step 2")
		api.advance("p", "rings", "ring")
		t.expect(not save.tutorials.rings, "not done until the last step")
		t.expect(api.advance("p", "rings", "finish") and save.tutorials.rings, "saved on finish")
		t.expect(pushes[#pushes].active == nil and pushes[#pushes].step == nil, "cleared")
		t.expect(not api.enter("p", "rings"), "a done tutorial never locks again")
	end)

	t.test("leaving mid-run keeps it locked; the next entry starts from step 1", function()
		local save, pushes = { tutorials = {} }, {}
		local api = Tutorials.new({
			save = function()
				return save
			end,
			push = function(_, payload)
				table.insert(pushes, payload)
			end,
		})
		api.enter("p", "race")
		api.advance("p", "race", "steer")
		api.leave("p")
		t.expect(not save.tutorials.race and pushes[#pushes].active == nil, "still to do, hidden")
		t.expect(api.enter("p", "race") and api.advance("p", "race", "steer"), "restarts at 1")
	end)
end
