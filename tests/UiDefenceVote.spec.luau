-- DefenceVote spec (#1893 L5's client half): one tile per ORDER map with its name and
-- live count, a tap votes through d.vote(id), the pick rides a premium fill, the clock
-- counts down, render(nil) hides. The spec fakes a three-map ORDER.
local Theme = require("../templates/simulator/src/shared/Theme")
local DefenceVote = require("../templates/simulator/src/client/ui/DefenceVote")
local roblox = require("@lune/roblox") :: any

local MAPS = {
	ORDER = { "meadow", "cliff", "fort" },
	MAPS = {
		meadow = { name = "Meadow Quilt" },
		cliff = { name = "Storm Cliff" },
		fort = { name = "Fortress Approach" },
	},
}
local function mount(taps: { [string]: () -> () }, voted: { any })
	return DefenceVote.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		layer = roblox.Instance.new("Frame"),
		Fit = { apply = function() end },
		slot = {},
		maps = MAPS,
		phone = true,
		vote = function(id)
			table.insert(voted, id)
		end,
		bind = function(b, fn)
			taps[b.Name] = fn
		end,
	})
end

return function(t)
	t.test("a tile per ORDER map, live counts and the clock", function()
		local taps, voted = {}, {}
		local api = mount(taps, voted)
		local card = api.root.Card
		t.expect(card.Tilemeadow.MapName.Text == "Meadow Quilt", "tile names the map")
		t.expect(card.Tilefort.MapName.Text == "Fortress Approach", "every ORDER id tiles")
		api.render({ votes = { meadow = 3, cliff = 1 }, left = 9 })
		t.expect(api.root.Visible, "the sheet shows while the vote is open")
		t.expect(
			card.Tilemeadow.Count.Text == "3" and card.Tilecliff.Count.Text == "1",
			"live counts"
		)
		t.expect(card.Tilefort.Count.Text == "0", "an unvoted map reads 0")
		t.expect(card.Clock.Text == "0:09", "the vote clock counts down")
		api.render(nil)
		t.expect(not api.root.Visible, "render(nil) hides")
	end)

	t.test("a tap votes and the pick rides premium", function()
		local taps, voted = {}, {}
		local api = mount(taps, voted)
		taps.Tilecliff()
		t.expect(voted[1] == "cliff", "the tap sends the map id")
		local card = api.root.Card
		api.render({ votes = {}, mine = "cliff", left = 4 })
		local premium = roblox.Color3.fromHex(Theme.base.premium)
		local kraft = roblox.Color3.fromHex(Theme.base.kraft)
		t.expect(card.Tilecliff.BackgroundColor3 == premium, "my pick turns premium")
		t.expect(card.Tilemeadow.BackgroundColor3 == kraft, "the rest stay kraft")
	end)
end
