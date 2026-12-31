-- Effects: Auto / Full / Lite (#1146): the saved choice, the device fallback and the row text.
local Effects = require("../templates/simulator/src/shared/Effects")

return function(t)
	t.test("an explicit Full or Lite wins over the device", function()
		t.expect(Effects.lite("lite", "QualityLevel10") == true)
		t.expect(Effects.lite("full", "Automatic") == false)
	end)

	t.test("Auto leans Lite on Automatic and low levels, Full from level 5", function()
		t.expect(Effects.lite("auto", "Automatic") == true, "Automatic leans Lite")
		t.expect(Effects.lite("auto", "QualityLevel1") == true)
		t.expect(Effects.lite("auto", "QualityLevel4") == true)
		t.expect(Effects.lite("auto", "QualityLevel5") == false)
		t.expect(Effects.lite("auto", "QualityLevel10") == false)
		t.expect(Effects.lite("auto", nil) == true, "unknown device: the low end")
	end)

	-- #1569: Full's ambient budget by graphics level. Pinned so a raise is a reviewed change.
	t.test("Full spends less on the world's emitters and lights at lower levels", function()
		local low, mid, high = Effects.BUDGET.low, Effects.BUDGET.mid, Effects.BUDGET.high
		t.expect(low.rate == 0.5 and low.lights == 6, "low: half rate, 6 lights")
		t.expect(mid.rate == 0.75 and mid.lights == 12, "mid: three-quarter rate, 12 lights")
		t.expect(high.rate == 1 and high.lights == 24, "high: authored rate, 24 lights")
		t.expect(Effects.budget("Automatic") == low and Effects.budget(nil) == low)
		t.expect(Effects.budget("QualityLevel4") == low and Effects.budget("QualityLevel5") == mid)
		t.expect(Effects.budget("QualityLevel7") == mid and Effects.budget("QualityLevel8") == high)
		t.expect(Effects.budget("QualityLevel10") == high and Effects.budget("Ultra") == low)
		t.expect(table.isfrozen(Effects.BUDGET) and table.isfrozen(low), "read-only")
	end)

	t.test("bad or missing saves read as Auto", function()
		t.expect(Effects.mode(nil) == "auto" and Effects.mode("ultra") == "auto")
		t.expect(Effects.mode(true) == "auto" and Effects.mode("full") == "full")
		t.expect(Effects.lite("ultra", "QualityLevel8") == false, "Auto on a strong device")
	end)

	t.test("a tap cycles Auto -> Full -> Lite -> Auto", function()
		t.expect(Effects.next("auto") == "full" and Effects.next("full") == "lite")
		t.expect(Effects.next("lite") == "auto" and Effects.next(nil) == "full")
	end)

	t.test("the row says the mode, and what Auto picked", function()
		t.expect(Effects.label("full", false) == "Effects: Full")
		t.expect(Effects.label("lite", true) == "Effects: Lite")
		t.expect(Effects.label("auto", true) == "Effects: Auto (Lite)")
		t.expect(Effects.label("auto", false) == "Effects: Auto (Full)")
	end)

	t.test("the modes match the values the server stores", function()
		local Accessibility = require("../packages/framework/src/Accessibility")
		t.expect(#Effects.MODES == #Accessibility.EFFECTS)
		for i, mode in Effects.MODES do
			t.expect(Accessibility.EFFECTS[i] == mode, mode)
		end
		t.expect(Accessibility.defaults().effects == Effects.MODES[1], "Auto by default")
	end)

	t.test(
		"the server pushes the saved settings on join, so a choice follows the player",
		function()
			local fs = require("@lune/fs")
			local server = fs.readFile("templates/simulator/src/server/init.server.luau")
			t.expect(string.find(server, "local accessibility = Accessibility.serve(", 1, true))
			-- JoinServer (#1756): onPlayerAdded moved with the join wiring.
			local joined = fs.readFile("templates/simulator/src/server/JoinServer.luau")
			local join = string.match(joined, "local function onPlayerAdded.-\nend\n") or ""
			t.expect(
				string.find(join, "accessibility.push(player)", 1, true),
				"pushed in onPlayerAdded"
			)
		end
	)
end
