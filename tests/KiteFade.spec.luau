-- KiteFade (#1170): kites in the way fade and return; saved views set the floor; critters follow.
local KiteFade = require("../templates/simulator/src/client/KiteFade")
local KitePaint = require("../templates/simulator/src/client/KitePaint")
local KiteView = require("../templates/simulator/src/shared/KiteView")
local F = require("./KiteFakes")

local function v(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

local function flyer(id: number, at)
	local character = F.node("Model")
	F.add(character, F.node("Part", { Name = "HumanoidRootPart", Position = v(0, 0, 0) }))
	local pets = F.add(character, F.node("Model", { Name = "Pets" }))
	F.add(pets, F.node("Part"))
	F.add(pets, F.node("RopeConstraint", { Visible = true }))
	local kite = F.node("Model", { attrs = { Flyer = id } })
	F.add(kite, F.node("Part"))
	function kite.GetBoundingBox()
		return { Position = at }, { Magnitude = 4 }
	end
	return { UserId = id, Character = character }, kite, pets
end

-- You at the origin and the camera behind you; your kite frames the sky, clear of the view.
local function rig(theirsAt)
	local s = { gui = { ReducedMotionEnabled = false } }
	local ws = F.node("Workspace", { ChildAdded = F.signal(), ChildRemoved = F.signal() })
	ws.CurrentCamera = { CFrame = { Position = v(0, 10, 60), LookVector = v(0, 0, -1) } }
	s.me, s.mine, s.myPets = flyer(1, v(0, 60, -80))
	s.them, s.theirs, s.theirPets = flyer(2, theirsAt)
	F.add(ws, s.mine)
	local players = { LocalPlayer = s.me }
	function players.GetPlayerByUserId(_, id)
		return if id == 1 then s.me elseif id == 2 then s.them else nil
	end
	s.fade = KiteFade.mount({
		view = KiteView,
		players = players,
		workspace = ws,
		gui = s.gui,
		onStep = function(fn)
			s.step = fn
		end,
		paint = KitePaint.new(F.Seq, F.Key),
	})
	ws.ChildAdded:Fire(F.add(ws, s.theirs)) -- a kite built after the mount
	ws.ChildAdded:Fire(F.add(ws, F.node("Model"))) -- no Flyer: never touched
	return s
end

local function alpha(root)
	return root.kids[1].LocalTransparencyModifier or 0
end

return function(t)
	local fade = KiteView.TUNING.fade

	t.test("a kite on the sight line eases to the fade with its critters, and back", function()
		local s = rig(v(0, 5, 30))
		s.step(0.1)
		t.expect(math.abs(alpha(s.theirs) - 0.1 * KiteView.TUNING.rate) < 1e-9, "easing")
		for _ = 1, 10 do
			s.step(0.1)
		end
		t.expect(alpha(s.theirs) == fade and alpha(s.theirPets) == fade)
		t.expect(alpha(s.mine) == 0 and alpha(s.myPets) == 0, "a clear kite is untouched")
		function s.theirs.GetBoundingBox()
			return { Position = v(80, 40, -80) }, { Magnitude = 4 }
		end
		s.gui.ReducedMotionEnabled = true -- the device's setting: one frame swaps
		s.step(0.016)
		t.expect(alpha(s.theirs) == 0 and alpha(s.theirPets) == 0, "clear again")
	end)

	t.test("Hide drops their kite and line; Faded fades yours; Show restores", function()
		local s = rig(v(80, 40, -80))
		s.fade.apply({ otherKites = "hide", myKite = "faded", reducedMotion = true })
		s.step(0.016)
		t.expect(alpha(s.theirs) == 1 and s.theirPets.kids[2].Visible == false)
		t.expect(alpha(s.mine) == fade and s.myPets.kids[2].Visible == true)
		s.fade.apply({ otherKites = "show", myKite = "show", reducedMotion = true })
		s.step(0.016)
		t.expect(alpha(s.theirs) == 0 and alpha(s.mine) == 0 and s.theirPets.kids[2].Visible)
	end)
end
