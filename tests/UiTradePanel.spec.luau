-- TradePanel spec (#1756, slice 1): two columns render both offers inside the pets card
-- at the phone floors, a changed offer row lights premium, render(nil) hides the board.
local FakeUi = require("./FakeUi")
local Theme = require("../templates/simulator/src/shared/Theme")
local TradePanel = require("../templates/simulator/src/client/ui/TradePanel")
local roblox = require("@lune/roblox") :: any

local function mount()
	local rbx, made = FakeUi.world()
	local fired = {}
	local api = TradePanel.mount({
		rbx = rbx,
		theme = Theme,
		parent = rbx.Instance.new("Frame"), -- the card's trading section
		phone = true,
		size = 3,
		nameOf = function(uid: string)
			return `Pet {uid}`
		end,
		confirm = function()
			table.insert(fired, "confirm")
		end,
		cancel = function()
			table.insert(fired, "cancel")
		end,
	})
	return { api = api, made = made, fired = fired }
end

local function find(r: any, name: string): any
	for _, n in r.made do
		if n.Name == name then
			return n
		end
	end
	return nil
end

return function(t)
	t.test("two columns render both offers at the phone floors, then hide", function()
		local r = mount()
		local root = find(r, "TradePanel")
		t.expect(not root.Visible, "hidden until a trade opens")
		r.api.render({
			mine = { "u1" },
			theirs = { "Red Drake", "Blue Whelp" },
			confirmed = { false, true },
		})
		t.expect(root.Visible and root.Size.X.Scale == 1, "shows full-width in the card")
		local mine, theirs = find(r, "Mine"), find(r, "Theirs")
		t.expect(mine:FindFirstChild("Row1").Text == "Pet u1", "my offered pet named")
		t.expect(mine:FindFirstChild("Row3").Text == "—", "an empty row reads blank")
		t.expect(theirs:FindFirstChild("Row2").Text == "Blue Whelp", "their second offer")
		t.expect(theirs:FindFirstChild("Row1").TextSize >= 14, "the phone text floor")
		t.expect(theirs:FindFirstChild("Head").Text == "Theirs ✓", "their confirm tick")
		t.expect(find(r, "Confirm").Size.Y.Offset >= 44, "44 pt touch target")
		r.api.render(nil)
		t.expect(not root.Visible, "the closed trade hides the board")
	end)

	t.test("the intents fire; a changed offer row lights premium, then goes flat", function()
		local r = mount()
		r.api.render({ mine = {}, theirs = { "Red Drake" }, confirmed = { false, false } })
		find(r, "Confirm").Activated:Fire()
		find(r, "Cancel").Activated:Fire()
		t.expect(r.fired[1] == "confirm" and r.fired[2] == "cancel", "the intents fire")
		r.api.render({ mine = {}, theirs = { "Blue Whelp" }, confirmed = { true, false } })
		local row1 = find(r, "Theirs"):FindFirstChild("Row1")
		t.expect(row1.BackgroundTransparency == 0, "the swapped row lights")
		t.expect(row1.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium), "premium")
		t.expect(
			find(r, "Confirm"):FindFirstChild("Text").Text == "Locked in ✓",
			"the server flag locks it"
		)
		r.api.render({ mine = {}, theirs = { "Blue Whelp" }, confirmed = { true, false } })
		t.expect(row1.BackgroundTransparency == 1, "a stable row goes flat again")
	end)
end
