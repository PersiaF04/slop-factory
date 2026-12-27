-- The dune HUD's quest card (#1017): five steps, Claim when done, the NPC's prompt opens it.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local DuneCards = require("../templates/simulator/src/client/DuneCards")
local EventQuests = require("../templates/simulator/src/shared/EventQuests")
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
	local function pill(name)
		local b = roblox.Instance.new("TextButton")
		b.Name, b.Parent = name, r.gui
		return b
	end
	r.cards = DuneCards.start({
		hud = { gui = r.gui, pill = pill },
		rbx = roblox,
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
		local quests = r.gui:FindFirstChild("Quests")
		local one, two = quests:FindFirstChild("Row1"), quests:FindFirstChild("Row2")
		t.expect(string.find(one.Text.Text, "(3/3) → 500 Spice", 1, true) ~= nil, one.Text.Text)
		t.expect(one.Action.Text == Rules.DUNE_TEXT.claim and two:FindFirstChild("Action") == nil)
		t.expect(string.find(two.Text.Text, "1.5K Spice + 5 min of Breeze income", 1, true) ~= nil)
		local five = quests:FindFirstChild("Row5").Text.Text
		t.expect(string.find(five, "the desert mask hat + ×2 Breeze 30 min", 1, true) ~= nil, five)
		r.tap(one.Action)
		t.expect(r.fired[1][1] == "ClaimEventQuest" and r.fired[1][2] == "sand_shoes")
	end)
	t.test("the button and the Desert Chosen's prompt open the card", function()
		local r = rig()
		local quests = r.gui:FindFirstChild("Quests")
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
		local quests = r.gui:FindFirstChild("Quests")
		r.syncs.DuneSync("openQuests", 0)
		t.expect(quests.ZIndex > 1 and quests:FindFirstChild("Close"), "on top, with a Close row")
		r.syncs.EventQuestSync({}) -- a re-render keeps the Close row
		r.tap(quests.Close.Action)
		t.expect(quests:FindFirstChild("Close") and not quests.Visible)
		t.expect(
			quests.Close.AutomaticSize == roblox.Enum.AutomaticSize.Y,
			"rows grow as they wrap"
		)
	end)
end
