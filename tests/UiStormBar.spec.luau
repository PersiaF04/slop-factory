-- StormBar spec (#1830 P3): warn counts down with one rumble; fight paints the heading,
-- phase pips, the HP number on its track and the hit/crit chips; a crit tick flashes
-- premium; stunned goes close-red; the burst card shows a huge rank plus orbs + icon;
-- calm and nil hide it all.
local StormBreaker = require("../templates/simulator/src/shared/StormBreaker")
local Theme = require("../templates/simulator/src/shared/Theme")
local StormBar = require("../templates/simulator/src/client/ui/StormBar")
local roblox = require("@lune/roblox") :: any

local FIGHT_AT = StormBreaker.EVERY - StormBreaker.FIGHT
local WARN_AT = FIGHT_AT - StormBreaker.WARN

local function mountBar(shakes: { string }, withIcon: boolean?)
	return StormBar.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		layer = roblox.Instance.new("Frame"),
		Fit = { apply = function() end },
		slot = {},
		storm = StormBreaker,
		fmt = function(n)
			return tostring(n)
		end,
		icon = withIcon and function()
			return roblox.Instance.new("Frame")
		end or nil,
		juice = {
			shake = function(kind)
				table.insert(shakes, kind)
			end,
		},
	})
end

return function(t)
	t.test("warn counts down and rumbles once; calm and nil hide", function()
		local shakes = {}
		local api = mountBar(shakes)
		api.render({ now = WARN_AT + 6 }) -- 24 s of warn left
		local v = api.root
		t.expect(v.Visible, "warn shows the bar")
		t.expect(v.Card.Warn.Text == "Storm incoming 0:24", "warn: " .. v.Card.Warn.Text)
		t.expect(not v.Card.Fight.Visible, "no fight paint in warn")
		t.expect(#shakes == 1 and shakes[1] == "boss", "one rumble")
		api.render({ now = WARN_AT + 7 })
		t.expect(#shakes == 1, "no second rumble while warn holds")
		api.render({ now = 10 }) -- calm
		t.expect(not v.Visible, "calm hides the bar")
		api.render({ now = WARN_AT + 8 })
		t.expect(#shakes == 2, "a new warn rumbles again")
		api.render(nil)
		t.expect(not v.Visible, "render(nil) hides it all")
	end)

	t.test("fight: heading, pips, HP on the track, chips and notches", function()
		local api = mountBar({})
		local hp = { left = 560, max = StormBreaker.hp(4) } -- 1120: share .5 = phase 2
		api.render({ now = FIGHT_AT + 12, hp = hp, hits = 34, crits = 9 })
		local card = api.root.Card.Fight
		t.expect(card.Title.Text == "STORM", "title: " .. card.Title.Text)
		t.expect(card.Phase.Text == "Phase 2" and card.Clock.Text == "1:18", "phase + clock")
		t.expect(card.Pip1.Size.X.Offset >= 12, "12 px pips")
		t.expect(
			card.Pip1.BackgroundTransparency == 0 and card.Pip3.BackgroundTransparency > 0,
			"two pips lit"
		)
		t.expect(
			card.Pip1.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent),
			"lit pip is accent"
		)
		t.expect(card.Track.Fill.Size.X.Scale == 0.5, "fill: " .. card.Track.Fill.Size.X.Scale)
		t.expect(card.Track.Hp.Text == "560/1120", "hp: " .. card.Track.Hp.Text)
		t.expect(card.Track.Size.Y.Offset == 22, "22 px track")
		local n1, n2 = card.Track:FindFirstChild("Notch1"), card.Track:FindFirstChild("Notch2")
		t.expect(
			n1 and n2 and n1.Position.X.Scale > 0.66 and n2.Position.X.Scale > 0.33,
			"phase notches at 2/3 and 1/3"
		)
		t.expect(
			card.Hits.HitsText.Text == "hits 34" and card.Crits.CritsText.Text == "crits 9",
			"chips: " .. card.Hits.HitsText.Text
		)
		t.expect(not api.root.Card.Warn.Visible, "no warn paint in fight")
	end)

	t.test("crit ticks flash premium; stunned goes close", function()
		local api = mountBar({}, true)
		local hp = { left = 560, max = StormBreaker.hp(4) }
		local gold = roblox.Color3.fromHex(Theme.base.premium)
		api.render({ now = FIGHT_AT + 12, hp = hp, hits = 34, crits = 9 })
		local card = api.root.Card.Fight
		t.expect(card.Crits.CritsText.TextColor3 ~= gold, "first paint isn't a tick")
		api.render({ now = FIGHT_AT + 13, hp = hp, hits = 36, crits = 10 })
		t.expect(card.Crits.CritsText.TextColor3 == gold, "the crit tick paints gold")
		api.render({ now = FIGHT_AT + 14, hp = hp, hits = 36, crits = 10 })
		t.expect(card.Crits.CritsText.TextColor3 ~= gold, "the flash lapses")
		api.render({
			now = FIGHT_AT + 15,
			hp = hp,
			hits = 36,
			crits = 10,
			stunUntil = FIGHT_AT + 16.5,
		})
		t.expect(card.Hits.HitsText.Text == "Stunned!", "stun line")
		t.expect(
			card.Track.Fill.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.close),
			"the fill goes close-red while stunned"
		)
		api.render({ now = FIGHT_AT + 17, hp = hp, hits = 36, crits = 10 })
		t.expect(
			card.Track.Fill.BackgroundColor3 ~= roblox.Color3.fromHex(Theme.base.close),
			"stun lifts"
		)
		local orbs = StormBreaker.split(2, { me = 45, you = 30 }).me
		api.render({ result = { rank = 3, players = 12, crits = 9, orbs = orbs } })
		local res = api.root.Card.Result
		t.expect(res.Visible and not card.Visible, "card replaces the bar")
		t.expect(res.Rank.Text == "#3" and res.Row.Orbs.Text == `+{orbs} orbs`, "rank + orbs")
		t.expect(
			res.Row.Orbs.AutomaticSize == roblox.Enum.AutomaticSize.X
				and res.Row.UIListLayout.Padding.Offset <= 6,
			"the orb hugs its count"
		)
		t.expect(res.Row.Orb ~= nil and res.Line.Text == "of 12 · 9 crits", "icon + line")
		t.expect(
			res.Rank.TextXAlignment == roblox.Enum.TextXAlignment.Center
				and res.Row.UIListLayout.HorizontalAlignment
					== roblox.Enum.HorizontalAlignment.Center,
			"the card centre-stacks"
		)
	end)
end
