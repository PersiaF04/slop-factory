-- Event chips (#1188): Rush, Gust Hour and the boost timers as one chip each, from the shared
-- clock and the server's seconds left; running first, a pulse in the last 30 s, never more
-- than the slot holds, stacked under the notice and never over the pills.
local Chips = require("../templates/simulator/src/shared/EventChips")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")

local function ids(list: { any }): string
	local out = {}
	for _, chip in list do
		table.insert(out, chip.id)
	end
	return table.concat(out, ",")
end

return function(t)
	t.test("the clock reads m:ss under an hour and h:mm:ss past it", function()
		t.expect(Chips.clock(299) == "4:59" and Chips.clock(0) == "0:00", Chips.clock(299))
		t.expect(Chips.clock(3723) == "1:02:03" and Chips.clock(-5) == "0:00", Chips.clock(3723))
	end)

	t.test("running chips first, soonest to end; boosts only while they run", function()
		local list = Chips.list({
			rush = { true, 200 },
			gust = { true, 500 },
			boosts = { breeze = 90, luck = 0 },
		})
		t.expect(ids(list) == "breeze,rush,gust", ids(list))
		t.expect(list[1].timer == "1:30" and list[1].label == Chips.TEXT.breeze, list[1].timer)
		t.expect(ids(Chips.list({ rush = { true, 200 }, gust = { true, 200 } })) == "rush,gust")
	end)

	t.test("an event shows 'in m:ss' only within SOON of its start", function()
		local list = Chips.list({ rush = { false, 120 }, gust = { false, Chips.SOON + 1 } })
		t.expect(ids(list) == "rush" and not list[1].live, ids(list))
		t.expect(list[1].timer == string.format(Chips.TEXT.soon, "2:00"), list[1].timer)
		t.expect(not list[1].urgent, "an upcoming event never pulses")
		local mixed = Chips.list({ rush = { false, 10 }, boosts = { luck = 900 } })
		t.expect(ids(mixed) == "luck,rush", "a running chip outranks an upcoming one")
	end)

	t.test("urgent in the last 30 s; the list stops at the slot's count", function()
		local list = Chips.list({
			rush = { true, Chips.URGENT },
			gust = { true, Chips.URGENT + 1 },
			boosts = { breeze = 600, luck = 700 },
		}, 2)
		t.expect(#list == 2, `{#list} chips`)
		t.expect(list[1].urgent and not list[2].urgent, "30 s left pulses, 31 s does not")
	end)

	t.test("every label stays within Chips.LABEL characters", function()
		for _, id in Chips.ORDER do
			local label = (Chips.TEXT :: any)[id]
			t.expect(#label <= Chips.LABEL, `{id} label within {Chips.LABEL}`)
		end
	end)

	t.test("the stack sits under the notice, clear of the pills and the buttons", function()
		local found = Fit.audit(
			{ chips = Slots.chips },
			require("../templates/simulator/src/shared/Orientation")
		) -- landscape only (12-27)
		t.expect(#found == 0, table.concat(found, "; "))
		-- the medallion and gaps take about four glyphs' width, then the label and "1:02:03"
		t.expect(4 + Chips.LABEL + 7 <= Slots.chips.text[1], "the slot holds a chip")
		local keep = { "bar", "level", "notice", "journey", "actionStack", "train", "shopButton" }
		for _, screenName in Fit.ORDER do
			local s = Fit.SCREENS[screenName]
			local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
			local notice = Fit.rect(Slots.notice, area)
			for i = 1, Slots.chips.count do
				local r = Fit.rect(Slots.chips, area, i)
				t.expect(r.y >= notice.y + notice.height, `{screenName} chip {i} under the notice`)
				for _, name in keep do
					local o = Fit.rect(Slots[name], area)
					local w = math.min(r.x + r.width, o.x + o.width) - math.max(r.x, o.x)
					local h = math.min(r.y + r.height, o.y + o.height) - math.max(r.y, o.y)
					t.expect(w <= 1e-6 or h <= 1e-6, `{screenName} chip {i} clear of {name}`)
				end
			end
		end
	end)
end
