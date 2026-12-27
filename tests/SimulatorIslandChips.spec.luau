-- The AFK island's paper-craft chips (#1190): the rate and timer chips mirror the server's
-- numbers, Back is a small pressable corner chip, and the orb pop flies paper discs into the
-- rate chip on FxPool's budget, settling at once under reduced motion.
local roblox = require("@lune/roblox")
local AfkChips = require("../templates/simulator/src/shared/AfkChips")
local Icons = require("../templates/simulator/src/shared/Icons")
local IslandChips = require("../templates/simulator/src/client/ui/IslandChips")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = { rate = "+%s/min", back = "Back" }

local function rig(enabled: boolean)
	local flights, leased, released, pressed, placed = {}, {}, {}, {}, {}
	local gui = roblox.Instance.new("ScreenGui")
	local motion = {
		enabled = function()
			return enabled
		end,
		press = function(button, visual)
			table.insert(pressed, { button = button, visual = visual })
			return function() end
		end,
		scale = function() end,
		tween = function()
			return nil -- gated or not, the fake snaps, so the pop releases at once
		end,
	}
	local fx = {
		coins = function(from, to, o)
			table.insert(flights, { from = from, to = to, o = o })
			return o.count
		end,
		centre = function(node)
			return node
		end,
		lease = function(kind)
			local l = roblox.Instance.new("TextLabel")
			table.insert(leased, kind)
			return l
		end,
		release = function(inst)
			table.insert(released, inst)
		end,
	}
	local chips = IslandChips.mount({
		rbx = roblox,
		theme = Theme,
		icons = Icons,
		clock = AfkChips.timer,
		motion = motion,
		fx = fx,
		phone = true,
		abbreviate = Rules.abbreviate,
	}, {
		gui = gui,
		text = TEXT,
		slots = { afkRate = "rate", afkClock = "clock", afkBack = "back" },
		fit = function(node, at)
			placed[node.Name] = at
		end,
	})
	return {
		gui = gui,
		chips = chips,
		flights = flights,
		leased = leased,
		released = released,
		pressed = pressed,
		placed = placed,
	}
end

return function(t)
	t.test("the rate, timer and Back chips sit in their slots", function()
		local r = rig(true)
		t.expect(r.placed.Rate == "rate" and r.placed.Timer == "clock", "chips use their slots")
		t.expect(r.placed.Back == "back", "Back sits in its corner slot")
		local back = r.gui:FindFirstChild("Back")
		t.expect(back:IsA("TextButton") and back.Text == "", "the hit area is the button")
		t.expect(back:FindFirstChildWhichIsA("UISizeConstraint").MinSize.X >= 44, "44pt target")
		local label = back:FindFirstChild("Value", true)
		t.expect(label.Text == "Back" and label.TextSize >= 14, "a readable label on a phone")
		t.expect(r.pressed[1].button == back, "Back squashes on press, gamepad and touch alike")
		t.expect(back:FindFirstChild("Icon", true) ~= nil, "a drawn arrow medallion, no emoji")
	end)

	t.test("set mirrors the server's rate and the visit clock", function()
		local r = rig(true)
		r.chips.set(1200, 3725)
		local rate = r.gui.Rate:FindFirstChild("Value", true)
		local timer = r.gui.Timer:FindFirstChild("Value", true)
		t.expect(rate.Text == "+1.2K/min", `the rate reads per minute ({rate.Text})`)
		t.expect(timer.Text == "1:02:05", "the timer reads h:mm:ss")
		local face = r.gui.Rate:FindFirstChild("Face")
		local paper = roblox.Color3.fromHex(Theme.base.paper)
		t.expect(face.BackgroundColor3 == paper, "a paying chip is paper")
		r.chips.set(0, 4000)
		t.expect(face.BackgroundColor3 ~= paper, "a capped visit's chip dims to kraft")
	end)

	t.test("the orb pop flies discs into the rate chip and lifts a +N", function()
		local r = rig(true)
		r.chips.pop("+60 Breeze")
		local flight = r.flights[1]
		t.expect(flight.to == r.chips.rate, "the discs land on the rate chip")
		t.expect(flight.o.count == IslandChips.COINS and flight.o.count <= 8, "inside the budget")
		t.expect(flight.o.disc == Theme.base.premium, "premium paper discs, no image")
		t.expect(r.leased[1] == "label", "the +N is a pooled label")
		t.expect(r.released[1].Text == "+60 Breeze", "and goes back to the pool")
	end)

	t.test("reduced motion skips the rising number", function()
		local r = rig(false)
		r.chips.pop("+60 Breeze")
		t.expect(#r.flights == 1, "FxPool still settles the flight (it gates the coins)")
		t.expect(#r.leased == 0, "no rising label under reduced motion")
	end)
end
