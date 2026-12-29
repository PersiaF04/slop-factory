-- DefenceCamera (#1893): the run plays on a fixed high three-quarter frame while the
-- Minigame attribute is "defence"; Scriptable only then, Custom on clear and respawn.
local roblox = require("@lune/roblox")
local DefenceCamera = require("../templates/simulator/src/client/DefenceCamera")

-- A fake session: `attr` is the live attribute, `set` plays its change signal. `cam` is
-- the camera the steps write to; the arena reports a fixed bounding box.
local function rig(startAttr: string?)
	local s = {
		attr = startAttr,
		fns = {} :: { () -> () },
		respawned = {} :: { () -> () },
		bound = {} :: { [string]: () -> () },
		cam = {
			CameraType = roblox.Enum.CameraType.Custom,
			CFrame = roblox.CFrame.new(),
			FieldOfView = 70,
			ViewportSize = roblox.Vector2.new(390, 844),
		},
	}
	local arena = {}
	function arena.GetBoundingBox()
		return roblox.CFrame.new(0, 60, 300), roblox.Vector3.new(320, 24, 260)
	end
	DefenceCamera.new({
		rbx = roblox,
		camera = function()
			return s.cam
		end,
		arena = function()
			return arena
		end,
		fov = function()
			return s.cam.FieldOfView
		end,
		aspect = function()
			return s.cam.ViewportSize.X / s.cam.ViewportSize.Y
		end,
		active = function()
			return s.attr
		end,
		watch = function(fn)
			table.insert(s.fns, fn)
		end,
		respawn = function(fn)
			table.insert(s.respawned, fn)
		end,
		bind = function(name, fn)
			s.bound[name] = fn
		end,
		unbind = function(name)
			s.bound[name] = nil
		end,
	})
	function s.set(attr: string?)
		s.attr = attr
		for _, fn in s.fns do
			fn()
		end
	end
	function s.step()
		s.bound[DefenceCamera.NAME]()
	end
	function s.respawn()
		for _, fn in s.respawned do
			fn()
		end
	end
	return s
end

return function(t)
	-- The frame fits the narrower angle: a 320x260 board on a portrait phone is limited
	-- by its width (hHalf < vHalf), so the camera stands far enough to see all 320 studs.
	t.test("frame fits the board's width on portrait, closer on landscape", function()
		local ox, oy, oz = DefenceCamera.frame(320, 260, 70, 390 / 844)
		local dist = math.sqrt(ox * ox + oy * oy + oz * oz)
		local hHalf = math.atan(math.tan(math.rad(35)) * (390 / 844))
		t.expect(dist >= (160 / math.tan(hHalf)) * DefenceCamera.FIT - 1, "portrait width fits")
		local lx, _, lz = DefenceCamera.frame(320, 260, 70, 844 / 390)
		t.expect(math.sqrt(lx * lx + lz * lz) < dist, "wider aspect stands closer")
		t.expect(oy > 0 and oz > 0, "above and south of the board")
		t.expect(math.abs(ox) > 0, "swung off south for the three-quarter read")
	end)

	t.test("scriptable while the session is defence, custom again on clear", function()
		local s = rig()
		s.set("defence")
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Scriptable, "held")
		t.expect(s.bound[DefenceCamera.NAME] ~= nil, "step bound")
		s.step()
		local off = s.cam.CFrame.Position - roblox.Vector3.new(0, 60, 300)
		t.expect(off.Y > 100, "high above the arena")
		t.expect(off.Z > 0, "south of the board's centre")
		s.set(nil)
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Custom, "released")
		t.expect(s.bound[DefenceCamera.NAME] == nil, "step unbound")
	end)

	t.test("another game's session never holds; respawn releases", function()
		local s = rig()
		s.set("race")
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Custom, "race is not ours")
		s.set("defence")
		s.respawn()
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Custom, "respawn released")
		t.expect(s.bound[DefenceCamera.NAME] == nil, "unbound")
		-- the next attr change picks the session back up while it still reads defence
		s.set("defence")
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Scriptable, "re-held")
	end)

	t.test("a session already live at mount holds immediately", function()
		local s = rig("defence") -- check() at mount reads the attr already set
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Scriptable, "held at mount")
		t.expect(s.bound[DefenceCamera.NAME] ~= nil, "step bound")
	end)
end
