local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Device = require("../packages/framework/src/device/Device")
local Layout = require("../packages/framework/src/device/Layout")

local function facts(over)
	local f = {
		touch = false,
		keyboard = false,
		gamepad = false,
		tenFoot = false,
		viewport = { X = 1920, Y = 1080 },
	}
	for k, v in over do
		f[k] = v
	end
	return f
end

return function(t)
	t.test("classify picks a preset per device", function()
		local phone = { X = 390, Y = 844 }
		t.expect(
			Device.classify(facts({ touch = true, viewport = phone })).preset == "phonePortrait"
		)
		local landscape = { X = 844, Y = 390 }
		t.expect(
			Device.classify(facts({ touch = true, viewport = landscape })).preset
				== "phoneLandscape"
		)
		local tablet = Device.classify(facts({ touch = true, viewport = { X = 1024, Y = 768 } }))
		t.expect(tablet.preset == "tablet" and not tablet.smallScreen)
		t.expect(Device.classify(facts({ keyboard = true })).preset == "desktop")
		t.expect(Device.classify(facts({ gamepad = true })).preset == "console")
		t.expect(
			Device.classify(facts({ gamepad = true, keyboard = true, tenFoot = true })).preset
				== "console"
		)
		t.expect(Device.classify(facts({ gamepad = true, keyboard = true })).preset == "desktop")
	end)

	t.test("low end only when a measured frame rate is low", function()
		t.expect(not Device.classify(facts({})).lowEnd, "unmeasured is not low end")
		t.expect(Device.classify(facts({ fps = 25 })).lowEnd)
		t.expect(not Device.classify(facts({ fps = 60 })).lowEnd)
	end)

	t.test("the smoothed frame rate reads a stutter at the rate it sustains", function()
		local fps = 60
		for _ = 1, 300 do -- 16.7, 16.7, 66.7 ms: 30 FPS sustained (Devin, #1654)
			for _, dt in { 1 / 60, 1 / 60, 1 / 15 } do
				fps = Device.smoothFps(fps, dt)
			end
		end
		t.expect(fps > 25 and fps < 35, `a 30 FPS stutter reads {fps}`)
		t.expect(Device.classify(facts({ fps = fps })).lowEnd, "and counts as low end")
		for _ = 1, 300 do
			fps = Device.smoothFps(fps, 1 / 60)
		end
		t.expect(math.abs(fps - 60) < 1, "a steady 60 settles at 60")
		t.expect(Device.smoothFps(60, 0) < 1001, "a zero step stays finite")
		for _, path in
			{
				"templates/simulator/src/client/KiteWorld.luau",
				"templates/simulator/src/client/WindMotes.luau",
				-- The gust ribbon's frame-rate read moved here from init (#1756 split).
				"templates/simulator/src/client/GustView.luau",
			}
		do
			local source = fs.readFile(path)
			t.expect(not string.find(source, "fps += (1 / math.max", 1, true), path)
			t.expect(string.find(source, "Device.smoothFps(fps, dt)", 1, true), path)
		end
	end)

	t.test("UIScale follows the short side and is clamped", function()
		t.expect(Layout.scale({ X = 1280, Y = 720 }) == 1)
		t.expect(Layout.scale({ X = 720, Y = 1280 }) == 1, "orientation does not matter")
		t.expect(Layout.scale({ X = 300, Y = 200 }) == 0.6)
		t.expect(Layout.scale({ X = 4000, Y = 4000 }) == 1.5)
	end)

	t.test("text never drops below 14 at phone scale", function()
		for _, name in { "phonePortrait", "phoneLandscape", "tablet" } do
			t.expect(Layout.textSize(name, { X = 320, Y = 568 }) >= 14, name)
			t.expect(Layout.PRESETS[name].minTouch >= 44, name)
		end
		t.expect(
			Layout.textSize("console", { X = 1920, Y = 1080 })
				> Layout.textSize("desktop", { X = 1920, Y = 1080 })
		)
		t.expect(not pcall(Layout.textSize, "watch", { X = 1, Y = 1 }), "unknown preset errors")
	end)

	t.test("safe area removes the top bar and notch insets", function()
		local rect = Layout.safeArea({ X = 844, Y = 390 }, { X = 47, Y = 36 }, { X = 47, Y = 21 })
		t.expect(rect.x == 47 and rect.y == 36, "origin after the insets")
		t.expect(rect.width == 750 and rect.height == 333, `got {rect.width}x{rect.height}`)
		local tiny = Layout.safeArea({ X = 10, Y = 10 }, { X = 20, Y = 20 }, { X = 0, Y = 0 })
		t.expect(tiny.width == 0 and tiny.height == 0, "never negative")
	end)

	t.test("every template and game streams its world for low-end phones", function()
		for _, root in { "templates", "games" } do
			for _, name in fs.readDir(root) do
				local path = `{root}/{name}/default.project.json`
				if fs.isFile(path) then
					local world = serde.decode("json", fs.readFile(path)).tree.Workspace
					local props = world and world["$properties"]
					local on = props and props.StreamingEnabled
					t.expect(on == true, `{path} must set Workspace.StreamingEnabled`)
				end
			end
		end
	end)
end
