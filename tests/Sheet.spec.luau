-- shared/Sheet (#1197): portrait menu cards are bottom sheets that drag down to close.
local Sheet = require("../templates/simulator/src/shared/Sheet")

return function(t)
	t.test("upright screens get the sheet slot and a width-only cap", function()
		t.expect(
			Sheet.portrait(390, 844) and Sheet.portrait(768, 1024),
			"phones and tablets upright"
		)
		t.expect(not Sheet.portrait(844, 390) and not Sheet.portrait(800, 800), "landscape, square")
		local sheet, panel = {}, {}
		t.expect(
			Sheet.slot(true, sheet, panel) == sheet and Sheet.slot(false, sheet, panel) == panel
		)
		local up, flat = Sheet.cap(true, 520), Sheet.cap(false, 520)
		t.expect(up[1] == Sheet.MAX_WIDTH and up[2] == math.huge, "a sheet caps its width only")
		t.expect(flat[1] == 520 and flat[2] == 520, "landscape keeps the square card cap")
	end)

	t.test("a drag follows the finger down and gives a little up", function()
		t.expect(Sheet.follow(120, 500) == 120, "follows down")
		t.expect(Sheet.follow(900, 500) == 500, "never past its own height")
		t.expect(Sheet.follow(-40, 500) == -10, "a quarter of the travel up")
		t.expect(Sheet.follow(-400, 500) == -Sheet.LIFT, "and no more than LIFT")
		t.expect(Sheet.follow(0, 500) == 0)
	end)

	t.test("a release closes past 30% or on a downward flick, else springs back", function()
		t.expect(Sheet.release(150, 0, 500) == "close", "dragged 30%")
		t.expect(Sheet.release(149, 0, 500) == "open", "just short springs back")
		t.expect(Sheet.release(20, Sheet.FLICK, 500) == "close", "a fast flick from anywhere")
		t.expect(Sheet.release(300, -Sheet.FLICK, 500) == "open", "flicked back up stays open")
		t.expect(Sheet.release(-10, 0, 500) == "open", "lifted springs back")
	end)

	t.test("finger speed is px per second, 0 without time", function()
		t.expect(Sheet.speed(22, 0.02) == 1100 and Sheet.speed(-11, 0.01) == -1100)
		t.expect(Sheet.speed(30, 0) == 0 and Sheet.speed(30, -1) == 0)
	end)

	t.test("the grab handle is a 44 pt hit strip around a short tab", function()
		t.expect(Sheet.HANDLE.hit >= 44 and Sheet.HANDLE.tabWidth < 100)
		t.expect(Sheet.DISMISS > 0 and Sheet.DISMISS < 0.5 and Sheet.RUBBER < 1)
	end)

	t.test("the client mounts PanelSheet once every menu card is registered", function()
		local fs = require("@lune/fs")
		local Motion = require("../templates/simulator/src/client/ui/Motion")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local exclusive = string.find(client, "Panels.exclusive(roots", 1, true)
		local mount =
			string.find(client, "require(script.ui.PanelSheet).mount(env, roots)", 1, true)
		t.expect(exclusive and mount and mount > exclusive, "mounted after the last root")
		local view = fs.readFile("templates/simulator/src/client/ui/PanelSheet.luau")
		for name in string.gmatch(view, 'motion%.tween%([^,]+, "(%a+)"') do
			t.expect((Motion.PRESET :: any)[name], `no Motion preset {name}`)
		end
		t.expect(
			string.find(view, `UDim2.new(0.5, 0, 0, {Sheet.HANDLE.hit})`, 1, true),
			"44 pt strip"
		)
	end)
end
