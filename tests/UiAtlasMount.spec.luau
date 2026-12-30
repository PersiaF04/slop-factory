-- UiAtlasMount (#1756 E2): the Sky Atlas card paints from AtlasSync, a tapped open node shows
-- its level card, and Play sends only the level number, then folds the card away.
local AtlasEpisodes = require("../templates/simulator/src/shared/AtlasEpisodes")
local AtlasMount = require("../templates/simulator/src/client/ui/AtlasMount")
local Config = require("../games/kite-rush/Config")
local MinigameList = require("../templates/simulator/src/shared/MinigameList")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

return function(t)
	t.test("sync paints, a node opens its level card, Play fires the level", function()
		local taps, played, hello, sync = {}, {}, 0, nil
		local card, body, list = roblox.Instance.new("Frame"), roblox.Instance.new("Frame"), nil
		body.Parent, list = card, roblox.Instance.new("ScrollingFrame")
		list.Parent = body
		local ui = AtlasMount.mount({ rbx = roblox }, { card = card, list = list }, {
			Theme = Theme,
			Atlas = AtlasEpisodes.new(Config.atlas),
			list = MinigameList,
			abbreviate = Rules.abbreviate,
			tap = function(b, f)
				taps[#taps + 1] = { b = b, f = f }
			end,
			size = function()
				return 390, 844
			end,
			play = function(n)
				table.insert(played, n)
			end,
			hello = function()
				hello += 1
			end,
			synced = function(fn)
				sync = fn
			end,
		})
		local function press(name: string)
			for _, p in taps do
				if p.b.Name == name then
					return p.f()
				end
			end
			error(`no {name}`)
		end
		t.expect(hello == 1 and not list.Visible and ui.map.root.Parent == body, "map fills")
		sync({ at = 3, stars = { ["1"] = 3, ["2"] = 1 } })
		press("Lv2")
		t.expect(ui.card.root.Visible, "the level card opens")
		t.expect(ui.card.root.Stars.Text == "★☆☆", ui.card.root.Stars.Text)
		press("Play")
		t.expect(played[1] == 2 and not ui.card.root.Visible and not card.Visible, "played 2")
		press("Lv5") -- locked: no card
		t.expect(not ui.card.root.Visible and #played == 1, "a locked node does nothing")
	end)
end
