-- CritterClips (#1756 AN1): Blender-baked segment clips sample smoothly and place each
-- segment's mesh around its pivot at any scale.
local roblox = require("@lune/roblox")
local CritterClips = require("../templates/simulator/src/shared/CritterClips")

local HALF = math.sqrt(0.5)
local RIG = {
	height = 2,
	segments = {
		Body = { centre = { 0, 0, 0 }, pivot = { 0, 0, 0 } },
		Key = { centre = { 0, 0.5, 1 }, pivot = { 0, 0.5, 0.5 } },
	},
	clips = {
		spin = {
			fps = 2,
			loop = true,
			frames = {
				{ Key = { 0, 0, 0, 0, 0, 0, 1 } },
				{ Key = { 0, 1, 0, 0, 0, HALF, HALF } }, -- a quarter turn about Z, lifted 1
				{ Key = { 0, 0, 0, 0, 0, 0, 1 } },
			},
		},
		hit = {
			fps = 2,
			loop = false,
			frames = { { Body = { 0, 0, 0, 0, 0, 0, 1 } }, { Body = { 0, 0, -1, 0, 0, 0, 1 } } },
		},
	},
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-3
end

return function(t)
	t.test("sampling blends frames, loops wrap and one-shots hold the end", function()
		local spin = RIG.clips.spin
		t.expect(CritterClips.length(spin) == 1, "two steps at 2 fps")
		local mid = CritterClips.sample(spin, 0.25).Key
		t.expect(near(mid[2], 0.5), `halfway up {mid[2]}`)
		t.expect(near(mid[6] ^ 2 + mid[7] ^ 2, 1), "the blended turn stays a unit quaternion")
		t.expect(near(CritterClips.sample(spin, 1.5).Key[2], 1), "1.5 s wraps to the peak")
		t.expect(near(CritterClips.sample(RIG.clips.hit, 9).Body[3], -1), "a one-shot holds")
		t.expect(CritterClips.sample(spin, 0).Body == nil, "unmoved segments are left out")
	end)

	t.test("offsets turn a segment about its pivot and scale with the critter", function()
		local rest = CritterClips.offsets(roblox, RIG, {}, 2)
		t.expect(near(rest.Key.Position.Z, 2) and near(rest.Key.Position.Y, 1), "rest: centre x2")
		local peak = CritterClips.offsets(roblox, RIG, CritterClips.sample(RIG.clips.spin, 0.5), 1)
		-- the key's centre sits 0.5 past its pivot on Z; a turn about Z leaves that, lifts by 1
		t.expect(
			near(peak.Key.Position.Z, 1) and near(peak.Key.Position.Y, 1.5),
			`{peak.Key.Position}`
		)
		local _, _, _, r00 = peak.Key:GetComponents()
		t.expect(near(r00, 0), "a quarter turn about Z")
		t.expect(near(peak.Body.Position.Magnitude, 0), "the body stays at the centre")
	end)
end
