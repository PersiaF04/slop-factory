local fs = require("@lune/fs")
local Onboarding = require("../packages/framework/src/Onboarding")
local OnboardingHint = require("../packages/framework/src/OnboardingHint")

-- Every playable template (server and client) must be wired to Onboarding (#151).
local WIRED = {
	"simulator",
	"grow",
	"tycoon",
	"collector",
	"raise",
	"defense",
	"tame",
	"obby",
	"rng",
	"fighter",
	"rpg",
}

local CONFIG = {
	steps = {
		{ id = "collect", hint = "Tap a glowing orb" },
		{ id = "upgrade", hint = "Buy your first upgrade" },
	},
	nextGoal = "Reach 1,000 orbs",
}

local function setup()
	local log, grants, time = {}, {}, 0
	local analytics = {
		custom = function(player, name, value)
			table.insert(log, `{player}:{name}:{value}`)
		end,
		onboarding = function(player, step)
			table.insert(log, `{player}:{step}`)
		end,
	}
	local flow = Onboarding.new(CONFIG, {
		analytics = analytics,
		grant = function(player)
			grants[player] = (grants[player] or 0) + 1
		end,
		clock = function()
			return time
		end,
	})
	return flow, log, grants, function(seconds)
		time += seconds
	end
end

return function(t)
	t.test("steps advance in order, then the next goal shows", function()
		local flow, log, _, wait = setup()
		flow.start("p1", false)
		t.expect(flow.view("p1").hint == "Tap a glowing orb")
		flow.did("p1", "upgrade")
		t.expect(flow.view("p1").hint == "Tap a glowing orb", "out-of-order action ignored")
		flow.did("p1", "collect")
		t.expect(flow.view("p1").hint == "Buy your first upgrade")
		wait(12)
		flow.did("p1", "upgrade")
		local view = flow.view("p1")
		t.expect(view.done and view.hint == nil and view.goal == "Reach 1,000 orbs")
		flow.did("p1", "upgrade")
		t.expect(
			table.concat(log, " ") == "p1:OnboardingStep:1 p1:OnboardingStep:2 p1:OnboardingDone:12"
		)
	end)

	t.test("the guaranteed reward comes once, at 30 seconds, unless one came already", function()
		local flow, log, grants, wait = setup()
		flow.start("p1", false)
		flow.start("p2", false)
		flow.rewarded("p2")
		wait(29)
		flow.tick("p1")
		t.expect(grants.p1 == nil, "not before 30 s")
		wait(1)
		for _ = 1, 3 do
			flow.tick("p1")
			flow.tick("p2")
		end
		t.expect(grants.p1 == 1 and grants.p2 == nil, "exactly once, never after a natural reward")
		t.expect(table.find(log, "p1:FirstCollect"), "funnel gets the first reward")
	end)

	t.test("returning players skip; leavers log a drop-off", function()
		local flow, log, grants, wait = setup()
		flow.start("old", true)
		wait(60)
		flow.tick("old")
		flow.did("old", "collect")
		local view = flow.view("old")
		t.expect(view.done and view.hint == nil and view.goal == nil and grants.old == nil)
		flow.start("new", false)
		flow.did("new", "collect")
		flow.left("new")
		flow.left("old")
		t.expect(
			table.concat(log, " ")
				== "old:OnboardingSkipped:1 new:OnboardingStep:1 new:OnboardingDropOff:1"
		)
		t.expect(flow.view("new").hint == nil, "forgotten after leaving")
	end)

	t.test("a saved step resumes; skip ends it with no goal; progress is what to save", function()
		local flow, log, grants, wait = setup()
		t.expect(flow.progress("p1") == nil, "nothing to save before start")
		flow.start("p1", true, 2) -- a saved half-done flow beats the returning-player skip
		t.expect(flow.view("p1").hint == "Buy your first upgrade" and flow.progress("p1") == 2)
		t.expect(flow.view("p1").step == "upgrade", "the step id a pointer follows")
		wait(60)
		flow.tick("p1")
		t.expect(grants.p1 == nil, "a resumed flow already had its first reward")
		flow.skip("p1")
		local view = flow.view("p1")
		t.expect(view.done and view.hint == nil and view.goal == nil and view.step == nil)
		t.expect(flow.progress("p1") == 4, "skipped saves past the finished value")
		flow.start("p1", false, flow.progress("p1"))
		t.expect(flow.view("p1").done and flow.view("p1").goal == nil, "a skip stays skipped")
		flow.start("p2", false, 3) -- finished: the next goal shows again
		t.expect(flow.view("p2").goal == "Reach 1,000 orbs")
		flow.start("p3", false, -7)
		t.expect(flow.view("p3").hint == "Tap a glowing orb", "a bad save clamps to step 1")
		flow.start("old", true)
		t.expect(flow.progress("old") == 4, "a returning player saves as skipped, not step 1")
		flow.skip("p2") -- finished flows cannot be skipped
		t.expect(table.concat(log, " ") == "p1:OnboardingSkipButton:2 old:OnboardingSkipped:1")
	end)

	t.test("publish replicates hint then goal; the banner text follows", function()
		local flow, _, _, _ = setup()
		local attrs = {}
		local player = {
			SetAttribute = function(_, key, value)
				attrs[key] = value
			end,
		}
		flow.start(player, false)
		flow.publish(player)
		t.expect(attrs.OnboardingHint == "Tap a glowing orb" and attrs.OnboardingGoal == nil)
		t.expect(attrs.OnboardingStep == "collect")
		flow.did(player, "collect")
		flow.did(player, "upgrade")
		flow.publish(player)
		t.expect(attrs.OnboardingHint == nil and attrs.OnboardingGoal == "Reach 1,000 orbs")
		t.expect(attrs.OnboardingStep == nil)
		t.expect(
			OnboardingHint.text(attrs.OnboardingHint, attrs.OnboardingGoal)
				== "Next goal: Reach 1,000 orbs"
		)
		t.expect(OnboardingHint.text("Tap", nil) == "Tap" and OnboardingHint.text(nil, nil) == nil)
	end)

	t.test(
		"wired templates start, tick, publish and forget onboarding, and show the hint",
		function()
			for _, template in WIRED do
				-- JoinServer (#1756): the simulator's onboarding.start moved with the join.
				local join = `templates/{template}/src/server/JoinServer.luau`
				local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
					.. (fs.isFile(join) and fs.readFile(join) or "")
				for _, call in
					{
						"onboarding.start(",
						"onboarding.tick(",
						"onboarding.publish(",
						"onboarding.left(",
					}
				do
					t.expect(string.find(server, call, 1, true), `{template} server lacks {call}`)
				end
				local client = fs.readFile(`templates/{template}/src/client/init.client.luau`)
				t.expect(
					string.find(client, "OnboardingHint.mount(", 1, true),
					`{template} client lacks the hint`
				)
			end
		end
	)

	t.test("every playable template is wired", function()
		for _, template in fs.readDir("templates") do
			local root = `templates/{template}/src`
			local playable = fs.isDir(`{root}/server`) and fs.isDir(`{root}/client`)
			t.expect(
				not playable or table.find(WIRED, template),
				`{template}: wire Onboarding (AGENTS.md)`
			)
		end
	end)
end
