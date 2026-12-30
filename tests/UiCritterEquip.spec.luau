-- CritterEquip (#1756): the hub critters panel's equip surface — one remote per tap
-- (Equip to wear or shed, TradeOffer mid-trade, nothing in select mode), cells framed in
-- the rarity colour with a shine that only attaches while motion runs, and a panel slot
-- that still fits the smallest phone's safe area.
local roblox = require("@lune/roblox")
local CritterCell = require("../templates/simulator/src/client/ui/CritterCell")
local CritterEquip = require("../templates/simulator/src/client/ui/CritterEquip")
local CritterShelf = require("../templates/simulator/src/shared/CritterShelf")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local RewardFx = require("../packages/framework/src/RewardFx")

local function never()
	return false
end

-- Deps record every remote or preview call in `calls`; `over` stubs select mode / a trade.
local function deps(calls: { any }, over: any)
	return {
		pick = function()
			return over.pick == true
		end,
		trading = function()
			return over.trade
		end,
		select = function(uid: string)
			table.insert(calls, { "select", uid })
		end,
		offer = function(mine: { string }, uid: string)
			table.insert(mine, uid)
			return mine
		end,
		fire = function(name: string, ...)
			table.insert(calls, { name, ... })
		end,
	}
end

return function(t)
	t.test("one tap sends exactly one Equip remote that flips the worn flag", function()
		local calls = {}
		local tap = CritterEquip.tapper(deps(calls, {}))
		tap("i7", { equipped = false })()
		t.expect(#calls == 2 and calls[2][1] == "Equip", "select, then one Equip")
		t.expect(calls[2][2] == "i7" and calls[2][3] == true, "wears the critter")
		tap("i7", { equipped = true })()
		t.expect(#calls == 4 and calls[4][3] == false, "sheds a worn one")
	end)

	t.test("select mode eats the tap; a trade sends TradeOffer", function()
		local calls = {}
		CritterEquip.tapper(deps(calls, { pick = true }))("i1", {})()
		t.expect(#calls == 0, "a pick never equips or previews")
		CritterEquip.tapper(deps(calls, { trade = { mine = { "i1" } } }))("i9", {})()
		t.expect(#calls == 2 and calls[2][1] == "TradeOffer", "one offer remote")
		t.expect(calls[2][2][2] == "i9", "the toggle's list")
	end)

	t.test("the Equip Best chip's rule picks the top slots by power", function()
		local config = {
			collection = { rarities = { { name = "Common" }, { name = "Rare" } } },
			zones = { { id = "meadow" } },
		}
		local pets = {
			puff = { rarity = "Common", bonus = 1 },
			gale = { rarity = "Rare", bonus = 4 },
		}
		local items = {
			i1 = { id = "puff" },
			i2 = { id = "gale" },
			i3 = { id = "gale", power = 9 },
		}
		local picked = CritterShelf.best(config, items, 2, never, function(_, id)
			return pets[id]
		end)
		t.expect(#picked == 2 and picked[1] == "i3" and picked[2] == "i2", "top two by power")
	end)

	t.test("the rarity frame takes the rarity colour; shine attaches only with motion", function()
		local shined = {}
		local function env(enabled: boolean)
			return {
				rbx = roblox,
				theme = Theme,
				shine = function(cell: any)
					table.insert(shined, cell)
				end,
				motion = {
					enabled = function()
						return enabled
					end,
				},
			}
		end
		local rarities = { { name = "Common" }, { name = "Rare" }, { name = "Mythic" } }
		local hex = RewardFx.rarityColour(rarities, "Mythic") -- the same map the tag uses
		local framed = CritterCell.new(env(true), {
			name = "P",
			tag = { hex = hex, word = "Mythic", frame = true },
		})
		local stroke = framed:FindFirstChildOfClass("UIStroke") :: any
		t.expect(
			stroke ~= nil
				and stroke.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Border
				and stroke.Color == roblox.Color3.fromHex(hex),
			"a border frame in the rarity colour"
		)
		t.expect(framed:FindFirstChildOfClass("UICorner") ~= nil, "rounded")
		t.expect(#shined == 1 and shined[1] == framed, "one shine sweep wired")
		CritterCell.new(env(false), { -- Lite / reduced motion
			name = "P",
			tag = { hex = hex, word = "Mythic", frame = true },
		})
		t.expect(#shined == 1, "shine stays off under Lite")
	end)

	t.test("the panel slot still fits the smallest phone's safe area", function()
		local s = Fit.SCREENS.phone
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.panel, area)
		local right, bottom = area.x + area.width + 0.5, area.y + area.height + 0.5
		t.expect(r.x >= area.x and r.y >= area.y, "clear of the notch and top bar")
		t.expect(r.x + r.width <= right and r.y + r.height <= bottom, "clear of the home bar")
		t.expect(r.width >= 3 * Layout.MIN_TOUCH, "three 44pt cells across")
		t.expect(#Fit.check({ panel = Slots.panel }, "phone") == 0, "no Fit findings")
	end)
end
