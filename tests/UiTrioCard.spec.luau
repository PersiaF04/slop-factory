-- UiTrioCard (#888): the Daily Trio card draws the server's view: three goals, one Claim that
-- only lights when a rung waits, the reset clock and tomorrow's three; phone-first sizing.
local roblox = require("@lune/roblox") :: any
local Card = require("../templates/simulator/src/client/ui/TrioCard")
local DailyTrio = require("../templates/simulator/src/shared/DailyTrio")
local MinigameList = { TEXT = { rows = { { "race", "Sky Race" }, { "gust", "Starfall Catch" } } } }
local Theme = require("../templates/simulator/src/shared/Theme")

local function view(claimed: number, ready: boolean)
	return {
		claimed = claimed,
		ready = ready,
		nextAt = 3661,
		tomorrow = { "obby", "race" },
		rows = {
			{ id = "race", kind = "play", n = 1, got = 1, done = true },
			{ id = "catch", kind = "play", n = 2, got = 1, done = false },
			{ id = "obby", kind = "star", n = 1, got = 0, done = false },
		},
	}
end

return function(t)
	t.test("draws goals, the waiting rung, the clock and tomorrow", function()
		local claims, press = 0, nil
		local card = Card.new({
			tap = function(_, fn)
				press = fn
			end,
			rbx = roblox,
			Theme = Theme,
			DailyTrio = DailyTrio,
			list = MinigameList,
			phone = true,
			onClaim = function()
				claims += 1
			end,
			icon = function(id)
				local art = roblox.Instance.new("Frame")
				art.Name = `Icon_{id}`
				return art
			end,
		})
		t.expect(card.root.Name == "TrioCard" and not card.root.Visible, "hidden till sync")
		card.sync(nil, 0)
		t.expect(not card.root.Visible, "hidden until the server's view lands")
		card.sync(view(0, true), 0)
		t.expect(card.root.Visible and card.rows[1].game.Text == "Sky Race", "slot 1 name")
		t.expect(card.rows[1].score.Text == DailyTrio.TEXT.check, "a done slot")
		t.expect(card.rows[2].game.Text == "Starfall Catch", "catch reads its MinigameList row")
		t.expect(
			card.rows[2].goal.Text == "Play 2×" and card.rows[2].score.Text == "1/2",
			"play goal"
		)
		t.expect(
			card.rows[3].goal.Text == DailyTrio.TEXT.star and card.rows[3].score.Text == "0/1",
			"star goal"
		)
		t.expect(card.rows[1].seat:FindFirstChild("Icon_race") ~= nil, "slot 1 icon")
		t.expect(card.claim.Active and card.claim.Text == "Claim · +5 Gems", "rung 1 waits")
		press()
		t.expect(claims == 1, "Claim sends the intent")
		t.expect(card.timer.Text == "New trio in 01:01:01", "reset clock")
		t.expect(card.tomorrow.Text == "Tomorrow: obby · Sky Race", "tomorrow's three")
		card.sync(view(1, false), 61)
		t.expect(not card.claim.Active and card.claim.Text == "2 done · +10 Gems", "next rung")
		press()
		t.expect(claims == 1, "a dim Claim sends nothing")
		t.expect(card.timer.Text == "New trio in 01:00:00", "a tick with no new view keeps it")
		card.sync(view(3, false), 0)
		t.expect(card.claim.Text == DailyTrio.TEXT.done, "trio complete")
	end)
	t.test("phone first: Scale widths, 44pt rows and Claim, text never below 14", function()
		local card =
			Card.new({ rbx = roblox, Theme = Theme, DailyTrio = DailyTrio, tap = function() end })
		t.expect(
			card.root.Size.X.Scale == 1 and card.claim.Size.X.Scale < 1,
			"the reward bar is not full-bleed"
		)
		t.expect(card.claim.Size.Y.Offset >= 44 and card.rows[1].row.Size.Y.Offset >= 44, "44pt")
		local cap = card.root:FindFirstChild("PhonePanelCap")
		t.expect(cap and cap.MaxSize.X <= 360 and cap.MaxSize.Y <= 259, "phone panel bounds")
		local pad = card.body:FindFirstChildOfClass("UIPadding")
		local layout = card.body:FindFirstChildOfClass("UIListLayout")
		t.expect(pad and pad.PaddingLeft.Offset >= 13 and pad.PaddingTop.Offset >= 13, "edge inset")
		t.expect(layout and layout.Padding.Offset >= 9, "block gap")
		t.expect(card.body.AutomaticCanvasSize.Name == "Y", "scrolls inside when tall")
		for _, d in card.root:GetDescendants() do
			if d:IsA("UITextSizeConstraint") then
				t.expect(d.MinTextSize >= 14, d.Parent.Name)
			end
		end
	end)
end
