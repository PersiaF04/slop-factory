-- The dune HUD's quest card (#1017): five steps, Claim when done, the NPC's prompt opens it.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local DuneCards = require("../templates/simulator/src/client/DuneCards")
local EventQuests = require("../templates/simulator/src/shared/EventQuests")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Icons = require("../templates/simulator/src/shared/Icons")
local Rules = require("../templates/simulator/src/shared/Rules")
local Slots = require("../templates/simulator/src/shared/Slots")

local function rig()
	local r = { fired = {}, syncs = {}, taps = {}, gui = roblox.Instance.new("Folder") }
	local remotes = {
		WaitForChild = function(_, name)
			return {
				FireServer = function(_, ...)
					table.insert(r.fired, { name, ... })
				end,
				OnClientEvent = {
					Connect = function(_, fn)
						r.syncs[name] = fn
					end,
				},
			}
		end,
	}
	local function menu(name, _, label, fn)
		local b = roblox.Instance.new("TextButton")
		b.Name, b.Text, b.Parent = name, label, r.gui
		table.insert(r.taps, { b = b, fn = fn })
		return b
	end
	r.cards = DuneCards.start({
		hud = { gui = r.gui, into = r.gui, menu = menu },
		rbx = roblox,
		theme = require("../templates/simulator/src/shared/Theme"),
		icons = Icons,
		iconArt = IconArt,
		phone = true,
		rules = Rules,
		slots = Slots,
		remotes = remotes,
		fit = function() end,
		bind = function(b, fn)
			table.insert(r.taps, { b = b, fn = fn })
		end,
	})
	function r.tap(button)
		for _, bound in r.taps do
			if bound.b == button then
				return bound.fn()
			end
		end
		error("not bound")
	end
	return r
end

