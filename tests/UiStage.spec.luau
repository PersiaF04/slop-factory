-- Stage (#1198): phones as before, big screens scaled up, 21:9 and 32:9 pillared at 2:1.
local Layout = require("../packages/framework/src/device/Layout")
local Stage = require("../templates/simulator/src/shared/Stage")
local StageUi = require("../templates/simulator/src/client/ui/Stage")
local Layers = require("../templates/simulator/src/client/ui/Layers")

local function fit(w: number, h: number)
	local box = Stage.fit(w, h, Layout.scale({ X = w, Y = h }))
	return box, box.width * box.scale * w, box.height * box.scale * h
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function(t)
	t.test("phones fill the safe area at UIScale 1, even 2.4:1 landscape", function()
		for _, size in { { 390, 705 }, { 750, 311 }, { 2532 / 3, 1170 / 3 - 58 } } do
			local box, w, h = fit(size[1], size[2])
			t.expect(box.scale == 1, `{size[1]}x{size[2]} keeps the 44 pt floors`)
			t.expect(near(w, size[1]) and near(h, size[2]), "the whole safe area")
		end
	end)

	t.test("tablets and 1440p scale up by Layout.scale, never stretched", function()
		t.expect(fit(1024, 686).scale == 1, "a 10-inch tablet stays as Fit measured it")
		local pro = fit(1366, 942) -- a 12.9-inch tablet, landscape
		t.expect(pro.scale > 1 and pro.scale < 1.5, "a big tablet grows a little")
		local qhd, w, h = fit(2560, 1382)
		t.expect(qhd.scale == 1.5, "1440p hits Layout.scale's cap")
		t.expect(near(w, 2560) and near(h, 1382), "16:9 fits whole")
		t.expect(select(2, fit(1366, 710)) == 1366, "a laptop is unpillared")
	end)

	t.test("21:9 and 32:9 are pillared at MAX_ASPECT, the full height kept", function()
		for _, size in { { 2560, 1022 }, { 3440, 1382 }, { 5120, 1382 } } do
			local _, w, h = fit(size[1], size[2])
			t.expect(near(h, size[2]), "full height")
			t.expect(near(w / h, Stage.MAX_ASPECT), `{size[1]}x{size[2]} is {w / h}:1`)
		end
		t.expect(Stage.fit(0, 0, 0.6).width == 1, "before first layout: no divide by zero")
	end)

	t.test("the phone is the reference: a laptop or TV shows its layout bigger", function()
		t.expect(Stage.scale({ X = 750, Y = 332 }) < 1, "a phone is under the reference")
		t.expect(Stage.fit(750, 332, Stage.scale({ X = 750, Y = 332 })).scale == 1, "so it stays 1")
		local hd = Stage.fit(1920, 1020, Stage.scale({ X = 1920, Y = 1020 }))
		t.expect(near(hd.scale, 1020 / Stage.REFERENCE), "1080p: the short side over the phone's")
		t.expect(near(hd.height * hd.scale * 1020, 1020), "the box fills the height")
	end)

	t.test("mount: a centred Frame with a LayoutScale that refits on resize", function()
		local made, signal: any = {}, {}
		local hud: any = { AbsoluteSize = { X = 750, Y = 332 } } -- a landscape phone's safe area
		function hud:GetPropertyChangedSignal(prop: string)
			signal.prop = prop -- the safe area only
			return signal
		end
		function signal:Connect(fn)
			signal.fn = fn
		end
		local function pair(x: number, y: number)
			return { x = x, y = y }
		end
		local function new(class: string): any
			made[class] = { ClassName = class }
			return made[class]
		end
		local env = {
			Instance = { new = new },
			UDim2 = { fromScale = pair },
			Vector2 = { new = pair },
			fit = Stage.fit,
			scale = Stage.scale, -- the phone layout scaled up (Persia, 12-27)
		}
		local frame = StageUi.mount(env, hud)
		local ui = made.UIScale
		t.expect(frame.Parent == hud and frame.BackgroundTransparency == 1, "transparent")
		t.expect(frame.AnchorPoint.x == 0.5 and frame.Position.y == 0.5, "centred")
		t.expect(frame.Size.x == 1 and frame.Size.y == 1 and ui.Scale == 1, "a phone: as before")
		t.expect(ui.Parent == frame and ui.Name == "LayoutScale", "its own UIScale")
		hud.AbsoluteSize = { X = 2560, Y = 1022 }
		t.expect(signal.prop == "AbsoluteSize", "watches the safe area")
		signal.fn()
		local s = Stage.scale({ X = 2560, Y = 1022 })
		t.expect(near(ui.Scale, s) and near(frame.Size.y, 1 / s), "21:9 refits on resize")
		t.expect(near(frame.Size.x * s * 2560, 2 * 1022), "pillared at 2:1")
	end)

	t.test("Layers hands out the Stage as get('HUD'); each() keeps the ScreenGuis", function()
		local boxes, new = {}, function(class: string): any
			return { ClassName = class }
		end
		local layers = Layers.new({
			Instance = { new = new },
			Enum = { ZIndexBehavior = {}, ScreenInsets = {} },
			stage = function(gui)
				local box = { Parent = gui }
				table.insert(boxes, box)
				return box
			end,
		})
		t.expect(layers.get("HUD") == boxes[1] and boxes[1].Parent == layers.each()[2], "the box")
		-- A minigame's HUD (#1893): its own ScreenGui, staged in the same box as the HUD.
		t.expect(layers.get("Game") == boxes[2] and boxes[2].Parent == layers.each()[3], "game box")
		t.expect(layers.get("Panels").ClassName == "ScreenGui", "Panels stay unscaled")
	end)
end
