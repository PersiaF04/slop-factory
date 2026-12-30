-- DailyCard's streak row (#1756): the flame lit while protected, today's claim or tomorrow's
-- preview, a Claim tap that sends the intent only while ready, and the slam when a claim lands.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local DailyPick = require("../templates/simulator/src/shared/DailyPick")
local Rules = require("../templates/simulator/src/shared/Rules")
local DailyCard = require("../templates/simulator/src/client/ui/DailyCard")

local WEEK = { 500, 500, 1000, 1000, 1500, 1500, 2500 }

local function rig()
	local state = { claims = 0, scales = {}, taps = {} }
	local parent = roblox.Instance.new("Frame")
	local card = DailyCard.new({
		rbx = roblox,
		Theme = Theme,
		DailyPick = DailyPick,
		phone = true,
		parent = parent,
		motion = {
			press = function() end,
			scale = function(gui, name)
				table.insert(state.scales, `{gui.Name}:{name}`)
			end,
		},
		tap = function(button, fn)
			state.taps[button.Name] = fn
		end,
		onClaim = function()
			state.claims += 1
		end,
		abbreviate = Rules.abbreviate,
	})
	local row = card.streakRow
	local btn = row:FindFirstChild("Claim") :: any
	return card, state, row, btn
end

return function(t)
	t.test("a ready view shows today's reward and a live Claim", function()
		local card, state, row, btn = rig()
		card.streak({ ready = true, day = 3, reward = 1000, rewards = WEEK, freezes = 1 })
		t.expect((row:FindFirstChild("Day") :: any).Text == "Streak day 3", "the streak day")
		t.expect(
			(row:FindFirstChild("Next") :: any).Text == "Today: +1.0K",
			"today's reward, abbreviated"
		)
		t.expect(btn.Active and btn.Text == "Claim", "the button offers the claim")
		state.taps.Claim()
		t.expect(state.claims == 1, "the tap sent the claim intent")
	end)

	t.test("a claimed view previews tomorrow's reward and blocks the button", function()
		local card, state, row, btn = rig()
		card.streak({ ready = false, day = 3, rewards = WEEK, nextAt = 1e9, freezes = 1 })
		t.expect(
			(row:FindFirstChild("Next") :: any).Text == "Tomorrow: +1.0K",
			"day 4's reward previews"
		)
		t.expect(not btn.Active and btn.Text == "Claimed", "nothing left to claim")
		state.taps.Claim()
		t.expect(state.claims == 0, "a spent claim fires nothing")
	end)

	t.test("a claim that lands slams the row and pulses the flame", function()
		local card, state = rig()
		card.streak({ ready = true, day = 3, reward = 1000, rewards = WEEK, freezes = 1 })
		t.expect(#state.scales == 0, "no juice on a first paint")
		card.streak({ ready = false, day = 3, rewards = WEEK, nextAt = 1e9, freezes = 1 })
		t.expect(
			table.find(state.scales, "Streak:slam") ~= nil
				and table.find(state.scales, "Flame:pulse") ~= nil,
			"the claim's animation"
		)
	end)

	t.test("an unprotected streak burns out the flame", function()
		local card = rig()
		card.streak({ ready = false, day = 2, rewards = WEEK, freezes = 0 })
		local flame = card.streakRow:FindFirstChild("Flame") :: any
		local part = flame:FindFirstChild("Flame1"):FindFirstChild("Bulb")
		t.expect(
			part.BackgroundColor3 ~= roblox.Color3.fromHex(Theme.base.accent),
			"cold paper when unprotected"
		)
		card.streak({ ready = false, day = 2, rewards = WEEK, freezes = 1 })
		t.expect(part.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent), "lit again")
	end)
end
