-- StoreCard (#1184), under the Lune roblox fake: a fixed row with fixed TextSizes, its emblem,
-- a 44 pt+ price button reading Owned / Soon / R$ on Theme colours, a badge that pulses once,
-- and the hero banner and shelf heading, with hero text at 4.5:1 on its gradient.
local roblox = require("@lune/roblox")
local UDim2 = roblox.UDim2
local StoreCard = require("../templates/simulator/src/client/ui/StoreCard")
local Store = require("../templates/simulator/src/shared/Store")
local Emblems = require("../templates/simulator/src/shared/Emblems")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../games/kite-rush/Config")

local function rig()
	local log = { pressed = 0, pulses = 0 }
	local motion = {
		press = function()
			log.pressed += 1
			return function() end
		end,
		scale = function(_, name: string)
			log.pulses += if name == "pulse" then 1 else 0
		end,
	}
	return { rbx = roblox, theme = Theme, motion = motion, store = Store, phone = true }, log
end
local function hex(c: any): string
	return string.format("#%02x%02x%02x", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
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
	t.test("a row: fixed height, emblem, fixed-size text and a pressable price button", function()
		local env, log = rig()
		local e = entry("VIP")
		local card = StoreCard.row(env, e, Emblems[e.emblem])
		t.expect(card.frame.Size == UDim2.new(1, 0, 0, StoreCard.ROW), "a fixed-height row")
		t.expect(card.frame:FindFirstChild("PaperIcon") ~= nil, "the emblem is drawn")
		for _, label in card.frame:GetDescendants() do
			if label:IsA("TextLabel") or label:IsA("TextButton") then
				t.expect(not label.TextScaled, `{label.Name}: never TextScaled`)
				t.expect(label.TextSize >= 14, `{label.Name}: 14 pt or more on a phone`)
			end
		end
		t.expect(card.buy.Size.Y.Offset >= 44 and log.pressed == 1, "a 44 pt button with press")
		t.expect(card.buy.Text == "R$ 299", "the Robux price")
		t.expect(hex(card.buy.BackgroundColor3) == Theme.base.buy, "green buy")
	end)

	t.test("owned passes wear the gold badge once; pending items read Soon", function()
		local env, log = rig()
		local e = entry("VIP")
		local card = StoreCard.row(env, e, Emblems[e.emblem])
		t.expect(not card.badge.Visible, "not owned yet")
		card.set(true)
		card.set(true)
		t.expect(card.badge.Visible and card.buy.Text == Store.TEXT.owned, "Owned")
		t.expect(hex(card.buy.BackgroundColor3) == Theme.base.premium, "gold once owned")
		t.expect(log.pulses == 1, "the badge pulses in once")
		local pending = entry("Triple Egg Open")
		local soon = StoreCard.row(env, pending, Emblems[pending.emblem])
		t.expect(soon.buy.Text == Store.TEXT.soon, "Soon")
		t.expect(hex(soon.buy.BackgroundColor3) == Theme.base.kraft, "kraft, not buy-green")
	end)

	t.test("the hero banner: taller, a Featured ribbon, chalk text that reads", function()
		local env = rig()
		local e = Store.hero(Config, {}) :: any
		local hero = StoreCard.hero(env, e, Emblems[e.emblem])
		t.expect(hero.frame.Size.Y.Offset == StoreCard.HERO, "hero height")
		local texts = {}
		for _, label in hero.frame:GetDescendants() do
			if label:IsA("TextLabel") then
				texts[label.Text] = true
			end
		end
		t.expect(
			texts[Store.TEXT.featured] and texts[e.name] and texts[e.line],
			"ribbon, name, line"
		)
		t.expect(hero.frame:FindFirstChildOfClass("UIGradient") ~= nil, "a gradient sheet")
		local light = Theme.mix(Theme.base.skyDeep, Theme.base.sky, StoreCard.HERO_FADE)
		t.expect(Theme.contrast(light, Theme.base.chalk) >= 4.5, "chalk reads at the light end")
		local h = StoreCard.heading(env, Store.TEXT.shelves.passes)
		t.expect(h.Size.Y.Offset == StoreCard.HEADING and not h.TextScaled, "a fixed heading")
	end)
end
