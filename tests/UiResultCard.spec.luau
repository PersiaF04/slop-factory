-- ResultCard (#1756 lane U2, #1760) under the Lune roblox fake: a win plays stars, count-up,
-- NEW BEST and reward fly with Again/Leave intents; gated motion settles every beat at once;
-- a bare result hides stamp, rank and chips.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local Card = require("../templates/simulator/src/client/ui/ResultCard")
local Theme = require("../templates/simulator/src/shared/Theme")
local Session = require("../templates/simulator/src/shared/MinigameSession")
local Ink = require("../templates/simulator/src/shared/TextInk")

local function rig(live: boolean, extra: { [string]: any }?)
	local r = { gained = {}, taps = {}, queues = 0 }
	local motion = {
		enabled = function()
			return live
		end,
		tween = function() end,
		scale = function() end,
		open = function() end,
		close = function(_, done: () -> ())
			done()
		end,
		press = function()
			return function() end
		end,
	}
	local function find(name: string)
		return r.card.root:FindFirstChild(name, true)
	end
	r.focused = nil
	r.card = Card.mount({
		focus = function(button: any)
			r.focused = button.Name
		end,
		rbx = roblox,
		theme = Theme,
		motion = motion,
		delay = function(_: number, fn: () -> ())
			r.queues += 1
			fn() -- run every beat at once: the spec sees the settled card
		end,
		tap = function(b: any, fn: () -> ())
			r.taps[b.Name] = fn
		end,
		coinFly = {
			gain = function(currency: string, amount: number)
				table.insert(r.gained, `{currency}:{amount}`)
			end,
		},
		panel = function(_: string)
			local card = roblox.Instance.new("Frame")
			local body = roblox.Instance.new("Frame")
			body.Parent = card
			return card, body, roblox.Instance.new("TextButton")
		end,
		Fit = { apply = function() end },
		slot = {},
		layer = roblox.Instance.new("Frame"),
		fmt = function(n: number)
			return `fmt{n}`
		end,
		text = Session.RESULT_TEXT,
		phone = true,
		landscape = extra ~= nil and extra.landscape,
	})
	r.find = find
	return r
end

local RESULT = {
	id = "defence",
	outcome = "win",
	score = 12480,
	stars = 2,
	best = 9000,
	newBest = true,
	rewards = { { currency = "Breeze", amount = 40 }, { item = "Gale Moth" } },
	xp = 120,
	level = 4,
	rank = 2,
}

return function(t)
	t.test("the simulator mounts the hub result listener once", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "require(script.ui.MinigameResult).mount(env, remotes)", 1, true)
				~= nil,
			"MinigameResult mount"
		)
		local mount = fs.readFile("templates/simulator/src/client/ui/MinigameResult.luau")
		t.expect(
			string.find(mount, "if result.card then", 1, true) ~= nil,
			"only opted-in results use the shared card"
		)
	end)

	t.test("a win plays stars, score, stamp, rewards and intents", function()
		local r = rig(true)
		local sent = {}
		r.card.play(RESULT, {
			again = function()
				sent[#sent + 1] = "again"
			end,
			leave = function()
				sent[#sent + 1] = "leave"
			end,
		})
		t.expect(r.find("Outcome").Text == "Victory!", "win title")
		t.expect(
			r.find("Score").TextColor3 == roblox.Color3.fromHex(Theme.base.ink)
				and r.find("Score"):FindFirstChildOfClass("UIStroke") == nil,
			"ink text, no stroke, on the paper"
		)
		t.expect(math.abs(r.find("Star1").Size.X.Scale - 0.15) < 0.01, "stars sized, not 0x0")
		t.expect(r.card.root:GetAttribute("OwnArt") == true, "the panel dress() leaves it alone")
		t.expect(r.find("Score").Text == "fmt12480", `counted up, got {r.find("Score").Text}`)
		t.expect(
			r.find("Star1").Text == "★"
				and r.find("Star1").TextColor3 == roblox.Color3.fromHex(Theme.base.premium),
			"two lit gold"
		)
		t.expect(
			r.find("Star3").Text == "☆"
				and r.find("Star3").TextColor3 == roblox.Color3.fromHex(Theme.base.ink),
			"empty star reads on paper"
		)
		t.expect(r.find("NewBest").Visible, "stamp shows")
		t.expect(r.find("Rank").Text == "Friend rank #2", "rank line")
		t.expect(
			r.find("Reward1").Text == "+fmt40 Breeze" and r.find("Reward3").Visible == false,
			"chips"
		)
		t.expect(r.gained[1] == "Breeze:40" and #r.gained == 1, "currency rewards fly, items don't")
		-- TextInk keeps ink only over a light fill; the walk mirrors its fillOf chain.
		local node, fill: any = r.find("Score"), nil
		while node do
			if node.BackgroundTransparency < 0.5 then
				fill = "#" .. node.BackgroundColor3:ToHex()
				break
			end
			node = node.Parent
		end
		t.expect(
			Ink.decide(Theme.base.ink, fill).text == nil,
			"TextInk keeps the ink over the card"
		)
		t.expect(
			r.find("Rewards"):FindFirstChildOfClass("UIListLayout").FillDirection
				== roblox.Enum.FillDirection.Vertical,
			"rewards stack one per line, never truncating"
		)
		r.taps.Again()
		r.taps.Leave()
		t.expect(sent[1] == "again" and sent[2] == "leave", "both intents fire")
		t.expect(not r.card.root.Visible, "the card folds after the intent")
		t.expect(r.focused == "Again", "a gamepad's selection lands on Again when it opens")
	end)
	t.test("gated motion settles every beat at once", function()
		local r = rig(false)
		r.card.play(RESULT, { again = function() end, leave = function() end })
		t.expect(r.find("Score").Text == "fmt12480", "final score at once")
		t.expect(r.find("Star1").Text == "★", "lit without the pop")
		t.expect(r.gained[1] == "Breeze:40", "rewards land without the flight")
		t.expect(r.queues == 0, "no delayed beats when motion is gated")
	end)
	t.test("a bare done hides stamp, rank and chips", function()
		local r = rig(true)
		r.card.play({
			id = "dive",
			outcome = "done",
			score = 10,
			stars = 0,
			best = 10,
			newBest = false,
			rewards = {},
			xp = 0,
			level = 1,
		}, { again = function() end, leave = function() end })
		t.expect(r.find("Outcome").Text == "Nice run", "done title")
		t.expect(r.find("Star1").Text == "☆", "no stars lit")
		t.expect(
			not r.find("NewBest").Visible and not r.find("Rank").Visible,
			"stamp and rank hidden"
		)
		t.expect(not r.find("Reward1").Visible and #r.gained == 0, "no chips, no flight")
		t.expect(not r.find("Grade").Visible, "no grade line either")
	end)
	t.test("a game's grade line renders under the outcome", function()
		local r = rig(true)
		local res = table.clone(RESULT)
		res.grade = "Perfect flare!" -- the dive's flare grade, rendered by DiveTutor
		r.card.play(res, { again = function() end, leave = function() end })
		t.expect(
			r.find("Grade").Visible and r.find("Grade").Text == "Perfect flare!",
			"the grade line"
		)
		t.expect(r.find("Outcome").Text == "Victory!", "the outcome still shows")
	end)
	t.test("landscape splits stars + score left, the rest right", function()
		local r = rig(true, { landscape = true })
		t.expect(
			r.find("Stars").Parent.Name == "Left" and r.find("ScoreRow").Parent.Name == "Left",
			"stars and score in the left column"
		)
		t.expect(
			r.find("Rewards").Parent.Name == "Right" and r.find("Buttons").Parent.Name == "Right",
			"rewards and buttons in the right column"
		)
		t.expect(r.find("Split").Parent == r.find("Stars").Parent.Parent.Parent, "split mounts")
	end)
end
