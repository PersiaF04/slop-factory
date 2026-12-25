local Actions = require("../packages/framework/src/device/Actions")

-- Fake ContextActionService: records bindings and can fire an input at them.
local function fakeCas()
	local cas = { bound = {}, titles = {} }
	function cas:BindAction(name, fn, touchButton, ...)
		self.bound[name] = { fn = fn, touch = touchButton, inputs = { ... } }
	end
	function cas:SetTitle(name, title)
		self.titles[name] = title
	end
	function cas:UnbindAction(name)
		self.bound[name] = nil
	end
	-- Fires `input` (or the touch button when input is "touch") if it reaches `name`.
	function cas:fire(name, input)
		local binding = self.bound[name]
		if not binding then
			return false
		end
		if input == "touch" then
			if not binding.touch then
				return false
			end
		elseif not table.find(binding.inputs, input) then
			return false
		end
		binding.fn(name, "Begin", { KeyCode = input })
		return true
	end
	return cas
end

local JUMP = { title = "Jump", keyboard = { "Space" }, gamepad = { "ButtonA" } }

return function(t)
	t.test("an action is reachable by touch, keyboard and gamepad", function()
		local cas, hits = fakeCas(), 0
		Actions.bind(cas, "jump", JUMP, function(state)
			t.expect(state == "Begin")
			hits += 1
		end)
		t.expect(cas:fire("jump", "touch"), "touch button")
		t.expect(cas:fire("jump", "Space"), "keyboard")
		t.expect(cas:fire("jump", "ButtonA"), "gamepad")
		t.expect(not cas:fire("jump", "KeyQ"), "unbound key")
		t.expect(hits == 3 and cas.titles.jump == "Jump")
	end)

	t.test("keyboard-only, gamepad-only and untitled actions are refused", function()
		local cas = fakeCas()
		local bad = {
			{ title = "Use", keyboard = { "KeyE" }, gamepad = {} },
			{ title = "Use", keyboard = {}, gamepad = { "ButtonX" } },
			{ title = "", keyboard = { "KeyE" }, gamepad = { "ButtonX" } },
		}
		for i, spec in bad do
			t.expect(not Actions.validate("use", spec), `spec {i} should fail`)
			t.expect(
				not pcall(Actions.bind, cas, "use", spec, function() end),
				`bind {i} should error`
			)
		end
		t.expect(next(cas.bound) == nil, "nothing bound")
	end)

	t.test("unbind removes every input", function()
		local cas = fakeCas()
		Actions.bind(cas, "jump", JUMP, function() end)
		Actions.unbind(cas, "jump")
		t.expect(not cas:fire("jump", "Space") and not cas:fire("jump", "touch"))
	end)
end
