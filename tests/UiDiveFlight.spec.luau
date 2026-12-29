-- Kite Dive's flight (#1167): the trail handed to DiveRings on Skydive.path; the fall steered
-- toward Skydive.velocity with gravity cancelled; no steering once down; all unhooked on stop.
local DiveFlight = require("../templates/simulator/src/client/ui/DiveFlight")
local FakeUi = require("./FakeUi")
local Skydive = require("../templates/simulator/src/shared/Skydive")
local roblox = require("@lune/roblox")

local SPEC = {
	drift = 240,
	height = 700,
	rings = { count = 3, radius = 12 },
	fall = { dive = 80, tuck = 140, glide = 14, steer = 55 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
}
local AT = { seed = 7, drop = { x = 240, y = 800, z = 300 }, land = { x = 0, y = 100, z = 300 } }
local V = roblox.Vector3

local function rig()
	local rbx, _, instance = FakeUi.world()
	local character, root, humanoid = instance("Model"), instance("Part"), instance("Humanoid")
	root.Name, root.Parent, humanoid.Parent = "HumanoidRootPart", character, character
	root.AssemblyLinearVelocity, root.Position = V.zero, V.new(240, 800, 300)
	humanoid.FloorMaterial, humanoid.MoveDirection = roblox.Enum.Material.Air, V.zero
	local camera = { CFrame = roblox.CFrame.lookAt(V.zero, V.new(0, -1, 0.001)) }
	local w = { root = root, humanoid = humanoid, feel = {}, rings = {} }
	local function note(into, key)
		return function(...)
			into[key] = if select("#", ...) > 0 then { ... } else true
		end
	end
	w.flight = DiveFlight.new({
		spec = SPEC,
		Skydive = Skydive,
		rbx = rbx,
		feel = {
			start = note(w.feel, "start"),
			update = note(w.feel, "f"),
			stop = note(w.feel, "stop"),
		},
		rings = {
			show = note(w.rings, "show"),
			pass = note(w.rings, "pass"),
			clear = note(w.rings, "clear"),
		},
		world = { Gravity = 196.2 },
		character = function()
			return character
		end,
		camera = function()
			return camera
		end,
		onStep = function(fn)
			w.step = fn
			return function()
				w.step = nil
			end
		end,
	})
	function w.fall(frames: number)
		for _ = 1, frames do
			w.step(1 / 60)
			root.AssemblyLinearVelocity -= V.new(0, 196.2 / 60, 0) -- the engine's gravity
		end
	end
	return w
end

return function(t)
	t.test("a dive hands its trail to DiveRings, and the server's counts", function()
		local w = rig()
		w.flight.start(AT)
		local path, shown = Skydive.path(SPEC, AT.drop, AT.land, AT.seed), w.rings.show[1]
		t.expect(#shown == 3 and shown[2].y == path[2].y, "the server's path")
		w.flight.ring(2)
		t.expect(w.rings.pass[1] == 2, "a counted ring")
	end)

	t.test("looking down tucks; the open kite glides; landed stops steering", function()
		local w = rig()
		w.flight.start(AT)
		w.fall(240)
		local v = w.root.AssemblyLinearVelocity
		t.expect(math.abs(v.Y + SPEC.fall.tuck) < 1, `settles at the tuck, {v.Y}`)
		t.expect(w.feel.start[1] == w.root and w.feel.f[2] > 0.8 and not w.feel.f[3], "feel")
		w.flight.flare()
		w.fall(240)
		t.expect(math.abs(w.root.AssemblyLinearVelocity.Y + SPEC.fall.glide) < 0.5, "a glide")
		w.flight.start({ seed = 7, drop = AT.drop, land = AT.land, tutorial = true })
		w.fall(240)
		t.expect(math.abs(w.root.AssemblyLinearVelocity.Y + SPEC.fall.tuck * 0.5) < 1, "half")
		w.flight.flare()
		w.fall(240)
		t.expect(math.abs(w.root.AssemblyLinearVelocity.Y + SPEC.fall.glide) < 0.5, "glide")
		w.humanoid.FloorMaterial = roblox.Enum.Material.Grass
		w.root.AssemblyLinearVelocity = V.zero
		w.step(1 / 60)
		t.expect(w.root.AssemblyLinearVelocity == V.zero and w.feel.f[3], "down: no steering")
		local speed, height = w.flight.reading()
		t.expect(speed == 0 and height == 700, "the HUD's reading")
		w.flight.stop()
		t.expect(w.step == nil and w.feel.stop and w.rings.clear, "unhooked and cleared")
		t.expect(select(2, w.flight.reading()) == nil, "no reading between dives")
	end)
end
