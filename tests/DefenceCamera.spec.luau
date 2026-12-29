-- DefenceCamera (#1893): the run plays on a fixed high three-quarter frame while the
-- Minigame attribute is "defence"; the whole path fits the area the HUD leaves, Scriptable
-- only for the session, Custom on clear and respawn.
local roblox = require("@lune/roblox")
local DefenceCamera = require("../templates/simulator/src/client/DefenceCamera")
local DefenceMaps = require("../templates/simulator/src/shared/DefenceMaps")

local CX, CZ, HX, HZ = DefenceCamera.bounds(DefenceMaps.MAPS.meadow)

-- A fake session: `attr` is the live attribute, `set` plays its change signal. `cam` is
-- the camera the steps write to; the arena's Channel part marks board (0, 0).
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
			ViewportSize = roblox.Vector2.new(800, 360),
		},
	}
	local channel = { Position = roblox.Vector3.new(160, 24, 0) }
	local arena = {}
	function arena.FindFirstChild(_, name)
		return if name == "Channel" then channel else nil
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
		viewport = function()
			return s.cam.ViewportSize.X, s.cam.ViewportSize.Y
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

-- The board's projected NDC box under the frame for a viewport: nothing past the
-- HUD-free rect.
local function fits(vw: number, vh: number): (number, number, number, number)
	local d, nx, ny = DefenceCamera.frame(HX, HZ, 70, vw, vh)
	local tanV = math.tan(math.rad(35))
	local tanH = tanV * vw / vh
	local wNdc = (HX / d) / tanH -- the board's half-width as an NDC share
	local hNdc = (HZ * math.cos(DefenceCamera.PITCH) / d) / tanV
	return nx - wNdc, nx + wNdc, ny - hNdc, ny + hNdc
end

return function(t)
	-- Meadow's routes span (-161..151) x (-121..111) padded: centre (-5,-5), a narrower
	-- field than the old arena bbox, so trees don't widen the shot.
	t.test("the path's bounds cover every route, not the arena's trees", function()
		t.expect(HX == 156 and HZ == 116, `{HX}x{HZ} half-extents`)
		t.expect(CX == -5 and CZ == -5, "centred just off the board origin")
		t.expect(DefenceCamera.PITCH == math.rad(60), "the steeper 60° pitch")
	end)

	-- On each device the board's projection must sit inside the px rect left after the
	-- side cards, the top strip and the tray: the edges land inside it either way.
	t.test("the board fits the HUD-free rect on the A06, iPhone 17 Pro and iPad", function()
		for _, d in { { 800, 360, "a06" }, { 874, 402, "iphone17pro" }, { 1180, 820, "ipad" } } do
			local vw, vh = d[1], d[2]
			local l, r, b, tp = fits(vw, vh)
			local limL = (2 * DefenceCamera.SIDE / vw - 1)
			local limR = -limL
			local limB = 2 * DefenceCamera.TRAY - 1
			local limT = 1 - 2 * DefenceCamera.TOP
			t.expect(l >= limL, `{d[3]}: the path's west edge shows right of the cards`)
			t.expect(r <= limR, `{d[3]}: the path's east edge clears the cards`)
			t.expect(b >= limB, `{d[3]}: the Anchor clears the tray`)
			t.expect(tp <= limT, `{d[3]}: the Seam clears the chip strip`)
		end
	end)

	t.test("scriptable while the session is defence, custom again on clear", function()
		local s = rig()
		s.set("defence")
		t.expect(s.cam.CameraType == roblox.Enum.CameraType.Scriptable, "held")
		t.expect(s.bound[DefenceCamera.NAME] ~= nil, "step bound")
		s.step()
		local centre = roblox.Vector3.new(160, 24, 0) + roblox.Vector3.new(CX, 0, CZ)
		local off = s.cam.CFrame.Position - centre
		t.expect(off.Y > 100, "high above the board")
		t.expect(off.Z > 0, "south of the path's centre")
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
