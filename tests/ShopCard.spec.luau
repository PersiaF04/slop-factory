-- ShopCard (#1176): an itemRow dressed as a cut-paper card whose ribbon tells its state.
local PaperCraft = require("../packages/framework/src/PaperCraft")
local Rules = require("../templates/simulator/src/shared/Rules")
local ShopArt = require("../templates/simulator/src/shared/ShopArt")
local ShopCard = require("../templates/simulator/src/client/ui/ShopCard")
local ShopTabs = require("../templates/simulator/src/shared/ShopTabs")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")

-- The shape init.client.luau's itemRow builds: row > name, what, holder > wrap > shadow, buy.
local function itemRow()
	local new = roblox.Instance.new
	local row = new("Frame")
	new("UICorner").Parent, new("UIStroke").Parent = row, row
	local name, what = new("TextLabel"), new("TextLabel")
	name.Text, name.Parent, what.Parent = "Sky Reef", row, row
	new("UIStroke").Parent = name -- Ui.ink's outline
	local holder, wrap, shadow, buy = new("Frame"), new("Frame"), new("Frame"), new("TextButton")
	holder.Parent, wrap.Parent, shadow.Parent, buy.Parent = row, holder, wrap, wrap
	return { row = row, name = name, what = what, buy = buy, hue = "#5cbcff" }
end

local taps, clock, flights, pulses = {}, 0, {}, 0
local function rig()
	local marks = {}
	local cards = ShopCard.new({
		rbx = roblox,
		motion = {
			press = function() end,
			scale = function()
				pulses += 1
			end,
		},
		fx = {
			centre = function(gui)
				return gui
			end,
			coins = function(from, to, opts)
				table.insert(flights, { from = from, to = to, opts = opts })
				opts.done()
				return opts.count
			end,
		},
	}, {
		tokens = Theme,
		art = ShopArt,
		rules = ShopTabs,
		Font = roblox.Font,
		phone = true,
		tear = PaperCraft.tear,
		abbreviate = Rules.abbreviate,
		shop = {
			mark = function(_, state)
				table.insert(marks, state)
			end,
		},
		on = function(inst, _, fn)
			taps[inst] = fn
		end,
		now = function()
			return clock
		end,
	})
	return cards, marks
end

return function(t)
	t.test(
		"the card gets a paper face, its icon, Theme type and a ribbon behind a clear buy face",
		function()
			local cards = rig()
			local item = itemRow()
			cards.dress(item, "zone")
			t.expect(item.row:GetAttribute("ShopCard") == true, "the panel snaps to it")
			t.expect(item.row.Size.Y.Offset == ShopCard.HEIGHT, "a fixed-height row")
			t.expect(item.row.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper), "paper")
			local disc = item.row.Icon.Disc
			t.expect(#disc:GetChildren() - 2 == #ShopArt.ICON.zone.shapes, "every art piece drawn")
			t.expect(not item.name.TextScaled and item.name.TextSize >= 14, "fixed type, 14+")
			t.expect(not item.name:FindFirstChildOfClass("UIStroke").Enabled, "no outline on paper")
			t.expect(item.buy.BackgroundTransparency == 1, "the ribbon shows through")
			local ribbon = item.buy.Parent.Parent:FindFirstChild("Ribbon")
			t.expect(ribbon ~= nil and item.buy.Parent.ZIndex > ribbon.ZIndex, "text over ribbon")
			t.expect(item.buy.Parent.Parent.Size.Y.Offset >= 44, "a 44 pt tap")
			t.expect(item.buy.Size == roblox.UDim2.fromScale(1, 1), "the button fills the ribbon")
			for _, bite in ribbon:GetChildren() do
				if bite:IsA("Frame") and bite.Name ~= "Save" then
					t.expect(
						bite.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper),
						"cut"
					)
				end
			end
		end
	)

	t.test("the ribbon says affordable, short, locked or owned", function()
		local cards, marks = rig()
		local item = itemRow()
		cards.dress(item, "zone")
		local ribbon = item.buy.Parent.Parent.Ribbon
		local function colour(role: string)
			return ribbon.BackgroundColor3 == roblox.Color3.fromHex(Theme.base[role])
		end
		item.card({ cost = 400, have = 100 })
		t.expect(item.buy.Text == "Need 300" and colour("kraft"), "short on kraft")
		t.expect(ribbon.Save.Visible and ribbon.Save.Size.X.Scale == 0.25, "a quarter saved")
		item.card({ cost = 400, have = 900 })
		t.expect(item.buy.Text == "400" and colour("buy") and not ribbon.Save.Visible)
		item.card({ cost = 400, have = 900, needs = 100, rebirths = 3 })
		t.expect(item.buy.Text == "Rebirth 100" and colour("ink"), "locked on ink")
		t.expect(item.buy:GetAttribute("ShopState") == "locked", "the tap can tell")
		t.expect(item.row.BackgroundColor3 ~= roblox.Color3.fromHex(Theme.base.paper), "dimmed")
		item.card({ cost = 400, have = 0, owned = true }, "Go")
		t.expect(item.buy.Text == "Go" and colour("skyDeep"), "owned")
		t.expect(table.concat(marks, ",") == "short,affordable,locked,owned", "badges told")
	end)

	t.test("a confirmed spend flies paper coins from the counter into the card bought", function()
		local cards = rig()
		local item = itemRow()
		cards.dress(item, "upgrade")
		local ribbon = item.buy.Parent.Parent.Ribbon
		item.card({ cost = 10, have = 5 })
		taps[item.buy]() -- short: not a purchase
		cards.spent("Counter")
		t.expect(#flights == 0, "a short tap flies nothing")
		item.card({ cost = 10, have = 50 })
		clock, pulses = 100, 0
		taps[item.buy]()
		clock = 100 + ShopCard.CONFIRM + 1
		cards.spent("Counter")
		t.expect(#flights == 0, "too late: some other spend")
		taps[item.buy]()
		cards.spent("Counter")
		local f = flights[1]
		t.expect(f and f.from == "Counter" and f.to == ribbon, "counter -> the card's ribbon")
		t.expect(f.opts.disc == Theme.base.premium and f.opts.count <= 8, "paper coins, budgeted")
		t.expect(pulses == 1, "the card pulses as they land")
		cards.spent("Counter")
		t.expect(#flights == 1, "one flight per purchase")
	end)
end
