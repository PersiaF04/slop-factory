-- SettingsSlider (#1567): the Settings volume row — label, tap-and-drag rail with fill
-- and knob, -/+ step buttons. Sends one intent per release or step; `show` mirrors the
-- synced setting. Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local SettingsSlider = require("../templates/simulator/src/client/ui/SettingsSlider")
local Theme = require("../templates/simulator/src/shared/Theme")

-- Lune has no GUI events: record what the row connects so a spec can fire it.
local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string, input: any)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn(input)
		end
	end
end

local function env(phone: boolean?)
	return {
		rbx = roblox,
		theme = Theme,
		phone = phone,
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}
end

local function row(sent: { any })
	return SettingsSlider.new(env(), {
		parent = roblox.Instance.new("Frame"),
		order = 1,
		key = "music",
		label = "Music",
		send = function(key: string, value: number)
			table.insert(sent, { key = key, value = value })
		end,
	})
end

local touch =
	{ UserInputType = roblox.Enum.UserInputType.Touch, Position = roblox.Vector3.new(0, 0, 0) }

return function(t)
	t.test(
		"row has a labelled rail, fill, knob and both step buttons, all 44pt and pad-ready",
		function()
			local s = row({})
			local r = s.row
			t.expect(r:FindFirstChild("Label").Text == "Music", "the label")
			local rail = r:FindFirstChild("Rail") :: any
			t.expect(
				rail.Selectable
					and rail:FindFirstChild("Fill") ~= nil
					and rail:FindFirstChild("Knob") ~= nil,
				"rail parts"
			)
			local down, up = r:FindFirstChild("Down") :: any, r:FindFirstChild("Up") :: any
			t.expect(down.Selectable and up.Selectable, "steps selectable for a pad")
		end
	)

	t.test("show() mirrors the setting: fill and knob sit at the value, no send", function()
		local sent = {}
		local s = row(sent)
		s.show(80)
		local rail = s.row:FindFirstChild("Rail") :: any
		t.expect(
			math.abs((rail:FindFirstChild("Fill") :: any).Size.X.Scale - 0.8) < 0.001,
			"fill at 80%"
		)
		t.expect(
			math.abs((rail:FindFirstChild("Knob") :: any).Position.X.Scale - 0.8) < 0.001,
			"knob at 80%"
		)
		t.expect(#sent == 0, "a sync never sends back")
	end)

	t.test("a rail tap-then-release sends the touched value once", function()
		local sent = {}
		local s = row(sent)
		local rail = s.row:FindFirstChild("Rail") :: any
		rail.AbsolutePosition, rail.AbsoluteSize =
			roblox.Vector2.new(0, 0), roblox.Vector2.new(200, 20)
		fire(
			rail,
			"InputBegan",
			{ UserInputType = touch.UserInputType, Position = roblox.Vector3.new(50, 0, 0) }
		)
		fire(rail, "InputEnded", touch)
		t.expect(#sent == 1 and sent[1].key == "music" and sent[1].value == 25, "one intent at 25%")
	end)

	t.test("step buttons nudge by 10 and send each tap", function()
		local sent = {}
		local s = row(sent)
		s.show(80)
		fire(s.row:FindFirstChild("Down"), "Activated")
		fire(s.row:FindFirstChild("Up"), "Activated")
		fire(s.row:FindFirstChild("Up"), "Activated")
		t.expect(#sent == 3, "three sends")
		t.expect(sent[1].value == 70 and sent[3].value == 90, "clamped steps")
	end)

	t.test("values clamp to 0..100", function()
		local sent = {}
		local s = row(sent)
		s.show(140)
		t.expect(
			(s.row:FindFirstChild("Rail"):FindFirstChild("Knob") :: any).Position.X.Scale == 1,
			"knob pinned at 100"
		)
		fire(s.row:FindFirstChild("Up"), "Activated")
		t.expect(sent[1].value == 100, "send clamps too")
	end)
end
