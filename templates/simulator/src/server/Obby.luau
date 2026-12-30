--!strict
-- Patchwork Climb's run (#1756 O2): the session bounds and the hud feed for a climb of one
-- zone's SkyObby course — Step{k} checkpoints in order, the ObbyChest the finish. The run
-- starts on a Step1 or chest touch and ends on finish, fall-out, walking off the
-- course's island, or the player dropping. The ObbySync push carries `ObbyStage.Hud` —
-- every number is the server's; a spec drives it under Lune with fakes.
local ObbyStage = if game
	then require(game:GetService("ReplicatedStorage").Simulator.ObbyStage)
	else require("../shared/ObbyStage")
local ObbySession = require("./ObbySession") -- the box test the session poll shares (#1927)
local ObbyWorld = require("./ObbyWorld") -- the course's rim spacing: its checkpoints

local Obby = {}

Obby.ID = "obby" -- the MinigameSession attribute's value (MinigameList's row)
-- A clean step is ~7 s. Par is per checkpoint, so the 21-step course (#1756 O3, was 7) is
-- 147 s, 3x the old 49 s; its ~9-stud hops (plus the detour) are no slower than the old ones.
Obby.PAR_STEP = 7
Obby.TUTORIAL_PAR = 1.5 -- the guided first climb's easier clock: half as much again
-- A fall (#1756 playtest) costs a section, not the run: past a rimmed checkpoint, dropping
-- FALL studs under it puts the climber back on it (a death), however far they fell.
Obby.FALL = 10

export type Run = {
	zone: string,
	stage: number,
	cp: number, -- checkpoints taken, in order
	of: number,
	deaths: number,
	t0: number,
	par: number,
	guided: boolean?,
	level: any?, -- a Sky Atlas level's params (#1756 E3): its goal's time is the par
}
export type Deps = {
	session: { enter: (player: any, id: string) -> (), leave: (player: any, id: string) -> () }?,
	send: (player: Player, state: any) -> (), -- the ObbySync push
	now: () -> number,
	at: (player: Player) -> any?, -- the root's position, nil without a character
	course: (zone: string) -> any?, -- the zone's SkyObby model (its bounds are the course)
	stage: (zone: string) -> number, -- the zone's 1-based stage number
	steps: (zone: string) -> number, -- the course's checkpoint count
	tutorial: any?, -- shared Tutorials server API: enter/advance
	-- Step{k}'s top centre, and the move that stands a climber back on it (#1756 playtest)
	checkpoint: ((zone: string, k: number) -> Vector3?)?,
	respawn: ((player: Player, at: Vector3) -> ())?,
	record: ((player: Player, result: any) -> any?)?, -- MinigameStats.record for the card
	-- The Sky Atlas (#1756 E3): a pending level's params for this climb, and its report
	-- (AtlasServer.finished) when the climb ends: the chest's time, or a loss.
	atlas: ((player: any) -> any?)?,
	report: ((player: any, run: any) -> ())?,
}

function Obby.new(deps: Deps)
	local tut = deps.tutorial
	local runs: { [Player]: Run } = {}
	local self = {}

	local function hudOf(run: Run, now: number)
		return {
			stage = run.stage,
			checkpoint = run.cp,
			of = run.of,
			time = now - run.t0,
			deaths = run.deaths,
			par = run.par,
		}
	end

	local function finish(player: Player, run: Run, why: string, result: any?, card: any, done: any)
		runs[player] = nil
		if run.guided and not done and tut then -- an unfinished guided run hides until re-entry
			tut.leave(player)
			tut.publish(player)
		end
		if run.level and deps.report then
			local won = why == "chest"
			local time = if result then result.time else nil
			deps.report(
				player,
				{ score = 0, outcome = if won then "win" else "lose", metrics = { time = time } }
			)
		end
		if deps.session then
			deps.session.leave(player, "obby")
		end
		deps.send(player, { hud = nil, ended = why, result = result, card = card })
	end

	-- A Step1 or chest touch starts the run if none is live.
	local function begin(player: Player, zone: string): Run
		local run = runs[player]
		if run then
			return run
		end
		local of = deps.steps(zone)
		local guided = tut ~= nil and tut.enter(player, Obby.ID)
		local level = deps.atlas and deps.atlas(player)
		run = {
			zone = zone,
			stage = deps.stage(zone),
			cp = 0,
			of = of,
			deaths = 0,
			t0 = deps.now(),
			par = if level
				then level.goal.target
				else of * Obby.PAR_STEP * (if guided then Obby.TUTORIAL_PAR else 1),
			guided = guided,
			level = level,
		}
		runs[player] = run
		if deps.session then
			deps.session.enter(player, Obby.ID)
		end
		return run
	end

	-- A Step{k} touch: checkpoints count in order only, up to the course's own count (not
	-- ObbyStage's 10, which froze the 21-step course's HUD at 10). Only Step1 starts a run:
	-- the top step sits under the chest, so standing on it after the finish (or any later
	-- step once a run ended) must not restart the clock at Stage 1, 0:01.
	function self.step(player: Player, zone: string, k: number)
		if not runs[player] and k ~= 1 then
			return
		end
		local run = begin(player, zone)
		if run.zone ~= zone then
			return -- mid-run on another course: the first course's session stands
		end
		if k == run.cp + 1 and k <= run.of then
			run.cp = k
			local event = if k == 1 then "step" elseif k == 2 then "checkpoint" else nil
			if run.guided and event then
				tut.advance(player, Obby.ID, event)
			end
			deps.send(player, { hud = hudOf(run, deps.now()) })
		end
	end

	-- The chest touch: the run is over — the result rides the sync, the session clears.
	function self.chest(player: Player, zone: string)
		local run = begin(player, zone)
		if run.zone ~= zone then
			return -- another course's chest cannot finish this run
		end
		local time, stars = deps.now() - run.t0, 0
		stars = ObbyStage.stars({ par = run.par } :: any, time, run.deaths)
		local finished = run.guided and tut ~= nil and tut.advance(player, Obby.ID, "finish")
		local result = {
			stage = run.stage,
			time = time,
			deaths = run.deaths,
			checkpoint = run.cp,
			of = run.of,
			stars = stars,
		}
		result.id, result.outcome, result.score = Obby.ID, "done", stars
		result.spec = { stars = { 1, 2, 3 } }
		local card = if finished and deps.record then deps.record(player, result) else nil
		finish(player, run, "chest", result, card, finished)
	end

	function self.leave(player: Player) -- the player dropped (PlayerRemoving)
		local run = runs[player]
		if run then
			finish(player, run, "dropped")
		end
	end

	-- Each server second: push the live clock, and end a run whose climber left the course's
	-- bounds — ObbySession's own test, so the HUD and the session attribute always agree.
	function self.tick()
		local now = deps.now()
		for player, run in runs do
			local at, course = deps.at(player), deps.course(run.zone)
			if not (at and course) then
				finish(player, run, "dropped")
				continue
			end
			local rim = run.cp - run.cp % ObbyWorld.CHECK_EVERY -- the last rimmed checkpoint
			local back = if rim > 0 and deps.checkpoint then deps.checkpoint(run.zone, rim) else nil
			if back and deps.respawn and (at :: Vector3).Y < back.Y - Obby.FALL then
				run.deaths += 1
				deps.respawn(player, back)
				deps.send(player, { hud = hudOf(run, now) })
				continue
			end
			local cf, size = (course :: Model):GetBoundingBox()
			if not ObbySession.onCourse(cf.Position, size, at :: Vector3) then
				if at.Y < cf.Position.Y - size.Y / 2 then -- fell out under the floor
					run.deaths += 1 -- the fall counts before the session ends
					finish(player, run, "fell")
				else
					finish(player, run, "exit")
				end
			else
				deps.send(player, { hud = hudOf(run, now) })
			end
		end
	end

	return self
end

return table.freeze(Obby)
