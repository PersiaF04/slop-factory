--!strict
-- Patchwork Climb's run server (#1756 O2): a run enters on the course's first flag
-- (Step1), counts each next flag in order only, and finishes at the chest — or out:
-- a fall below the course costs a fall and re-flags the climber at the last one, and
-- leaving the course, the zone or the game ends the run. The Sync feed is the
-- ObbyStage.Hud the HUD draws; every number is the server's. deps are injected so
-- specs run under Lune.
local Obby = {}

export type Vec = { x: number, y: number, z: number }
export type Course = {
	n: number, -- the stage number the card shows ("Stage n")
	steps: { Vec }, -- the flags in order (Step1 first; the chest is separate)
	floor: number, -- fall plane: below it is a fall
	radius: number, -- horizontal bounds around the live flag: past it the run is over
}
export type Deps = {
	at: (player: any) -> Vec?, -- the character's root, as the server sees it
	place: (player: any, at: Vec) -> (), -- puts the character back on a flag
	send: (player: any, state: any) -> (), -- ObbySync push: { hud = Hud|nil, mode?, result? }
	session: any?, -- shared/MinigameSession: the plaza HUD yields while a run is live
	now: () -> number, -- os.clock
	finished: ((player: any, zoneId: string, result: any?) -> ())?, -- chest pay + cooldown
	seed: (zoneId: string) -> number, -- the stage's deterministic seed
}

function Obby.new(Stage: any, courses: { [string]: Course }, deps: Deps)
	local runs: { [any]: any } = {}
	local api = {}

	local function hud(run: any): any
		return {
			stage = run.stage.n,
			checkpoint = run.checkpoint,
			of = #run.course.steps,
			time = deps.now() - run.t0,
			deaths = run.deaths,
			par = run.stage.par,
		}
	end

	local function close(player: any, result: any?)
		local run = runs[player]
		if not run then
			return
		end
		runs[player] = nil
		if deps.session then
			deps.session.leave(player)
		end
		deps.send(player, { hud = nil, mode = run.mode, result = result })
	end

	-- A flag touched: a run enters on Step1 (the climb starts at the first flag) and
	-- counts each next flag in order only — ObbyStage.reach forbids skipping ahead.
	function api.step(player: any, zoneId: string, k: number)
		local course, run = courses[zoneId], runs[player]
		if not course then
			return
		end
		if not run then
			if k ~= 1 then
				return
			end
			run = {
				course = course,
				zone = zoneId,
				mode = "stage",
				checkpoint = 1,
				deaths = 0,
				t0 = deps.now(),
				stage = Stage.stage(course.n, deps.seed(zoneId)),
			}
			runs[player] = run
			if deps.session then
				deps.session.enter(player, "obby")
			end
		elseif run.course == course and Stage.reach(run.checkpoint, k) then
			run.checkpoint = k
		end
		deps.send(player, { hud = hud(run), mode = run.mode })
	end

	-- The chest: a live run finishes — stars, the result payload and the wiring's pay.
	-- A chest touched with no run is still the old per-zone cooldown claim.
	function api.chest(player: any, zoneId: string)
		local run = runs[player]
		if run and run.course == courses[zoneId] then
			local time = deps.now() - run.t0
			local result = {
				zone = zoneId,
				time = time,
				deaths = run.deaths,
				checkpoint = run.checkpoint,
				of = #run.course.steps,
				stars = Stage.stars(run.stage, time, run.deaths),
			}
			close(player, result)
			if deps.finished then
				deps.finished(player, zoneId, result)
			end
		elseif deps.finished then
			deps.finished(player, zoneId, nil)
		end
	end

	-- Out of the run — the zone changed, the character respawned or the player left.
	function api.leave(player: any)
		close(player)
	end

	-- A ~1-second server tick: pushes each run's clock, catches a fall below the course
	-- (one fall, back to the last flag) and a walk-out past the course's bounds.
	function api.tick()
		for player, run in runs do
			local at = deps.at(player)
			local flag = run.course.steps[run.checkpoint]
			if not at then
				close(player)
			else
				local dx, dz = at.x - flag.x, at.z - flag.z
				if dx * dx + dz * dz > run.course.radius * run.course.radius then
					close(player) -- walked or fell out of the course
				elseif at.y < run.course.floor then
					run.deaths += 1
					deps.place(player, flag)
				end
			end
			if runs[player] then
				deps.send(player, { hud = hud(run), mode = run.mode })
			end
		end
	end

	function api.live(player: any): any?
		return runs[player]
	end

	return api
end

return Obby
