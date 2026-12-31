-- UiShopPolish (#1756): tab underline, Robux-token price chips, one Best Value ribbon.
local roblox = require("@lune/roblox")
local ShopPanel = require("../templates/simulator/src/client/ui/ShopPanel")
local ShopTabs = require("../templates/simulator/src/shared/ShopTabs")
local StorePage = require("../templates/simulator/src/client/ui/StorePage")
local StoreCard = require("../templates/simulator/src/client/ui/StoreCard")
local Store = require("../templates/simulator/src/shared/Store")
local Emblems = require("../templates/simulator/src/shared/Emblems")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")
local Config = require("../games/kite-rush/Config")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")

local function env() -- the store env under the Lune fake
	return {
		rbx = roblox,
		theme = Theme,
		store = Store,
		phone = true,
		motion = { press = function() end, scale = function() end, open = function() end },
	}
end

local function entry(name: string): any
	for _, e in Store.entries(Config) do
		if e.name == name then
			return e
		end
	end
	error(name)
end

return function(t)
	t.test("the open tab wears a chalk underline that follows taps", function()
		local card, taps = roblox.Instance.new("Frame"), {}
		local list = roblox.Instance.new("ScrollingFrame")
		list.Parent = card
		roblox.Instance.new("UIPadding").Parent = list
		local noop = function() end
		ShopPanel.mount({ rbx = roblox, motion = { scale = noop, press = noop, tween = noop } }, {
			list = list,
			rules = ShopTabs,
			tokens = Theme,
			Font = roblox.Font,
			phone = true,
			on = function(b, n, f)
				if n == "Activated" then
					taps[b.Name] = f
				end
			end,
		})
		local strip = card.ShopTabs
		local function under(name: string)
			return strip[name].TabLine.Visible
		end
		t.expect(under("upgrades") and strip.upgrades.TabLine:IsA("Frame"), "Upgrades underlined")
		t.expect(not under("eggs") and not under("zones") and not under("boosts"), "rest bare")
		taps.eggs()
		t.expect(under("eggs") and not under("upgrades"), "it moves to Eggs")
		local s = Fit.SCREENS.landscape -- safe-area fit: the shop card is the panel slot
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.panel, area)
		local inside = r.x >= area.x and r.x + r.width <= area.x + area.width
		t.expect(
			inside and r.y >= area.y and r.y + r.height <= area.y + area.height,
			"in safe area"
		)
		t.expect(ShopPanel.TAB_HEIGHT >= 44, "tabs over the touch floor")
	end)

	t.test("price chips carry the Robux token only beside a real price", function()
		local e = env()
		local pack = StoreCard.row(e, entry("Gem Pack"), Emblems.gems)
		t.expect(pack.buy.Text == "R$ 49", "the price on the chip")
		local icon = pack.buy:FindFirstChild("RobuxIcon")
		t.expect(icon and icon:IsA("Frame") and icon.Visible, "a frame token, no asset")
		t.expect(pack.buy:FindFirstChildOfClass("UIPadding") ~= nil, "text clears the icon")
		local soon = StoreCard.row(e, entry("Triple Egg Open"), Emblems.skip) -- still id 0
		t.expect(not soon.buy.RobuxIcon.Visible, "Soon carries no token")
		local vip = StoreCard.row(e, entry("VIP"), Emblems.vip)
		vip.set(true)
		t.expect(not vip.buy.RobuxIcon.Visible and vip.buy.Text == Store.TEXT.owned, "Owned")
	end)

	t.test("one Best Value ribbon, on the pack with the most per Robux", function()
		local best = Store.bestValue(Config) :: any
		t.expect(best.name == "Static Pack", "2500 Static for R$49 wins the ratio")
		local e = env()
		e.config, e.emblems, e.shows = Config, Emblems, Rules.shopShows
		local list = roblox.Instance.new("ScrollingFrame")
		StorePage.mount(e :: any, { list = list, prompt = function() end, on = function() end })
		local tagged = {}
		for _, node in list:GetDescendants() do
			if node.Name == "BestValue" then
				table.insert(tagged, node.Parent.Name)
			end
		end
		t.expect(#tagged == 1 and tagged[1] == `Store_{best.key}`, "only that pack wears it")
		t.expect(list[tagged[1]].BestValue.Text == Store.TEXT.bestValue, "the ribbon text")
		local function pack(n: number, flag: boolean?)
			local p: any = { id = n, name = `P{n}`, price = 10, grant = { amount = n } }
			p.grant.currency, p.bestValue = "Gems", flag
			return p
		end
		local cfg = { monetization = { passes = {}, products = { pack(100), pack(50, true) } } }
		t.expect((Store.bestValue(cfg) :: any).name == "P50", "a flag beats the bigger ratio")
	end)
end
