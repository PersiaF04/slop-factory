--!strict
-- Ring Rush's course view (#1756 G3, #1815): the ring string drawn in the sky from
-- (seed, difficulty) — the server holds no ring parts. The intro Sync carries the seed;
-- RingCourse.course(seed, difficulty) lists RINGS (40) rings relative to the start hoop
-- (`start()`'s pivot, heading +z); the pool draws the next LIVE, passed rings' bodies serving
-- the ones beyond. Each ring is a pooled body of SEG small parts plus a
-- faint inner disc (the perfect target), facing along the course. Swaying rings drift on
-- RingCourse.at on the injected game clock, so hit-stop bends them.
--
-- States (nextI = the run's ring): next is bright with a beam from the kite, next+1 is
-- dimmer, the rest faint; passed rings pop and hide; rings the run skips flash red once
-- and fade. A root passing within ring.r of a ring at or after `next` fires claim(i)
-- once — the server judges, the client never scores. A screen-edge arrow points at the
-- next ring while it's off-screen (camera dep).
--
--   view.render({ id = "ring", phase = "intro", seed = s, difficulty = 3 })  -- arms
--   view.step()                                                            -- a frame
--   view.render(nil)                                                       -- parks all

local RingRushView = {}

RingRushView.ID = "ring" -- the hub's minigame id
RingRushView.FLASH = 0.5 -- seconds a skipped ring holds its red flash

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum/UDim2/Vector2
	S: any, -- shared/RingCourse
	bodies: any, -- client/RingBodies (injected: specs can't evaluate script.Parent)
	parent: any, -- where ring models live (workspace or a folder)
	start: () -> any, -- the start hoop's pivot CFrame; the course hangs off it
	now: () -> number, -- the game clock (Juice.now at mount)
	where: () -> { number }?, -- the local root in course space { x, y, z }
	claim: (i: number) -> (), -- fires the catch remote; once per ring
	fx: any?, -- FxPool: fx.pop on a passed ring (optional)
	layer: any?, -- the 2D parent for the off-screen arrow (optional)
	toScreen: ((pos: { number }) -> ({ x: number, y: number }, boolean))?, -- camera dep
	bulkMove: (parts: { any }, cframes: { any }) -> (), -- workspace.BulkMoveTo
}

function RingRushView.mount(deps: Deps)
	local rbx, S, bulkMove = deps.rbx, deps.S, deps.bulkMove
	local B, v = deps.bodies, rbx.Vector3.new
	local UDim2 = rbx.UDim2
	local pool = B.pool(rbx, deps.parent, bulkMove)
	-- The disc's cylinder axis is X; tilt it into the ring plane's normal (Z).
	local tilt = rbx.CFrame.Angles and rbx.CFrame.Angles(0, math.pi / 2, 0) or rbx.CFrame.new()
	local course: { any } = {}
	local t0: number?
	local nextI, taken = 1, {}
	local flashing: { [number]: number } = {}

	local function parkAll()
		pool.parkAll()
		course, t0, nextI, taken, flashing = {}, nil, 1, {}, {}
	end

	local api = {}
	local arrow: any = nil
	if deps.layer and deps.toScreen then
		arrow = rbx.Instance.new("TextLabel")
		arrow.Name, arrow.Text, arrow.Visible = "RingArrow", "▲", false
		arrow.BackgroundTransparency, arrow.TextSize, arrow.TextColor3 =
			1, 18, rbx.Color3.fromHex(B.COLORS.next)
		arrow.Size = UDim2.fromScale(0.07, 0.07)
		arrow.AnchorPoint, arrow.Parent = rbx.Vector2.new(0.5, 0.5), deps.layer
	end
	-- The soft beam from the kite to the next ring: one part, stretched per step.
	local beam = rbx.Instance.new("Part")
	beam.Name, beam.Anchored, beam.CanCollide = "Beam", true, false
	beam.Color, beam.Transparency, beam.Parent = rbx.Color3.fromHex(B.COLORS.next), 0.6, deps.parent

	-- A Sync payload for this minigame (or nil to park): the seed rides intro (or the
	-- first play Sync); a play Sync's hud.ring is the run's `next`.
	function api.render(state: any)
		if not (state and state.id == RingRushView.ID) then
			parkAll()
			return
		end
		if (state.phase == "intro" or state.phase == "play") and state.seed then
			course = S.course(state.seed, state.difficulty or 1).rings
			t0, nextI, taken, flashing = deps.now(), 1, {}, {}
		elseif state.phase == "play" and state.hud then
			local now = deps.now()
			for i = nextI, (state.hud.ring or nextI) - 1 do -- rings the run moved past
				if not taken[i] then
					flashing[i] = now + RingRushView.FLASH -- skipped: flash red once
				end
			end
			nextI = state.hud.ring or nextI
		else
			parkAll() -- result or anything past play: the run's over
		end
	end

	-- Once a frame: sway each live ring to its spot, light the next two, flash skipped
	-- ones red, and claim a ring the root reaches (once each). CFrame.lookAt poses the
	-- ring at its swayed spot facing the next ring's swayed spot.
	function api.step()
		if t0 == nil then
			return
		end
		local clock = deps.now()
		local now, parts, cframes = clock - (t0 :: number), {}, {}
		local root, nextPos = deps.where(), nil
		local lead = nextI -- claimed rings lead until the next sync lands
		while taken[lead] do
			lead += 1
		end
		for i, ring in course do
			if flashing[i] and not pool.at(i) and i < nextI then
				flashing[i] = nil -- skipped before it ever drew: nothing to flash
			end
			local drawn = i >= nextI or (flashing[i] ~= nil and pool.at(i) ~= nil)
			if drawn and not taken[i] then
				local body = pool.get(i, ring.r)
				if body then
					local x, y, z = S.at(ring, now)
					-- The catch check runs BEFORE the parts queue, so a claimed ring
					-- never enters the move batch that would un-park it.
					if root and S.through(ring, now, root[1], root[2], root[3]) ~= nil then
						taken[i] = true -- claim once, pop, park — never queued again
						deps.claim(i)
						if deps.fx then
							deps.fx.pop(body.parts[1].part, "+")
						end
						pool.park(i)
					else
						local nxt = course[i + 1]
						local base = if nxt
							then deps.start() * rbx.CFrame.lookAt(v(x, y, z), v(S.at(nxt, now)))
							else deps.start() * rbx.CFrame.new(x, y, z)
						for _, slot in body.parts do
							table.insert(parts, slot.part)
							table.insert(cframes, base * slot.offset)
						end
						table.insert(parts, body.disc)
						table.insert(cframes, base * tilt)
						if flashing[i] then
							if clock < flashing[i] then
								B.tint(body, rbx, B.COLORS.skip)
							else
								pool.park(i) -- the flash is over: fade
								flashing[i] = nil
							end
						else
							B.tint(
								body,
								rbx,
								if i == lead
									then B.COLORS.next
									elseif i == lead + 1 then B.COLORS.after
									else B.COLORS.far,
								i == lead -- the lit ring's Neon rim
							)
						end
						body.disc.Transparency = if i == lead then 0.5 else 0.8
						if i == lead then
							nextPos = { x, y, z }
						end
					end
				end
			end
		end
		if #parts > 0 then
			bulkMove(parts, cframes)
		end
		local parkCF = rbx.CFrame.new(table.unpack(B.PARK))
		if nextPos and root then -- the soft beam from the kite to the next ring
			local mx, my, mz =
				(root[1] + nextPos[1]) / 2, (root[2] + nextPos[2]) / 2, (root[3] + nextPos[3]) / 2
			local d = math.sqrt(
				(nextPos[1] - root[1]) ^ 2 + (nextPos[2] - root[2]) ^ 2 + (nextPos[3] - root[3]) ^ 2
			)
			beam.Size = v(0.3, 0.3, d)
			local mid, target = v(mx, my, mz), v(table.unpack(nextPos))
			bulkMove({ beam }, { deps.start() * rbx.CFrame.lookAt(mid, target) })
		else
			bulkMove({ beam }, { parkCF })
		end
		if arrow and nextPos then
			local s, on = (deps.toScreen :: any)(nextPos)
			arrow.Visible = not on
			if not on then
				arrow.Position =
					UDim2.fromScale( -- device-check: ignore (edge arrow rides camera coords, not a slot)
						math.clamp(s.x, 0.06, 0.94),
						math.clamp(s.y, 0.06, 0.94)
					)
				arrow.Rotation = math.deg(math.atan2(s.y - 0.5, s.x - 0.5)) + 90 -- ▲ points up at 0°
			end
		elseif arrow then
			arrow.Visible = false
		end
	end

	-- How many rings are drawn right now (the spec's pool check).
	function api.live(): number
		return pool.live()
	end

	return api
end

return RingRushView
