local Sfx = require("../packages/framework/src/Sfx")

return function(t)
	t.test("a cue's id comes from its sfx_ attribute, and none means silent", function()
		local attrs = { sfx_buy = 123, sfx_click = "rbxassetid://9", sfx_hatch = 0 }
		local function attr(name)
			return attrs[name]
		end
		t.expect(Sfx.id(attr, "buy") == "rbxassetid://123")
		t.expect(Sfx.id(attr, "click") == "rbxassetid://9")
		t.expect(Sfx.id(attr, "hatch") == nil, "zero is no sound")
		t.expect(Sfx.id(attr, "rebirth") == nil, "missing is no sound")
	end)

	t.test("sound effects follow the setting, on for older saves", function()
		t.expect(Sfx.enabled({ soundEffects = true }))
		t.expect(not Sfx.enabled({ soundEffects = false }))
		t.expect(Sfx.enabled({}), "a save from before the setting plays sound")
		t.expect(Sfx.enabled(nil))
	end)
end
