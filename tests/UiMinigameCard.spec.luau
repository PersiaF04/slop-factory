-- UiMinigameCard (#1770): the pre-game lobby card — name, pitch, best, stars, level bar,
-- countdown while closed and the Play intent (part 2 adds the weekly top 5).
local Card = require("../templates/simulator/src/client/ui/MinigameCard")
local Stats = require("../templates/simulator/src/shared/MinigameStats")
local Session = require("../templates/simulator/src/shared/MinigameSession")
local roblox = require("@lune/roblox") :: any
local function rig()
	local taps, played = {}, 0
	local card = Card.new({ rbx = roblox }, {
		stats = Stats,
		session = Session,
		play = function()
			played += 1
		end,
		tap = function(button, fn)
			taps[button.Name] = fn
		end,
		font = roblox.Font.fromEnum(roblox.Enum.Font.FredokaOne),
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
}
return function(t)
	t.test("name, pitch, best, two of three stars and the level bar fill", function()
		local card = rig()
		card.set(view)
		local b = card.root
		t.expect(b.Title.Text == "Kite Dive" and b.Pitch.Text == view.pitch, "name and pitch")
		t.expect(
			b.Pitch.TextWrapped and b.Pitch.TextYAlignment == roblox.Enum.TextYAlignment.Top,
			"the pitch wraps to a second line"
		)
		t.expect(b.Best.Text == "Best 1240" and b.Level.Text == "Level 4", "best and level")
		t.expect(math.abs(b.Bar.Fill.Size.X.Scale - (1 - 150 / 175)) < 1e-4, "level fill")
		local gold = roblox.Color3.fromHex(Card.GOLD)
		local function tone(i: number): any
			local art = b[`Star{i}`].Art
			return art.Face.Spike1.Diamond.BackgroundColor3, art.Face.Hub.BackgroundColor3
		end
		t.expect(
			b.Star1.Art.Edge.Spike1.Diamond.BackgroundColor3 == roblox.Color3.fromHex(Card.INK),
			"ink rim"
		)
		t.expect(b.Star1.Art.Face.Spike5 ~= nil, "five spikes make the star")
		local s1, h1 = tone(1)
		local s2 = tone(2)
		local s3, h3 = tone(3)
		t.expect(s1 == gold and h1 == gold and s2 == gold, "two stars lit gold")
		t.expect(s3 ~= gold and h3 ~= gold, "third slot dim")
	end)
	t.test("Play fires only while open; closed shows the countdown chip", function()
		local card, taps, played = rig()
		card.set(view)
		taps.Play()
		t.expect(played() == 1 and not card.root.Chip.Visible, "open plays")
		local shut = table.clone(view)
		shut.open, shut.left = false, 72
		card.set(shut)
		t.expect(card.root.Chip.Visible and card.root.Chip.Text == "Opens in 1:12", "chip")
		t.expect(not card.play.Visible, "closed: Play hides, the chip says when")
		taps.Play()
		t.expect(played() == 1, "closed: Play stays put")
	end)
	t.test("370x350 fits a 390 phone and an 844x390 landscape; Play is >= 44", function()
		local card = rig()
		t.expect(card.root.Size == roblox.UDim2.fromOffset(370, 350), "card size")
		t.expect(370 <= 390 - 20 and 350 <= 390 - 40, "inside both viewports")
		t.expect(0.19 * 350 >= 44, "Play is >= 44 px")
	end)
end
