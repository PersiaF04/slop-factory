-- TradePanel spec (#1756): two columns render both offers inside the pets card at the
-- phone floors; Ready arms a 3 s countdown that blocks an early Confirm; a post-ready
-- offer change re-arms the lock and lights the changed row; render(nil) hides.
local FakeUi = require("./FakeUi")
local Theme = require("../templates/simulator/src/shared/Theme")
local TradePanel = require("../templates/simulator/src/client/ui/TradePanel")
local roblox = require("@lune/roblox") :: any

local function mount()
	local rbx, made = FakeUi.world()
	local fired, delays = {}, {}
	local api = TradePanel.mount({
		rbx = rbx,
		theme = Theme,
		parent = rbx.Instance.new("Frame"), -- the card's trading section
		phone = true,
		size = 3,
		delay = function(_s: number, f: any)
			table.insert(delays, f)
		end,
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
	return { api = api, made = made, fired = fired, delays = delays }
end

local function find(r: any, name: string): any
	for _, n in r.made do
		if n.Name == name then
			return n
		end
	end
	return nil
end

local function text(r: any, button: string): string
	return find(r, button):FindFirstChild("Text").Text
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

	t.test("Ready arms a 3 s countdown that blocks an early Confirm", function()
		local r = mount()
		r.api.render({ mine = {}, theirs = {}, confirmed = { false, false } })
		local confirm = find(r, "Confirm")
		t.expect(text(r, "Confirm") == "Ready", "the gate starts at Ready")
		confirm.Activated:Fire()
		t.expect(#r.delays == TradePanel.LOCK, "the countdown is scheduled")
		t.expect(text(r, "Confirm") == "Ready in 3", "counting down")
		confirm.Activated:Fire()
		t.expect(#r.fired == 0, "the countdown blocks an early confirm")
		for _, f in r.delays do
			f()
		end
		t.expect(text(r, "Confirm") == "Confirm trade", "armed after 3 s")
		confirm.Activated:Fire()
		t.expect(r.fired[1] == "confirm", "the armed tap confirms")
		r.api.render({ mine = {}, theirs = {}, confirmed = { true, false } })
		t.expect(text(r, "Confirm") == "Locked in ✓", "the server flag locks it")
		find(r, "Cancel").Activated:Fire()
		t.expect(r.fired[2] == "cancel", "cancel always fires")
	end)

	t.test("a post-ready offer change re-arms and lights the changed row", function()
		local r = mount()
		r.api.render({ mine = {}, theirs = { "Red Drake" }, confirmed = { false, false } })
		find(r, "Confirm").Activated:Fire() -- Ready: the countdown is armed
		r.api.render({
			mine = {},
			theirs = { "Red Drake", "Blue Whelp" },
			confirmed = { false, false },
		})
		t.expect(text(r, "Confirm") == "Ready", "the change re-armed the lock")
		local row2, row1 =
			find(r, "Theirs"):FindFirstChild("Row2"), find(r, "Theirs"):FindFirstChild("Row1")
		t.expect(row2.BackgroundTransparency == 0, "the added row lights")
		t.expect(row2.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.premium), "premium")
		t.expect(row1.BackgroundTransparency == 1, "the stable row stays flat")
		find(r, "Confirm").Activated:Fire()
		t.expect(#r.fired == 0, "re-armed, so the tap readies rather than confirming")
	end)

	t.test("a swap after my confirm re-arms (the server cleared both flags)", function()
		local r = mount()
		r.api.render({ mine = { "u1" }, theirs = { "Red Drake" }, confirmed = { false, false } })
		r.api.render({ mine = { "u1" }, theirs = { "Red Drake" }, confirmed = { true, true } })
		t.expect(text(r, "Confirm") == "Locked in ✓", "both confirms lock the trade")
		r.api.render({ mine = { "u1" }, theirs = { "Blue Whelp" }, confirmed = { false, false } })
		t.expect(text(r, "Confirm") == "Ready", "the swap re-armed the lock")
		t.expect(
			find(r, "Theirs"):FindFirstChild("Row1").BackgroundTransparency == 0,
			"the swapped row lights"
		)
	end)
end
