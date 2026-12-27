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
	glideSink = 12, -- studs/s: a slower fall than this, held for `glideAfter`, is a glide
	glideAfter = 0.25, -- seconds (a plain fall passes glideSink a breath after its peak)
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

-- The weighted offset for `joint` in radians about X, Y and Z.
function CharacterPose.offset(
	weights: { [string]: number },
	joint: string
): (number, number, number)
	local x, y, z = 0, 0, 0
	for name, w in weights do
		local row = CharacterPose.POSES[name] and CharacterPose.POSES[name][joint]
		if row and w > 0 then
			x, y, z = x + row[1] * w, y + row[2] * w, z + row[3] * w
		end
	end
	return math.rad(x), math.rad(y), math.rad(z)
end

return CharacterPose
