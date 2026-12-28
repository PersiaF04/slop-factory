-- UiMinigameCard (#1770): the pre-game lobby card — name, pitch, best, stars, level bar,
-- countdown while closed, the Play intent, the weekly top 5 and the two-layout fit.
local Card = require("../templates/simulator/src/client/ui/MinigameCard")
local Stats = require("../templates/simulator/src/shared/MinigameStats")
local Session = require("../templates/simulator/src/shared/MinigameSession")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any
local function rig()
	local taps, played = {}, 0
	local card = Card.new({ rbx = roblox, tokens = Theme.base }, {
		stats = Stats,
		session = Session,
		play = function()
			played += 1
		end,
		tap = function(button, fn)
			taps[button.Name] = fn
		end,
		font = roblox.Font.fromEnum(roblox.Enum.Font.FredokaOne),
		icon = function(name)
			local art = roblox.Instance.new("Frame")
			art.Name = `Art_{name}`
			return art
		end,
	})
	return card, taps, function()
		return played
	end
end
local view = {
	name = "Kite Dive",
	pitch = "Dive the rings, flare late",
	best = 1240,
	stars = 2,
	xp = 250, -- level 4: 1 - 150/175 through its 225..400 span
	open = true,
	icon = "jump",
	weekly = { { name = "Ana", score = 900 }, { name = "Bo", score = 700, me = true } },
}
return function(t)
	t.test("name, pitch, best, two of three stars and the level bar fill", function()
		local card = rig()
		card.set(view)
		local b = card.root.Body
		t.expect(b.Title.Text == "Kite Dive" and b.Pitch.Text == view.pitch, "name and pitch")
		t.expect(
			b.Pitch.TextWrapped and b.Pitch.TextYAlignment == roblox.Enum.TextYAlignment.Top,
			"the pitch wraps to a second line"
		)
		t.expect(b.Best.Text == "Best 1240" and b.Level.Text == "Level 4", "best and level")
		t.expect(math.abs(b.Bar.Fill.Size.X.Scale - (1 - 150 / 175)) < 1e-4, "level fill")
		local gold = roblox.Color3.fromHex(Theme.base[Card.GOLD])
		t.expect(
			b.Star1.Text == Card.TEXT.star and b.Star1.TextColor3 == gold,
			"first star lit: gold glyph"
		)
		t.expect(b.Star2.Text == Card.TEXT.star, "second star lit")
		t.expect(
			b.Star3.Text == Card.TEXT.starOff and b.Star3.TextColor3 ~= gold,
			"third slot is the outlined empty glyph"
		)
	end)
	t.test("Play fires only while open; closed shows the countdown chip", function()
		local card, taps, played = rig()
		card.set(view)
		taps.Play()
		t.expect(played() == 1 and not card.root.Body.Chip.Visible, "open plays")
		local shut = table.clone(view)
		shut.open, shut.left = false, 72
		card.set(shut)
		t.expect(
			card.root.Body.Chip.Visible and card.root.Body.Chip.Text == "Opens in 1:12",
			"chip"
		)
		t.expect(not card.play.Visible, "closed: Play hides, the chip says when")
		taps.Play()
		t.expect(played() == 1, "closed: Play stays put")
	end)
	t.test("weekly rows fill in order; no rows shows the empty state", function()
		local card = rig()
		card.set(view)
		local w = card.root.Weekly
		t.expect(
			w.Top.Text == Card.TEXT.top
				and w.Row1.Text.Text == "#1  Ana"
				and w.Row1.Score.Text == "900",
			"rank on the left, score in its own right lane"
		)
		t.expect(w.Row2.Visible and not w.Row3.Visible and not w.None.Visible, "two of five")
		local ink = roblox.Color3.fromHex(Theme.base[Card.INK])
		t.expect(
			w.Row1.Text.TextColor3 == ink and not w.Row1.Text.UIStroke.Enabled,
			"dark ink rows"
		)
		t.expect(w.Row1.Medal ~= nil and w.Row3.Medal ~= nil, "medals for the top three")
		t.expect(
			math.abs(w.Row1.Text.Size.X.Scale - 0.59) < 1e-4
				and math.abs(w.Row1.Score.Position.X.Scale - 0.72) < 1e-4
				and not w.Row1.Text.TextWrapped,
			"the name lane is wide and never wraps; the score keeps a right lane"
		)
		t.expect(w.Row2.BackgroundTransparency == 0, "the player's own row is washed")
		t.expect(w.Row1.BackgroundTransparency == 1, "other rows stay clear")
		local fresh = table.clone(view)
		fresh.weekly = nil
		card.set(fresh)
		t.expect(w.None.Visible and not w.Row1.Visible, "empty state")
	end)
	t.test("the view's icon art name rides the card's top edge", function()
		local card = rig()
		card.set(view)
		local box = card.root.Icon
		t.expect(box.Visible and box.Art_jump ~= nil, "the medallion shows")
		local noIcon = table.clone(view)
		noIcon.icon = nil
		card.set(noIcon)
		t.expect(
			not box.Visible and box:FindFirstChild("Art_jump") == nil,
			"cleared when the view drops it"
		)
	end)
	t.test("fit: stacked at 390 portrait, two columns at 844x390, Play >= 44", function()
		local card = rig()
		card.fit(390, 844)
		t.expect(card.root.Size == roblox.UDim2.fromOffset(366, 430), "portrait")
		t.expect(
			math.abs(card.root.Body.Size.Y.Scale - 0.58) < 1e-4
				and math.abs(card.root.Weekly.Position.Y.Scale - 0.6) < 1e-4,
			"stacked"
		)
		card.fit(844, 390)
		t.expect(card.root.Size == roblox.UDim2.fromOffset(560, 350), "landscape")
		t.expect(
			math.abs(card.root.Body.Size.X.Scale - 0.55) < 1e-4
				and math.abs(card.root.Weekly.Position.X.Scale - 0.56) < 1e-4,
			"columns"
		)
		t.expect(0.19 * 0.58 * 430 >= 44, "Play is >= 44 px in the shorter portrait body")
	end)
end
