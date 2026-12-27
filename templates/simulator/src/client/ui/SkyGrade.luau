--!strict
-- SkyGrade (#1142, change 11 of #1131): the sky grade toward the zone the player just entered.
-- Band i (shared/SkyBands) mixes the place's own Atmosphere Color and Decay toward its grade's
-- tint by the grade's weight and scales its Density, on Motion's "grade" timing; SpaceSky turns
-- the Lighting itself to night above the space floor. The place's look is the Atmosphere the
-- server built, read again whenever the server changed it since this module's last grade (a
-- weekend storm), so a grade never paints a stale look over the server's.
--
--   local grade = SkyGrade.new({ motion = env.motion, lighting = Lighting, ... })
--   grade.to(3)                              -- ease toward band 3's sky
local SkyGrade = {}

SkyGrade.OWNED = "ZoneGrade" -- a place's own per-zone grade under Lighting
SkyGrade.EPSILON = 1e-3 -- Atmosphere stores float32: a read-back within this is our own value

export type Env = {
	motion: any, -- the client's Motion
	lighting: any, -- Lighting
	Color3: any,
	bands: { any }, -- SkyBands.list(config)
	grade: (bands: { any }, i: number) -> any, -- SkyBands.grade
}

local function close(a: any, b: any): boolean
	if type(a) == "number" then
		return math.abs(a - b) < SkyGrade.EPSILON
	end
	local e = SkyGrade.EPSILON
	return math.abs(a.R - b.R) < e and math.abs(a.G - b.G) < e and math.abs(a.B - b.B) < e
end

function SkyGrade.new(env: Env)
	-- The place's look, the Atmosphere it was read from, and the goal this module last set.
	local base, air, last, busy = nil :: any, nil :: any, nil :: any, false

	local function changed(a: any): boolean
		return not last
			or not (close(a.Color, last.Color) and close(a.Decay, last.Decay))
			or not close(a.Density, last.Density)
	end

	local g = {}
	function g.to(i: number)
		local a = env.lighting:FindFirstChildWhichIsA("Atmosphere")
		-- A place that grades its own zones (Kite Rush's ZoneSky makes Lighting.ZoneGrade) owns
		-- the Atmosphere: two writers would fight, so this grade stands down.
		if not a or env.lighting:FindFirstChild(SkyGrade.OWNED) then
			return
		end
		-- A new Atmosphere, or a settled one not where we left it: that is the server's look now.
		if a ~= air or not busy and changed(a) then
			base, air = { Color = a.Color, Decay = a.Decay, Density = a.Density }, a
		end
		local grade = env.grade(env.bands, i)
		local tint, w = env.Color3.fromHex(grade.tint), grade.weight
		local goal = {
			Color = base.Color:Lerp(tint, w),
			Decay = base.Decay:Lerp(tint, w),
			Density = math.clamp(base.Density * grade.density, 0, 1),
		}
		last = goal
		local tween = env.motion.tween(a, "grade", goal)
		busy = tween ~= nil
		if tween then
			tween.Completed:Once(function() -- also on a cancel, when a newer grade takes over
				if last == goal then
					busy = false
				end
			end)
		end
	end
	return table.freeze(g)
end

return table.freeze(SkyGrade)
