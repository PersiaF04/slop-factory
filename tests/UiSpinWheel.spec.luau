-- The paper-craft prize wheel (#1182), built on fake instances: one label per wedge in a colour
-- that reads, a seam and a peg per edge, phone text never below 14, and no stray instances.
local Roulette = require("../templates/simulator/src/shared/Roulette")
local SpinWheel = require("../templates/simulator/src/client/ui/SpinWheel")
local Theme = require("../templates/simulator/src/shared/Theme")

local function fakes()
	local made = {}
	local value = table.pack
	local rbx = {
		Instance = {
			new = function(class: string)
				local inst = { ClassName = class }
				table.insert(made, inst)
				return inst
			end,
		},
		UDim2 = { new = value, fromScale = value },
		UDim = { new = value },
		Vector2 = { new = value },
		Color3 = { fromHex = string.lower },
		Enum = { DominantAxis = { Height = "Height" }, FontWeight = { Heavy = 800 } },
		Font = { new = value },
		NumberSequence = { new = value },
		NumberSequenceKeypoint = { new = value },
	}
	return rbx, made
end

return function(t)
	t.test("a labelled, pegged wedge per prize that reads on its colour", function()
		local rbx, made = fakes()
		local labels = { "100", "200", "300", "500", "800", "1.2K", "2.5K", "6K" }
		local parent = {}
		local deps = { rbx = rbx, tokens = Theme.base, Theme = Theme, Roulette = Roulette }
		deps.parent, deps.labels, deps.phone = parent, labels, true
		local wheel = SpinWheel.mount(deps :: any)
		t.expect(wheel.root.Parent == parent and wheel.root.Name == "Roulette", "mounted")
		local count, texts = {}, {}
		for _, inst in made do
			count[inst.ClassName] = (count[inst.ClassName] or 0) + 1
			if inst.ClassName == "TextLabel" then
				table.insert(texts, inst.Text)
				t.expect(inst.TextSize >= 14, "phone text >= 14")
				local wedge = Roulette.colours(Theme.base, #labels)[#texts]
				t.expect(Theme.contrast(inst.TextColor3, wedge) >= 4.5, `{inst.Text} reads`)
			end
			t.expect(inst.Parent ~= nil, `{inst.ClassName} is parented`)
		end
		t.expect(table.concat(texts, ",") == table.concat(labels, ","), "labels in wedge order")
		t.expect(count.UIGradient == #labels, "one painted half-disc per wedge")
		t.expect(count.Frame == 6 + 3 * #labels, "sheet, rim, face, 2 halves, paint, seams, pegs")
	end)
end
