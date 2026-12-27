-- CameraFx (#1142): the one camera owner. A punch widens the FOV and eases back to exactly
-- where it was; a shake offsets the pose the camera scripts set and never drifts a still
-- camera; both stack to a cap, skip under Motion's gate and unbind once settled.
local roblox = require("@lune/roblox")
local CameraFx = require("../templates/simulator/src/client/ui/CameraFx")
local Motion = require("../templates/simulator/src/client/ui/Motion")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

local function same(a: any, b: any): boolean
	return (a.Position - b.Position).Magnitude < 1e-5
		and (a.LookVector - b.LookVector).Magnitude < 1e-5
		and (a.UpVector - b.UpVector).Magnitude < 1e-5
end

-- A CameraFx over a fake camera and render step; `on` is Motion's gate.
local function rig()
	local camera = { FieldOfView = 70, CFrame = roblox.CFrame.new(0, 10, 0) }
	local gate = { on = true }
	local view = { current = camera :: any }
	local bound: { [string]: (number) -> () } = {}
	local fx = CameraFx.new({
		motion = {
			enabled = function()
				return gate.on
			end,
		},
		camera = function()
			return view.current
		end,
		bind = function(name, fn)
			bound[name] = fn
		end,
		unbind = function(name)
			bound[name] = nil
		end,
		noise = math.noise,
		angles = roblox.CFrame.Angles,
	})
	local function frames(n: number, before: (() -> ())?)
		for _ = 1, n do
			local fn = bound[CameraFx.NAME]
			if fn then
				if before then
					before()
				end
				fn(1 / 60)
			end
		end
	end
	return fx, camera, gate, bound, frames, view
end

return function(t)
	t.test("camera and world timings are bounded and tween through Motion", function()
		for name, p in Motion.WORLD do
			t.expect(p.time > 0 and p.time <= 2, `{name} runs {p.time} s`)
			t.expect(Motion.PRESET[name] == nil, `{name} is not also a UI preset`)
		end
		t.expect(Motion.PRESET.wipe.time <= 0.18, "the card's sweep is a short UI tween")
	end)

	t.test("a punch widens the FOV, eases back to exactly the base and unbinds", function()
		local fx, camera, _, bound, frames = rig()
		fx.punch(4)
		t.expect(bound[CameraFx.NAME] ~= nil, "bound while it runs")
		frames(1)
		t.expect(camera.FieldOfView > 73 and camera.FieldOfView <= 74, `kick {camera.FieldOfView}`)
		local last = camera.FieldOfView
		frames(5)
		t.expect(camera.FieldOfView < last, "easing back")
		frames(120)
		t.expect(near(camera.FieldOfView, 70), `back to base, got {camera.FieldOfView}`)
		t.expect(bound[CameraFx.NAME] == nil, "unbound once settled")
	end)

	t.test("punches stack to the cap and follow a base FOV someone else changes", function()
		local fx, camera, _, _, frames = rig()
		for _ = 1, 10 do
			fx.punch(4)
		end
		frames(1)
		t.expect(camera.FieldOfView <= 70 + CameraFx.MAX_PUNCH, "capped")
		camera.FieldOfView += 10 -- a settings slider moves the base mid-punch
		frames(120)
		t.expect(near(camera.FieldOfView, 80), `the new base kept, got {camera.FieldOfView}`)
	end)

	t.test("a replaced camera gets its pose back and the new one carries on", function()
		local fx, camera, _, _, frames, view = rig()
		local start = camera.CFrame
		fx.punch(4)
		fx.shake(1)
		frames(2)
		view.current = { FieldOfView = 70, CFrame = start } -- CurrentCamera changes mid-effect
		frames(1)
		t.expect(near(camera.FieldOfView, 70) and same(camera.CFrame, start), "old one handed back")
		t.expect(view.current.FieldOfView > 70, "the new camera carries the punch on")
	end)

	t.test("a shake leaves a still camera where it was, and rides a moving one", function()
		local fx, camera, _, _, frames = rig()
		local start = camera.CFrame
		fx.shake(1.5)
		frames(3)
		t.expect(camera.CFrame ~= start, "the view wobbles")
		frames(120)
		t.expect(same(camera.CFrame, start), "no drift on a camera nobody moves")
		local script = roblox.CFrame.new(5, 10, 0) -- a camera script re-posing every frame
		fx.shake(1)
		frames(10, function()
			camera.CFrame = script
		end)
		local d = camera.CFrame.Position - script.Position
		t.expect(d.Magnitude < 1e-4 and camera.CFrame ~= script, "a turn on top of its pose")
	end)

	t.test("Motion's gate skips new effects and settles running ones at once", function()
		local fx, camera, gate, bound, frames = rig()
		gate.on = false
		fx.punch(4)
		fx.shake(1)
		t.expect(bound[CameraFx.NAME] == nil and camera.FieldOfView == 70, "reduced: nothing")
		gate.on = true
		local start = camera.CFrame
		fx.punch(4)
		fx.shake(1)
		frames(2)
		gate.on = false -- the player turns on Reduced Motion mid-effect
		frames(1)
		t.expect(near(camera.FieldOfView, 70) and same(camera.CFrame, start), "restored")
		t.expect(bound[CameraFx.NAME] == nil, "unbound")
		fx.punch(2)
		fx.stop()
		t.expect(bound[CameraFx.NAME] == nil and camera.FieldOfView == 70, "stop hands it back")
	end)
end
