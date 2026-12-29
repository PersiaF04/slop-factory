-- RaceBot (#1862 R2): seeded pace in 0.95–1.0 of SPEED (#1756: a tighter field on a
-- cross-map lap), spline positions, and a burst only on the straights with a cooldown
-- between spends.
local RaceBot = require("../templates/simulator/src/shared/RaceBot")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local S, track = RaceTrack, RaceTracks[1]
local len = RaceTrack.length(track)

local function rng(v: number): () -> number
	return function()
		return v
	end
end

return function(t)
	t.test("the bot rides the spline at its seeded pace", function()
		local b = RaceBot.new(rng(0.5), "Patch")
		t.expect(math.abs(b.pace - 1.04) < 1e-9 and b.bot, "paced 1.0–1.08")
		local p0 = RaceBot.step(b, RaceTrack, track, len, 0, 0, rng(0.9))
		t.expect(p0.x == track.points[1].x, "starts at point one")
		local before = b.u
		RaceBot.step(b, RaceTrack, track, len, 0, 1, rng(0.9))
		local want = RaceTrack.speedOf(track) * 1.04 / len
		t.expect(math.abs(b.u - before - want) < 1e-9, "a second of pace")
	end)

	t.test("boosts on a straight, never twice inside the cooldown", function()
		local b = RaceBot.new(rng(0.9), "Wisp") -- greed = 0.94, rolls pass at 0.5
		-- drive onto a straight first
		for i = 1, 40 do
			RaceBot.step(b, RaceTrack, track, len, i * 0.1, 0.1, rng(0.5))
		end
		local u0 = b.u
		RaceBot.step(b, RaceTrack, track, len, 5, 0.1, rng(0.5))
		if b.boostUntil > 5 then -- it found a straight and spent
			local u1 = b.u
			RaceBot.step(b, RaceTrack, track, len, 5.1, 0.1, rng(0.5))
			t.expect(
				b.boostUntil < 5.1 + RaceTrack.BOOST.seconds - 0.09
					or b.boostUntil == 5 + RaceTrack.BOOST.seconds,
				"no double spend"
			)
			t.expect(b.u > u1, "the burst moves it")
		else
			t.expect(b.u > u0, "no straight, no spend")
		end
	end)

	t.test("a hands-off lap lands behind the median bot (#1902 R15)", function()
		-- RaceFly's rule with zero input: heading holds except the safety net —
		-- engages past 45 deg off the next gate at 0.35 rad/s, releases aligned —
		-- plus the same stray rule (3 s far → seat before the gate).
		local speed, dt = S.speedOf(track), 0.1
		local pos = S.at(track, 0)
		local dir = S.frame(track, 0).tan
		local nextI, secs, engaged, far = 1, 0, false, 0
		local disc2 = (track.radius * S.RING_SCALE) ^ 2
		for _ = 1, 30000 do
			local ring = S.ring(track, nextI)
			local gx, gy, gz = ring.x - pos.x, ring.y - pos.y, ring.z - pos.z
			local d2 = gx * gx + gy * gy + gz * gz
			if d2 <= disc2 then
				nextI = nextI % S.CHECKPOINTS + 1
				if nextI == 1 then
					break -- one lap down
				end
			end
			local cos = math.clamp(
				(dir.x * gx + dir.y * gy + dir.z * gz) / math.max(math.sqrt(d2), 1e-6),
				-1,
				1
			)
			local off = math.acos(cos)
			if off > math.rad(45) then
				engaged = true
			elseif off < math.rad(6) then
				engaged = false
			end
			if engaged then
				dir = S.steer(dir, { x = gx, y = gy, z = gz }, 0.35 * dt)
			end
			pos = {
				x = pos.x + dir.x * speed * dt,
				y = pos.y + dir.y * speed * dt,
				z = pos.z + dir.z * speed * dt,
			}
			local snap
			snap, far = S.returnIn(S.stray(track, pos, ring), far, dt)
			if snap then
				local seat = S.seat(track, nextI)
				local dx, dy, dz = ring.x - seat.x, ring.y - seat.y, ring.z - seat.z
				local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
				pos = seat
				dir = { x = dx / dl, y = dy / dl, z = dz / dl }
				far = 0
			end
			secs += dt
		end
		t.expect(nextI == 1, "the safety net still finishes the lap")
		local paces = {}
		for i = 1, 7 do
			table.insert(paces, RaceBot.new(rng(0.04 + i * 0.13), "b").pace)
		end
		table.sort(paces)
		t.expect(paces[1] >= 1.0 and paces[7] <= 1.08, "bots pace 1.0–1.08")
		local medLap = len / (speed * paces[4])
		t.expect(secs > medLap, "hands-off lands behind the median bot")
	end)
end
