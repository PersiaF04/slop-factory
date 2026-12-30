--!strict
-- Starfall Catch's world view (#1756 S4, #1807): the round's falling stars drawn client-side
-- from the seed — the server holds no star parts. The intro and play Syncs carry `seed`;
-- Starfall.round(seed) lists every drop `{ kind, x, z, at }`, each falling from HIGH to the
-- bowl floor over Starfall.FALL seconds from `t0 + d.at` (t0 = the intro Sync's `left`).
-- Pooled bodies per kind (LIVE at most, parked when idle); a faint ring telegraphs the last
-- second; coming within REACH (+ the touch magnet) of a falling drop fires `claim(i)` once
-- and pops it. The server's HUD is the truth: this draws, never scores.
--
--   view.render({ id = "catch", phase = "intro", seed = s, left = 3 })  -- arms a round
--   view.step()                                                        -- once a frame
--   view.render(nil)                                                   -- parks everything
--
-- HIGH / REACH mirror server/StarfallRound.luau (the client can't require a server module;
-- the spec asserts the two stay equal).

local StarfallView = {}

StarfallView.ID = "catch" -- the hub's minigame id (StarfallRound.ID)
StarfallView.HIGH = 56 -- StarfallRound.HIGH
StarfallView.REACH = 4 -- StarfallRound.REACH (StarfallDrops.REACH keeps the ring's size)
-- Most drops drawn at once: a pattern drops Starfall.SCALE^2 as many over the bigger bowl, and
-- an undrawn drop can't be caught, so this covers a round's peak (the spec checks seeds).
StarfallView.LIVE = 64
StarfallView.RING = 1 -- seconds before landing the telegraph ring shows
StarfallView.PARK = { 0, -400, 0 }

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	S: any, -- shared/Starfall
	drops: any, -- client/StarfallDrops (injected: Lune specs can't evaluate script.Parent)
	parent: any, -- where drop models live (workspace or a folder)
	bowl: () -> any, -- the bowl's pivot CFrame; drops draw at bowl * CFrame.new(x, y, z)
	now: () -> number, -- the game clock (Juice.now; hit-stop bends the fall)
	where: () -> { number }?, -- the local root in bowl space { x, y, z } (y up)
	touch: boolean, -- the MAGNET.touch reach bonus
	claim: (i: number) -> (), -- fires MinigameCatch:FireServer(i); once per drop
	meshes: any?, -- ReplicatedStorage.StarfallMeshes: the Blender bodies (#1873), else part looks
	tokens: any?, -- Theme.base: each kind's ring and glow tone
	lite: (() -> boolean)?, -- Effects: Lite (Motion.lite): new bodies skip their glow
	fx: any?, -- FxPool: sparkle bursts on lease, fx.pop on a catch (optional)
	bulkMove: (parts: { any }, cframes: { any }) -> (), -- workspace.BulkMoveTo
}

function StarfallView.mount(deps: Deps)
	local rbx, S, bulkMove = deps.rbx, deps.S, deps.bulkMove
	local build = deps.drops.build
	local park = rbx.CFrame.new(table.unpack(StarfallView.PARK))
	local bodies, free, live = {}, {}, 0 -- bodies[i] = the body drawing drop i
	local t0: number?
	local drops: { any }, taken: { [number]: boolean } = {}, {}

	local function parkBody(i: number)
		local body = bodies[i]
		if not body then
			return
		end
		local parts, cframes = {}, {}
		for _, slot in body.parts do
			table.insert(parts, slot.part)
			table.insert(cframes, park)
		end
		bulkMove(parts, cframes)
		body.ring.Transparency = 1
		body.shadow.Transparency = 1
		bodies[i], live = nil, live - 1
		free[body.kind] = free[body.kind] or {}
		table.insert(free[body.kind], body)
	end

	local function claimBody(i: number, d: any): any?
		if bodies[i] then
			return bodies[i]
		end
		if live >= StarfallView.LIVE then
			return nil -- the pool's spent: a late drop just isn't drawn
		end
		local stash = free[d.kind]
		local body = stash and table.remove(stash)
		if not body then
			body = build(d.kind, rbx, deps.meshes, deps.tokens, deps.lite and deps.lite())
			body.model.Parent = deps.parent
		end
		if body.sparkle and deps.fx then
			deps.fx.particles(body.sparkle, 4) -- the sparkle burst is one FxPool lease
		end
		bodies[i], live = body, live + 1
		return body
	end

	local function parkAll()
		for i in bodies do
			parkBody(i)
		end
		t0, drops, taken = nil, {}, {}
	end

	local api = {}
	local function schedule(state: any): { any }
		return if state.guided then S.guided(state.seed) else S.round(state.seed, state.difficulty)
	end

	-- A Sync payload for this minigame (or nil to park): intro arms t0 from its `left`
	-- countdown; a play Sync carrying `seed` fires at t0, so it arms on its own time.
	function api.render(state: any)
		if not (state and state.id == StarfallView.ID) then
			parkAll()
			return
		end
		if state.phase == "intro" and state.seed then
			t0, drops, taken = deps.now() + (state.left or 3), schedule(state), {}
		elseif state.phase == "play" then
			if state.seed and t0 == nil then
				t0, drops, taken = deps.now(), schedule(state), {}
			end -- a play Sync without a seed is a HUD push: keep drawing
		else
			parkAll() -- result or anything past play: the round's over
		end
	end

	-- The next unclaimed drop's landing point in world space; the tutor rings it.
	function api.nextTarget(): any?
		if t0 == nil then
			return nil
		end
		local now = deps.now()
		for i, d in drops do
			if not taken[i] and now - (t0 :: number) - d.at < S.FALL + 0.3 then
				return (deps.bowl() * rbx.CFrame.new(d.x, 0.1, d.z)).Position
			end
		end
		return nil
	end
	-- Once a frame: place each due drop under the bowl, telegraph its landing, and claim
	-- any the local root reaches (once each). The clock dep bends this with hit-stop.
	-- A cylinder's flat axis is X, so the ring needs a quarter turn to lie on the floor.
	-- Drops turn as they fall (stars spin to flash both faces; shards tumble), each its own way.
	local function spin(i: number, age: number): any
		if not rbx.CFrame.Angles then
			return rbx.CFrame.new()
		end
		return rbx.CFrame.Angles(math.sin(i) * 0.3, age * (1.6 + (i % 3) * 0.4), 0)
	end
	local tilt = rbx.CFrame.Angles and rbx.CFrame.Angles(0, 0, math.pi / 2) or rbx.CFrame.new()

	function api.step()
		if t0 == nil then
			return
		end
		local now, parts, cframes = deps.now(), {}, {}
		local root = deps.where()
		local reach = StarfallView.REACH + (if deps.touch then S.MAGNET.touch else S.MAGNET.mouse)
		for i, d in drops do
			if not taken[i] then
				local age = now - (t0 :: number) - d.at
				if age > S.FALL + 0.3 then -- the server's landing grace, drawn too
					parkBody(i)
					taken[i] = true -- landed: it never falls again
				elseif age >= 0 then
					local body = claimBody(i, d)
					if body then
						local y = math.max(0, StarfallView.HIGH * (1 - age / S.FALL))
						if
							root
							and age <= S.FALL
							and (root[1] - d.x) ^ 2 + (root[3] - d.z) ^ 2 <= reach * reach
							and math.abs(root[2] - y) <= reach + 3
						then -- caught: claim once, pop, park — never queued into the move batch
							taken[i] = true
							deps.claim(i)
							if deps.fx then
								deps.fx.pop(body.parts[1].part, "+")
							end
							parkBody(i)
						else
							local base = deps.bowl() * rbx.CFrame.new(d.x, y, d.z) * spin(i, age)
							for _, slot in body.parts do
								table.insert(parts, slot.part)
								table.insert(cframes, base * slot.offset)
							end
							table.insert(parts, body.shadow)
							table.insert(
								cframes,
								deps.bowl() * rbx.CFrame.new(d.x, 0.06, d.z) * tilt
							)
							body.shadow.Transparency = if age >= S.FALL - StarfallView.RING
								then 0.45
								else 0.78
							if age >= S.FALL - StarfallView.RING then
								table.insert(parts, body.ring)
								table.insert(
									cframes,
									deps.bowl() * rbx.CFrame.new(d.x, 0.1, d.z) * tilt
								)
							end
							body.ring.Transparency = if age >= S.FALL - StarfallView.RING
								then 0.7
								else 1
						end
					end
				end
			end
		end
		if #parts > 0 then
			bulkMove(parts, cframes)
		end
	end

	-- How many drops are drawn right now (the spec's pool check).
	function api.live(): number
		return live
	end

	return api
end

return StarfallView
