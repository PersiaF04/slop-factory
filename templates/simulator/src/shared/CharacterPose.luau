--!strict
-- CharacterPose (#1217, part of #1175): the pure rules behind the flyers' character states.
-- Each state is a row of R15 joint offsets in degrees, layered on top of the walk and idle
-- animations. The states are hold (a kite out: the string hand up), pull (a tap's tug),
-- glide (riding the kite down), flare (the braking landing after a glide or a dive) and
-- celebrate (a level up). Weights ease between them, so a state change blends and never pops.
-- When the owner's Studio session supplies the Animation Graph (Simulator.PoseGraph), its
-- "State" parameter takes the picked state's name and these offsets stand down.
--
--   local state = CharacterPose.pick({ kite = true, grounded = false, slowFall = 0.4, ... })
--   weights = CharacterPose.blend(weights, state, dt, gated)
--   local x, y, z = CharacterPose.offset(weights, "RightShoulder")   -- radians
local CharacterPose = {}

CharacterPose.STATES = table.freeze({ "hold", "pull", "glide", "flare", "celebrate" })
CharacterPose.JOINTS = table.freeze({
	"Root",
	"Neck",
	"RightShoulder",
	"LeftShoulder",
	"Waist",
	"RightHip",
	"LeftHip",
	"RightKnee",
	"LeftKnee",
})

-- Degrees about each joint's X, Y, Z (R15 joint frames: +X raises a limb forward).
CharacterPose.POSES = table.freeze({
	hold = { RightShoulder = { 70, 0, 12 } },
	pull = { RightShoulder = { 95, 0, 8 }, LeftShoulder = { 60, 0, -8 }, Waist = { -12, 0, 0 } },
	-- Flying with the kite like a glider rider (Persia, 12-27): the body lies along the glide
	-- (Root pitched forward), the head lifts to look ahead, the arms reach to the bar and the
	-- legs trail behind. Not standing upright in mid-air.
	glide = {
		Root = { -72, 0, 0 },
		Neck = { 50, 0, 0 },
		RightShoulder = { 150, 0, 12 },
		LeftShoulder = { 150, 0, -12 },
		Waist = { 8, 0, 0 },
		RightHip = { -4, 0, 4 },
		LeftHip = { -12, 0, -4 },
		RightKnee = { -6, 0, 0 },
		LeftKnee = { -16, 0, 0 },
	},
	flare = {
		RightShoulder = { 120, 0, 40 },
		LeftShoulder = { 120, 0, -40 },
		Waist = { -16, 0, 0 },
		RightHip = { 20, 0, 0 },
		LeftHip = { 20, 0, 0 },
	},
	celebrate = {
		RightShoulder = { 170, 0, 30 },
		LeftShoulder = { 170, 0, -30 },
		Waist = { -6, 0, 0 },
	},
})

CharacterPose.TUNING = table.freeze({
	ease = 8, -- weight a second toward the picked state
	glideSink = 15, -- studs/s: a slower fall than this, held for `glideAfter`, is a glide (the dive kite falls at 14)
	glideAfter = 0.25, -- seconds (a plain fall passes glideSink a breath after its peak)
	glideFast = 20, -- studs/s sideways: a fast airborne carry can drop farther and still be a glide
	glideDrop = 35, -- studs/s down at glideFast; a dive's tuck falls far faster
	leanTurn = 2.5, -- radians/s of horizontal turn for a full lean
	flare = 0.45, -- seconds of flare after a glide or a dive lands
	celebrate = 1.4, -- seconds a level up celebrates
	pull = 0.08, -- the tug (0..1) that counts as a pull
})

export type Input = {
	kite: boolean, -- a kite is out (the KiteGrip attachment)
	grounded: boolean,
	slowFall: number, -- seconds airborne at no more than glideSink
	sinceFlare: number, -- seconds since a glide or a dive landed
	sinceCheer: number, -- seconds since a level up
	tug: number, -- the string's tug, 0..1 (yours only)
}

export type Move = { lean: number?, boost: number? } -- -1 left..1 right, 0..1 risen

-- The state for this frame, or nil for none (no kite and nothing to cheer).
function CharacterPose.pick(i: Input): string?
	local k = CharacterPose.TUNING
	if i.sinceCheer < k.celebrate then
		return "celebrate"
	elseif not i.kite then
		return nil
	elseif i.grounded and i.sinceFlare < k.flare then
		return "flare"
	elseif not i.grounded and i.slowFall >= k.glideAfter then
		return "glide"
	elseif i.tug >= k.pull then
		return "pull"
	end
	return "hold"
end

-- The signed lean for a horizontal velocity change, -1 left to 1 right. Right turns are
-- positive; tiny or stopping motion holds no lean. Pure x/z so specs need no engine Vector3.
function CharacterPose.turnLean(ax: number, az: number, bx: number, bz: number, dt: number): number
	local am, bm = math.sqrt(ax * ax + az * az), math.sqrt(bx * bx + bz * bz)
	if am < 1 or bm < 1 then
		return 0
	end
	local nx, nz, mx, mz = ax / am, az / am, bx / bm, bz / bm
	local dot = math.clamp(nx * mx + nz * mz, -1, 1)
	local cross = nz * mx - nx * mz -- a x b's Y: negative when the turn is to the right
	local rate = math.atan2(math.abs(cross), dot) / math.max(dt, 1e-3)
	return math.clamp(rate / CharacterPose.TUNING.leanTurn, -1, 1) * (if cross < 0 then 1 else -1)
end

-- Weights eased toward `state` (1) and away from the rest (0); a snap when gated.
function CharacterPose.blend(
	weights: { [string]: number },
	state: string?,
	dt: number,
	gated: boolean?
)
	local out, step = {}, if gated then 1 else math.min(dt * CharacterPose.TUNING.ease, 1)
	for _, name in CharacterPose.STATES do
		local w = weights[name] or 0
		local goal = if name == state then 1 else 0
		out[name] = w + (goal - w) * step
	end
	return out
end

-- The weighted offset for `joint` in radians about X, Y and Z. During the glide `move`
-- banks the root into the turn and a boost lifts chest, arms and legs into the rise.
function CharacterPose.offset(
	weights: { [string]: number },
	joint: string,
	move: Move?
): (number, number, number)
	local x, y, z = 0, 0, 0
	for name, w in weights do
		local row = CharacterPose.POSES[name] and CharacterPose.POSES[name][joint]
		if row and w > 0 then
			x, y, z = x + row[1] * w, y + row[2] * w, z + row[3] * w
		end
	end
	local g = weights.glide or 0
	if g > 0 and move then
		local lean, boost = (move.lean or 0) * g, (move.boost or 0) * g
		if joint == "Root" then
			x, z = x + boost * 10, z - lean * 24
		elseif joint == "Waist" then
			x, z = x + boost * 4, z - lean * 8
		elseif
			joint == "Neck"
			or joint == "RightShoulder"
			or joint == "LeftShoulder"
			or joint == "RightKnee"
			or joint == "LeftKnee"
		then
			x += boost * 8 -- head, arms and trailing legs rise into the boost
		end
	end
	return math.rad(x), math.rad(y), math.rad(z)
end

return CharacterPose