return function(t)
	t.test("five steps with progress and reward; Claim only once a step is done", function()
		local r, view = rig(), Rules.eventView(Config, "dune")
		local data = {}
		EventQuests.progress(view, data, "thermals", 3)
		EventQuests.progress(view, data, "sandGlide", 640)
		r.syncs.EventQuestSync(EventQuests.state(view, data))
		local quests = r.gui.DuneCards:FindFirstChild("Quests")
		local one, two = quests:FindFirstChild("Row1"), quests:FindFirstChild("Row2")
		t.expect(one.Title.Text == "Sand in Your Shoes" and one.Detail.Text == "ride 3 thermals")
		t.expect(one.Count.Text == "3/3" and one.Reward.Text == "500 Spice", one.Reward.Text)
		t.expect(one.Progress.Fill.Size.X.Scale == 1, "a full progress bar")
		t.expect(one.Action.Text == Rules.DUNE_TEXT.claim and two:FindFirstChild("Action") == nil)
		t.expect(
			two.Count.Text == "640/1000" and math.abs(two.Progress.Fill.Size.X.Scale - 0.64) < 1e-6
		)
		t.expect(two.Reward.Text == "1.5K Spice + 5 min of Breeze income", two.Reward.Text)
		t.expect(
			one:FindFirstChild("RewardIcon") and two:FindFirstChild("RewardIcon"),
			"drawn rewards"
		)
		local five = quests:FindFirstChild("Row5")
		t.expect(string.find(five.Reward.Text, "desert mask hat", 1, true) ~= nil, five.Reward.Text)
		t.expect(five:FindFirstChild("RewardIcon"), "the hat reward has its own medallion")
		r.tap(one.Action)
		t.expect(r.fired[1][1] == "ClaimEventQuest" and r.fired[1][2] == "sand_shoes")
	end)
	t.test("the button and the Desert Chosen's prompt open the card", function()
		local r = rig()
		local quests = r.gui.DuneCards:FindFirstChild("Quests")
		t.expect(not quests.Visible)
		r.syncs.DuneSync("thermal", 50) -- other notices leave it shut
		t.expect(not quests.Visible)
		r.syncs.DuneSync("openQuests", 0)
		t.expect(quests.Visible, "the NPC's prompt opens it")
		r.tap(r.gui:FindFirstChild("QuestsButton"))
		t.expect(not quests.Visible, "the button toggles it shut")
	end)
	t.test("an open card draws over the HUD's buttons and closes from its own row", function()
		local r = rig()
		local quests = r.gui.DuneCards:FindFirstChild("Quests")
		r.syncs.DuneSync("openQuests", 0)
		t.expect(
			quests.ZIndex > 1 and quests.Close:FindFirstChild("Action"),
			"on top, with a Close button"
		)
		r.syncs.EventQuestSync({}) -- a re-render keeps the Close row
		r.tap(quests.Close.Action)
		t.expect(quests.Close:FindFirstChild("Action") and not quests.Visible)
		t.expect(quests.Close.Text.Text == "Quests", "a proper header")
		t.expect(quests.Close.Action.Size.Y.Offset >= 44, "a real touch-size close button")
	end)
	-- #1164: the owner's playtest found the cards see-through, under the HUD, cut off and stuck.
	t.test("an open card is opaque, above the HUD, behind a backdrop that blocks taps", function()
		local r = rig()
		local gui = r.gui.DuneCards
		local quests, dim = gui.Quests, gui.Backdrop
		t.expect(quests.BackgroundTransparency == 0, "an opaque paper panel")
		t.expect(gui:IsA("ScreenGui") and gui.DisplayOrder > 0, "its own ScreenGui over DuneUI's")
		t.expect(gui.ZIndexBehavior == roblox.Enum.ZIndexBehavior.Sibling, "rows stay on the card")
		t.expect(quests.ZIndex > dim.ZIndex, "the card over its backdrop")
		t.expect(dim:IsA("TextButton") and dim.Active and dim.BackgroundTransparency < 1)
		t.expect(not gui.Enabled, "no backdrop while every card is shut")
		r.syncs.DuneSync("openQuests", 0)
		t.expect(gui.Enabled and quests.Visible, "the backdrop comes up with the card")
		r.tap(dim)
		t.expect(not gui.Enabled and not quests.Visible, "a tap on the backdrop shuts it")
	end)
	t.test("rows sit left-aligned inside the padding, wrap before the button and scroll", function()
		local r = rig()
		r.syncs.EventQuestSync({
			{
				id = "a",
				kind = "thermals",
				text = "Long Walk: " .. string.rep("long words ", 20),
				got = 1,
				reward = {},
				goal = 3,
			},
			{
				id = "b",
				kind = "thermals",
				text = "done",
				got = 3,
				goal = 3,
				done = true,
				reward = {},
			},
		})
		local quests = r.gui.DuneCards.Quests
		local pad = quests:FindFirstChildOfClass("UIPadding")
		t.expect(pad and pad.PaddingLeft.Offset >= 8 and pad.PaddingRight.Offset >= 8, "padded")
		for _, row in { quests.Row1, quests.Row2 } do
			local words = row.Detail
			t.expect(words.TextXAlignment == roblox.Enum.TextXAlignment.Left and words.TextWrapped)
			t.expect(
				words.Position.X.Scale == 0 and words.Position.X.Offset == 56,
				"after the icon"
			)
			t.expect(row.Title.Position.X.Offset == 56 and row.Reward.Position.X.Offset == 56)
			t.expect(row:FindFirstChildOfClass("UIListLayout") == nil, "no layout re-centres it")
			t.expect(row.Size.X.Scale == 1 and row.Size.X.Offset == 0, "the padded width, no more")
			t.expect(
				row:FindFirstChild("Progress") and row.Progress:FindFirstChild("Fill"),
				"progress bar"
			)
		end
		local b = quests.Row2.Action
		t.expect(quests.Row2.Title.Size.X.Offset == -142, "words reserve the button's width")
		t.expect(b.AnchorPoint.X == 1 and b.Position.X.Scale == 1, "the button on the right")
		t.expect(quests.ScrollingDirection == roblox.Enum.ScrollingDirection.Y)
		t.expect(quests.AutomaticCanvasSize == roblox.Enum.AutomaticSize.Y and quests.Active)
		t.expect(quests.CanvasSize.X.Scale == 0 and quests.CanvasSize.Y.Scale == 0, "grows")
	end)
	t.test("a card fits the safe area and Back is a small corner button", function()
		local card, back = Slots.duneCard, Slots.duneBack
		t.expect(card.size[2] >= 0.7, "tall enough to read on a 390-tall landscape phone")
		local left, top = back.pos[1] - back.size[1] / 2, back.pos[2] - back.size[2]
		t.expect(left + back.size[1] <= 0.3 and top <= 0.3, "top-left, under the boss line")
		t.expect(back.size[1] <= 0.28, "small")
		t.expect(utf8.len(Rules.DUNE_TEXT.backShort) <= back.text[1], "its label fits")
	end)
	t.test("a tagged row shows its rarity word on a token chip, buttons take their role", function()
		local r = rig()
		local Theme = require("../templates/simulator/src/shared/Theme")
		local quests = r.gui.DuneCards.Quests
		local row = r.cards.row(quests, 9, "Spice-Mouse", "Hatch", nil, {
			tag = "Rare",
			tagOn = "skyDeep",
			role = "buy",
		})
		t.expect(row.Tag.Text == "Rare", "the word, never colour alone")
		t.expect(row.Tag.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.skyDeep))
		t.expect(row.Text.Position.X.Scale > row.Tag.Size.X.Scale, "words start after the tag")
		t.expect(row.Action.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.buy), "green")
		local close = quests.Close.Action
		t.expect(close.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.close), "red close")
		t.expect(quests.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper), "paper")
	end)
end
