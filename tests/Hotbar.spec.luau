local Hotbar = require("../packages/framework/src/Hotbar")

return function(t)
	t.test(
		"assign fills a slot, moves an item already held, and refuses out-of-range slots",
		function()
			local bar = Hotbar.new()
			t.expect(bar.size == 6)
			t.expect(Hotbar.assign(bar, 1, "blade") and bar.slots[1] == "blade")
			t.expect(
				Hotbar.assign(bar, 3, "blade") and bar.slots[1] == nil and bar.slots[3] == "blade"
			)
			t.expect(not Hotbar.assign(bar, 7, "orb") and not Hotbar.assign(bar, 0, "orb"))
			t.expect(not Hotbar.assign(bar, 1.5, "orb"))
			t.expect(not pcall(Hotbar.new, 7), "no more than six slots")
		end
	)

	t.test("select returns the slot's item and ignores empty slots", function()
		local bar = Hotbar.new()
		Hotbar.assign(bar, 2, "orb")
		t.expect(Hotbar.select(bar, 2) == "orb" and Hotbar.current(bar) == "orb")
		t.expect(
			Hotbar.select(bar, 4) == nil and bar.selected == 2,
			"empty slot keeps the selection"
		)
		t.expect(Hotbar.select(bar, 9) == nil and bar.selected == 2)
	end)

	t.test("cycle wraps both ways and skips empty slots", function()
		local bar = Hotbar.new()
		Hotbar.assign(bar, 1, "a")
		Hotbar.assign(bar, 4, "b")
		Hotbar.assign(bar, 6, "c")
		t.expect(Hotbar.cycle(bar, 1) == "a", "nothing selected starts at the first filled slot")
		t.expect(Hotbar.cycle(bar, 1) == "b" and bar.selected == 4)
		t.expect(Hotbar.cycle(bar, 1) == "c")
		t.expect(Hotbar.cycle(bar, 1) == "a", "wraps past the last slot")
		t.expect(Hotbar.cycle(bar, -1) == "c", "wraps back past the first slot")
		t.expect(Hotbar.cycle(bar, -1) == "b")
		t.expect(Hotbar.cycle(Hotbar.new(), 1) == nil, "an empty bar selects nothing")
	end)

	t.test("moving the selected item keeps it selected", function()
		local bar = Hotbar.new()
		Hotbar.assign(bar, 1, "a")
		Hotbar.select(bar, 1)
		Hotbar.assign(bar, 5, "a")
		t.expect(bar.selected == 5 and Hotbar.current(bar) == "a")
	end)

	t.test("an item removed from the inventory leaves its slot and the selection", function()
		local bar = Hotbar.new()
		Hotbar.assign(bar, 1, "a")
		Hotbar.assign(bar, 2, "b")
		Hotbar.select(bar, 2)
		t.expect(Hotbar.prune(bar, { a = true }))
		t.expect(bar.slots[1] == "a" and bar.slots[2] == nil)
		t.expect(bar.selected == nil and Hotbar.current(bar) == nil)
		t.expect(not Hotbar.prune(bar, { a = true }), "nothing left to prune")
		t.expect(Hotbar.cycle(bar, 1) == "a")
	end)
end
