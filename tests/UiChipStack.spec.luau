-- The event chip stack (#1188) under the Lune roblox fake: chips are built once and reused,
-- pop in and fold away through Motion, pulse and turn red only in the last 30 s, and show an
-- upcoming event as a fainter sheet. Labels and timers come from shared/EventChips.
local roblox = require("@lune/roblox")
local Art = require("../templates/simulator/src/shared/EventChipArt")
local ChipCard = require("../templates/simulator/src/client/ui/ChipCard")
local ChipStack = require("../templates/simulator/src/client/ui/ChipStack")
local Chips = require("../templates/simulator/src/shared/EventChips")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local log = { open = 0, close = 0, pulse = 0 }
	local motion = {
		enabled = function()
			return false
		end,
		scale = function(gui: any, name: string)
			if string.find(gui.Name, "^EventChip") then -- the icons' own bumps aside
				log[name] = (log[name] or 0) + 1
			end
		end,
		tween = function(inst: any, _name: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		open = function()
			log.open += 1
		end,
		close = function(_gui: any, done: () -> ())
			log.close += 1
			done()
		end,
	}
	local root = roblox.Instance.new("Frame")
	local stack = ChipStack.mount({
		rbx = roblox,
		motion = motion,
		theme = Theme,
		phone = true,
		art = Art,
		iconArt = IconArt,
		chipCard = ChipCard,
		count = 2,
		place = function(chip: any)
			chip.Parent = root
		end,
	})
	return stack, log, root
end

local function hex(token: string): any
	return roblox.Color3.fromHex(Theme.base[token])
end

return function(t)
	t.test("two pooled chips, hidden until something runs", function()
		local stack, _, root = rig()
		t.expect(#root:GetChildren() == 2, "one Frame per slot, built at mount")
		for _, s in stack.slots do
			t.expect(not s.chip.Visible, "hidden at mount")
		end
	end)

	t.test("a running chip pops in with its icon, label, timer and colour", function()
		local stack, log = rig()
		stack.show(Chips.list({ rush = { true, 200 }, boosts = { luck = 900 } }, 2))
		local s = stack.slots[1]
		t.expect(s.chip.Visible and log.open == 2, "both chips pop in")
		t.expect(s.label.Text == Chips.TEXT.rush and s.timer.Text == "3:20", s.timer.Text)
		t.expect(s.tag.BackgroundColor3 == hex(Art.rush.chit), "the tag wears the coin's colour")
		t.expect(s.seat:FindFirstChild("Icon") ~= nil, "the medallion sits in its seat")
		stack.show(Chips.list({ rush = { true, 199 }, boosts = { luck = 899 } }, 2))
		t.expect(log.open == 2 and log.pulse == 0, "a tick only updates text, no pop or pulse")
	end)

	t.test("the last 30 s pulse each tick in red; upcoming events are fainter", function()
		local stack, log = rig()
		stack.show(Chips.list({ rush = { true, 31 } }, 2))
		stack.show(Chips.list({ rush = { true, 30 } }, 2))
		stack.show(Chips.list({ rush = { true, 29 } }, 2))
		local s = stack.slots[1]
		t.expect(log.pulse == 2 and s.tag.BackgroundColor3 == hex("close"), "pulses in red")
		stack.show(Chips.list({ gust = { false, 120 } }, 2))
		t.expect(math.abs(s.card.BackgroundTransparency - ChipStack.FAINT) < 1e-4, "faint")
		t.expect(s.tag.BackgroundColor3 == hex("kraft"), "on a kraft tag")
		t.expect(
			s.timer.TextColor3 == roblox.Color3.fromHex(Theme.textOn(Theme.base, "kraft")),
			"reads"
		)
	end)

	t.test("an ended chip folds away; its icon moves to the slot that shows it", function()
		local stack, log = rig()
		stack.show(Chips.list({ rush = { true, 10 }, gust = { true, 400 } }, 2))
		stack.show(Chips.list({ gust = { true, 399 } }, 2))
		t.expect(log.close == 1 and not stack.slots[2].chip.Visible, "the second slot folds")
		local one = stack.slots[1]
		t.expect(one.label.Text == Chips.TEXT.gust and one.seat:FindFirstChild("Icon"), "moved up")
		t.expect(stack.slots[2].seat:FindFirstChild("Icon") == nil, "no icon left behind")
	end)
end
