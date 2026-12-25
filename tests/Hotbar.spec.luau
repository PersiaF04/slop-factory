local fs = require("@lune/fs")
local FakeClient = require("./device/FakeClient")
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

	t.test("the mounted bar picks by touch, number key and bumper, and refreshes", function()
		local gui, bound, equips = FakeClient.make("ScreenGui", {}), {}, {}
		local bar = Hotbar.new(3)
		Hotbar.assign(bar, 1, "a")
		Hotbar.assign(bar, 3, "c")
		local savedUi = Hotbar.ui
		Hotbar.ui = FakeClient.ui
		local mounted = Hotbar.mount(bar, {
			gui = gui,
			cas = FakeClient.cas(bound),
			label = string.upper,
			onSelect = function(uid)
				table.insert(equips, uid)
			end,
		})
		Hotbar.ui = savedUi
		t.expect(gui.ScreenInsets == "ScreenInsets.CoreUISafeInsets", "inside the safe area")
		t.expect(#mounted.buttons == 3 and mounted.buttons[1].Text == "A")
		t.expect(mounted.buttons[2].Text == "", "an empty slot shows no item")
		local floor = mounted.buttons[1]._children[1].MinSize
		t.expect(floor.x >= 64 and floor.y >= 64, "touch slots of at least 64 px")

		mounted.buttons[3].Activated:Fire()
		t.expect(equips[1] == "c" and mounted.buttons[3].BackgroundTransparency == 0)
		mounted.buttons[2].Activated:Fire()
		t.expect(#equips == 1, "tapping an empty slot sends nothing")

		local press = function(key)
			bound.Hotbar("Hotbar", "UserInputState.Begin", { KeyCode = `KeyCode.{key}` })
		end
		press("One")
		t.expect(equips[2] == "a", "number key 1")
		press("ButtonR1")
		t.expect(equips[3] == "c", "right bumper cycles forward past the empty slot")
		press("ButtonL1")
		t.expect(equips[4] == "a", "left bumper cycles back")
		bound.Hotbar("Hotbar", "UserInputState.End", { KeyCode = "KeyCode.Three" })
		t.expect(#equips == 4, "only the press counts, not the release")

		Hotbar.prune(bar, { c = true })
		mounted.refresh()
		t.expect(mounted.buttons[1].Text == "" and mounted.buttons[3].Text == "C")
	end)

	t.test("fighter strikes from the Hotbar, and nothing else binds keys 1-6", function()
		local source = fs.readFile("templates/fighter/src/client/init.client.luau")
		t.expect(string.find(source, "Hotbar.mount(bar", 1, true), "fighter mounts the Hotbar")
		t.expect(string.find(source, "remotes.Hit:FireServer(id)", 1, true), "a pick sends Hit")
		for _, key in Hotbar.KEYS do
			t.expect(
				not string.find(source, `KeyCode.{key}`, 1, true),
				`KeyCode.{key} is the Hotbar's`
			)
		end
	end)
end
