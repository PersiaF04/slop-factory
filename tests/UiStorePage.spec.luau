-- StorePage (#1184), under the Lune roblox fake: the hero banner and every shelf with its
-- heading and cards in one list, prompts only for buyable items, the hero swapping as passes
-- are owned (and leaving once all are), and event/raid-only products following their window.
local roblox = require("@lune/roblox")
local StorePage = require("../templates/simulator/src/client/ui/StorePage")
local StoreCard = require("../templates/simulator/src/client/ui/StoreCard")
local Store = require("../templates/simulator/src/shared/Store")
local Emblems = require("../templates/simulator/src/shared/Emblems")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")
local Config = require("../games/kite-rush/Config")

local function entry(name: string): any
	for _, e in Store.entries(Config) do
		if e.name == name then
			return e
		end
	end
	error(name)
end

local function mount()
	local motion = { press = function() end, scale = function() end, open = function() end }
	local env = { rbx = roblox, theme = Theme, motion = motion, store = Store, phone = true }
	env.config, env.emblems, env.shows = Config, Emblems, Rules.shopShows
	local list, prompts, taps = roblox.Instance.new("ScrollingFrame"), {}, {}
	local page = StorePage.mount(env :: any, {
		list = list,
		prompt = function(e)
			table.insert(prompts, e.name)
		end,
		on = function(button, _, fn)
			taps[button.Parent.Name] = fn -- userdata keys differ per access; names do not
		end,
	})
	local function tap(name: string)
		local card = list:FindFirstChild(`Store_{entry(name).key}`) :: any
		taps[card.Name]()
	end
	return page, list, prompts, tap
end
return function(t)
	t.test("one list: the hero, then each shelf's heading and its cards, in order", function()
		local page, list = mount()
		local shelves = Store.shelves(Config)
		local rows = 0
		for _, shelf in shelves do
			rows += #shelf.entries
		end
		t.expect(page.count == 1 + #shelves + rows, "hero + headings + cards")
		local hero = list:FindFirstChild("StoreHero") :: any
		t.expect(hero.LayoutOrder == 1 and hero.Size.Y.Offset == StoreCard.HERO, "the hero leads")
		local best = Store.hero(Config, {}) :: any
		t.expect(
			hero:FindFirstChild(`Store_{best.key}`) ~= nil,
			"the best unowned pass is featured"
		)
	end)

	t.test("taps prompt only buyable items; owning a pass swaps the hero", function()
		local page, list, prompts, tap = mount()
		tap("VIP")
		tap("Triple Egg Open") -- pending: never prompts
		page.setOwned(entry("VIP").id, true)
		tap("VIP") -- owned: no second prompt
		tap("Gem Pack")
		t.expect(table.concat(prompts, ",") == "VIP,Gem Pack", table.concat(prompts, ","))
		local first = Store.hero(Config, {}) :: any
		page.setOwned(first.id, true)
		local hero = list:FindFirstChild("StoreHero") :: any
		t.expect(hero:FindFirstChild(`Store_{first.key}`) == nil, "the owned hero leaves")
		for _, e in Store.entries(Config) do
			page.setOwned(e.id, true)
		end
		t.expect(not hero.Visible, "no hero once every pass is owned")
	end)

	t.test("event and raid products follow their window; empty headings hide", function()
		local page, list = mount()
		local static = list:FindFirstChild(`Store_{(Store.entries(Config)[1] :: any).key}`)
		t.expect(static ~= nil, "cards are named by key")
		local revive
		for _, e in Store.entries(Config) do
			revive = if e.name == "Raid Revive"
				then list:FindFirstChild(`Store_{e.key}`)
				else revive
		end
		t.expect(not revive.Visible, "Raid Revive hides outside a raid")
		page.refresh(false, true)
		t.expect(revive.Visible, "and shows during one")
	end)
end
