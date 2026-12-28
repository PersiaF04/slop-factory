local Theme = require("../templates/simulator/src/shared/Theme")
local List = require("../templates/simulator/src/shared/MinigameList")
local Rules = require("../templates/simulator/src/shared/Rules")
local Atlas = require("../templates/simulator/src/shared/Atlas")
local Card = require("../templates/simulator/src/client/ui/AtlasLevelCard")
local roblox = require("@lune/roblox") :: any

local function mount(noIcon)
	local tapped = {}
	local api = Card.new({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		Atlas = Atlas,
		list = List,
		abbreviate = Rules.abbreviate,
		icon = not noIcon and function()
			return roblox.Instance.new("Frame")
		end or nil,
		tap = function(b, f)
			tapped[b.Name] = f
		end,
		layer = roblox.Instance.new("Frame"),
	})
	return {
		api = api,
		press = function(n)
			tapped[n]()
		end,
	}
end
return function(t)
	t.test("kind ribbon, goal line and star bars paint from set()", function()
		local m = mount()
		local v = m.api.root
		local boss = Atlas.level(15, 7)
		m.api.set(boss, { stars = 2, held = 0 })
		t.expect(v.Ribbon.Visible and v.Ribbon.Text == "BOSS", "boss ribbon")
		t.expect(
			v.Ribbon.Position.X.Scale + v.Ribbon.Size.X.Scale < 0.95,
			"the ribbon clears the edge"
		)
		t.expect(v.Lv.Text == "Lv 15", "level number")
		t.expect(v.Goal.Text == boss.goal.text, "goal line")
		t.expect(v.Stars.Text == "★★☆", "two lit stars")
		t.expect(v.Bars.Text:match("^★ "), "star bars line")
		m.api.set(Atlas.level(1, 7), { stars = 0, held = 0 })
		t.expect(not v.Ribbon.Visible, "plain levels get no ribbon")
		m.api.set(Atlas.level(12, 7), { stars = 0, held = 0 })
		t.expect(v.Ribbon.Visible and v.Ribbon.Text == "BONUS", "bonus ribbon")
		mount(true).api.set(boss, { stars = 0, held = 0 }) -- no icon dep: set() must not throw
	end)
	t.test("friends' best hides empty and fills up to three rows", function()
		local m = mount()
		local v = m.api.root.Friends
		m.api.set(Atlas.level(3, 1), { stars = 0, held = 0, friends = {} })
		for _, g in v:GetChildren() do
			t.expect(not g.Visible, "no friends: every row hidden")
		end
		m.api.set(Atlas.level(3, 1), {
			stars = 0,
			held = 0,
			friends = { { name = "Mothra", score = 1200 }, { name = "Pip", score = 400 } },
		})
		local shown = 0
		for _, g in v:GetChildren() do
			if g.Visible then
				shown += 1
			end
		end
		t.expect(shown == 2, "two rows fill")
		t.expect(v.Row1:FindFirstChild("Name").Text == "Mothra", "first row's name")
		t.expect(
			v.Row1:FindFirstChild("Disc") and v.Row1.Disc.Rank.Text == "1",
			"rows wear the board's rank discs"
		)
		local edge = v.Row1:FindFirstChildOfClass("UIStroke")
		t.expect(
			edge and edge.Color == roblox.Color3.fromHex(Theme.base.kraft),
			"kraft-brown hairlines"
		)
		m.api.set(Atlas.level(3, 1), {
			stars = 0,
			held = 0,
			friends = { { name = "You", score = 800, me = true } },
		})
		t.expect(
			v.Row1.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium),
			"the player's own row wears the gold wash"
		)
	end)
	t.test(
		"Play fires onPlay, the reward previews 3 stars, and fit() covers both phones",
		function()
			local m = mount()
			local fired = false
			m.api.onPlay(function()
				fired = true
			end)
			m.api.set(Atlas.level(5, 1), { stars = 0, held = 0 })
			t.expect(m.api.root.Reward.Text:match("^%+%S+ Breeze$") ~= nil, "reward preview")
			m.press("Play")
			t.expect(fired, "Play fired")
			m.api.fit(390, 844)
			t.expect(m.api.root.Size.X.Offset <= 344 + 24, "portrait card fits the phone")
			m.api.fit(844, 390)
			local sz = m.api.root.Size
			t.expect(sz.X.Offset <= 560 and sz.Y.Offset <= 390, "landscape card fits")
		end
	)
end
