local fs = require("@lune/fs")
local Rules = require("./device/Rules")

local function rules(source: string): { [string]: number }
	local found = {}
	for _, f in Rules.check("fixture.luau", source) do
		found[f.rule] = found[f.rule] or f.line
	end
	return found
end

return function(t)
	t.test("offset-only sizes fail, scaled and mixed sizes pass", function()
		t.expect(rules("x.Size = UDim2.fromOffset(200, 50)")["offset-only"] == 1)
		t.expect(rules("a()\nx.Size = UDim2.new(0, 200, 0, 50)")["offset-only"] == 2)
		t.expect(rules("x.CellSize = UDim2.new(0, 80, 0, 80)")["offset-only"])
		t.expect(not rules("x.Size = UDim2.new(1, 0, 0, 44)")["offset-only"])
		t.expect(not rules("x.Size = UDim2.fromScale(0.3, 0.1)")["offset-only"])
		t.expect(
			not rules("x.CellPadding = UDim2.fromOffset(6, 6)")["offset-only"],
			"padding is not a size"
		)
		t.expect(
			not rules("x.Size = UDim2.fromOffset(9, 9) -- device-check: ignore")["offset-only"]
		)
		t.expect(
			not rules('make("BillboardGui", { Size = UDim2.fromOffset(160, 44) })')["offset-only"]
		)
		t.expect(
			not rules("{ Size = UDim2.fromOffset(160, 44), StudsOffset = v }")["offset-only"],
			"billboard"
		)
	end)

	t.test("buttons need a 44 pt touch floor", function()
		local scaled = 'make("TextButton", { Size = UDim2.fromScale(0.2, 0.08) })'
		t.expect(rules(scaled)["touch-target"], "scale-only button")
		t.expect(not rules(scaled .. "\nc.MinSize = Vector2.new(56, 44)")["touch-target"])
		t.expect(
			rules(scaled .. "\nc.MinSize = Vector2.new(40, 44)")["touch-target"] == 2,
			"small MinSize"
		)
		t.expect(not rules('make("TextButton", { Size = UDim2.new(1, 0, 0, 44) })')["touch-target"])
		t.expect(
			not rules('make("TextLabel", { Size = UDim2.fromScale(1, 1) })')["touch-target"],
			"labels"
		)
	end)

	t.test("keyboard and mouse inputs need a gamepad binding; hover is refused", function()
		t.expect(rules("bind(Enum.KeyCode.E)")["keyboard-only"])
		t.expect(
			rules("if i.UserInputType == Enum.UserInputType.MouseButton1 then")["keyboard-only"]
		)
		t.expect(not rules("bind(Enum.KeyCode.E, Enum.KeyCode.ButtonX)")["keyboard-only"])
		t.expect(not rules("bind(Enum.KeyCode.ButtonA)")["keyboard-only"])
		t.expect(rules("b.MouseEnter:Connect(show)")["hover-only"])
	end)

	t.test("an element that can never take the pad selection names its reason", function()
		t.expect(rules("b.Selectable = false")["gamepad-select"])
		t.expect(rules("Selectable = false,")["gamepad-select"])
		t.expect(
			not rules("b.Selectable = false -- device-check: ignore (a scrim)")["gamepad-select"]
		)
		t.expect(not rules("b.Selectable = canInvite")["gamepad-select"], "a runtime toggle")
		t.expect(not rules("Selectable = true,")["gamepad-select"])
	end)

	t.test("part counts cover code and Rojo json", function()
		local src =
			'Instance.new("Part")\nInstance.new("Part", f)\n"$className": "Part"\nInstance.new("Model")'
		t.expect(Rules.parts(src) == 3, `got {Rules.parts(src)}`)
	end)

	t.test("AGENTS.md device rule names files that exist", function()
		local agents = fs.readFile("AGENTS.md")
		t.expect(string.find(agents, "## Devices", 1, true), "AGENTS.md lacks the device rule")
		for _, path in { "packages/framework/src/device/Device", "tests/device/Rules.luau" } do
			t.expect(string.find(agents, path, 1, true), `AGENTS.md does not name {path}`)
			t.expect(fs.isFile(path) or fs.isFile(path .. ".luau"), `{path} is missing`)
		end
		for _, module in { "Actions", "Layout" } do
			t.expect(
				string.find(agents, `device/{module}`, 1, true),
				`AGENTS.md does not name {module}`
			)
			t.expect(
				fs.isFile(`packages/framework/src/device/{module}.luau`),
				`{module} is missing`
			)
		end
	end)
end
