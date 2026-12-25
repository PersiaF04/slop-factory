--!strict
-- Pure obby rules: stage layout from the spec, checkpoints and skips. data.stage is the
-- last checkpoint reached (1 = start), data.best the highest ever, data.deaths the hazard
-- touches and data.trail the equipped trail ("" for none). Trails unlock from data.best, so a reached
-- milestone is never lost.

-- kill: a hazard that sends the player back to their checkpoint; spin: it turns in place.
export type Part = { size: { number }, offset: { number }, kill: boolean?, spin: boolean? }

local Rules = {}

-- Player-facing labels the client shows (HardcodedUi rule).
Rules.TEXT = { sprint = "Sprint" }

function Rules.defaults(): { [string]: any }
	return {
		stage = 1,
		best = 1,
		deaths = 0,
		trail = "",
		currencies = { skips = 0 }, -- free skip tokens from the daily streak
		daily = { day = -2, streak = 0 }, -- never claimed: the first claim is day 1
		bestTime = 0, -- fastest clean lap in seconds (0: none yet)
		weekend = false, -- earned the weekend event trail
		lastSeen = 0, -- unix seconds at the last leave, for the overnight skip
	}
end

-- v1 -> v2 added the death counter and the equipped trail (none yet).
Rules.migrations = {
	[1] = function(data: any): any
		data.deaths, data.trail = data.deaths or 0, data.trail or ""
		return data
	end,
	-- v3 the daily streak (unclaimed) and its skip tokens.
	[2] = function(data: any): any
		data.currencies = data.currencies or { skips = 0 }
		data.daily = data.daily or { day = -2, streak = 0 }
		return data
	end,
	-- v4 the fastest clean lap.
	[3] = function(data: any): any
		data.bestTime = data.bestTime or 0
		return data
	end,
	-- v5 the weekend trail and the overnight skip.
	[4] = function(data: any): any
		data.weekend, data.lastSeen = data.weekend or false, data.lastSeen or 0
		return data
	end,
}

-- Built-in stage modules: platforms relative to the stage origin (studs), ending near z = 40.
Rules.MODULES = {
	steps = {
		{ size = { 8, 1, 6 }, offset = { 0, 2, 10 } },
		{ size = { 8, 1, 6 }, offset = { 0, 4, 22 } },
	},
	gap = { { size = { 10, 1, 10 }, offset = { 0, 1, 18 } } },
	beam = { { size = { 2, 1, 28 }, offset = { 0, 1, 20 } } },
	zigzag = {
		{ size = { 6, 1, 6 }, offset = { -6, 2, 10 } },
		{ size = { 6, 1, 6 }, offset = { 6, 3, 20 } },
		{ size = { 6, 1, 6 }, offset = { -6, 4, 30 } },
	},
	lava = {
		{ size = { 8, 1, 8 }, offset = { 0, 1, 14 } },
		{ size = { 8, 1, 8 }, offset = { 0, 2, 30 } },
		{ size = { 8, 0.5, 32 }, offset = { 0, -1, 24 }, kill = true }, -- the floor between
	},
	spinner = {
		{ size = { 12, 1, 12 }, offset = { 0, 1, 20 } },
		{ size = { 14, 1, 1 }, offset = { 0, 3, 20 }, kill = true, spin = true },
		{ size = { 8, 1, 6 }, offset = { 0, 2, 34 } },
	},
}
Rules.STAGE_LENGTH = 48
Rules.STAGE_RISE = 5

-- Stage `index`'s origin; its checkpoint pad sits at the origin of the next stage.
function Rules.origin(index: number): { number }
	return { 0, (index - 1) * Rules.STAGE_RISE, (index - 1) * Rules.STAGE_LENGTH }
end

-- Every stage's parts in world offsets, failing on unknown modules.
function Rules.layout(config: any): { { Part } }
	local stages = {}
	for index, kind in config.stages do
		local module = Rules.MODULES[kind]
		assert(module, `stages[{index}]: unknown module {kind}`)
		local origin, parts = Rules.origin(index), {}
		for _, part in module do
			local o = part.offset
			table.insert(parts, {
				size = part.size,
				offset = { origin[1] + o[1], origin[2] + o[2], origin[3] + o[3] },
				kill = part.kill,
				spin = part.spin,
			})
		end
		table.insert(stages, parts)
	end
	return stages
end

-- Checkpoint pads: 1 at the start, one at the start of each later stage, the last one at the finish.
function Rules.checkpoints(config: any): { { number: number, position: { number } } }
	local pads = {}
	for number = 1, #config.stages + 1 do
		table.insert(pads, { number = number, position = Rules.origin(number) })
	end
	return pads
end

-- A touched checkpoint counts only if it is the next one: no skipping ahead by falling
-- or flinging onto a later pad. Returns true when the player advanced.
function Rules.reach(data: any, checkpoint: number, total: number): boolean
	if checkpoint ~= (data.stage or 1) + 1 or checkpoint > total + 1 then
		return false
	end
	data.stage = checkpoint
	data.best = math.max(data.best or 1, checkpoint)
	return true
end

-- A first-timer's modelled pace, shared by the playtest bot and the economy sim: a stage takes
-- base seconds plus `band` for each difficulty band above the first, plus one fall on a hazard.
Rules.PACE = { base = 8, band = 5, fall = 6 }

function Rules.hazard(config: any, stage: number): boolean
	for _, part in Rules.MODULES[config.stages[stage]] do
		if part.kill then
			return true
		end
	end
	return false
end

function Rules.pace(config: any, stage: number): number
	local seconds = Rules.PACE.base + Rules.PACE.band * (Rules.band(stage, #config.stages) - 1)
	return seconds + (if Rules.hazard(config, stage) then Rules.PACE.fall else 0)
end

-- Difficulty band 1-4 for stage `index` (easy to extreme), so the course colours ramp up.
function Rules.band(index: number, total: number): number
	return math.clamp(math.ceil(4 * index / total), 1, 4)
end

-- A hazard touch: one more death on the counter; the server respawns at data.stage.
function Rules.died(data: any)
	data.deaths = (data.deaths or 0) + 1
end

-- The trail unlocked by reaching `checkpoint`, if any (the server plays its reveal).
function Rules.trailAt(config: any, checkpoint: number): any?
	for _, trail in config.trails do
		if trail.stage == checkpoint then
			return trail
		end
	end
	return nil
end

-- Equip intent: only a trail the player's best checkpoint has unlocked.
function Rules.equip(config: any, data: any, id: string): boolean
	for _, trail in config.trails do
		if trail.id == id and trail.stage <= (data.best or 1) then
			data.trail = id
			return true
		end
	end
	if id == config.returns.weekend.id and data.weekend then
		data.trail = id
		return true
	end
	return false
end

-- The spec of trail `id`: a climb trail or the weekend one.
function Rules.trail(config: any, id: string): any?
	for _, trail in config.trails do
		if trail.id == id then
			return trail
		end
	end
	return if id == config.returns.weekend.id then config.returns.weekend else nil
end

-- Whether the weekend event runs at `now` (framework LiveEvents' weekend preset, passed in).
function Rules.weekend(liveEvents: any, now: number): boolean
	return #liveEvents.active(liveEvents.weekends(now - 2 * 86400, 1, 0), now) > 0
end

-- A lap finished during the weekend event earns its trail once (any lap, skips included:
-- the event rewards showing up, not speed). Returns true the first time.
function Rules.earnWeekend(data: any, eventOn: boolean): boolean
	if not eventOn or data.weekend then
		return false
	end
	data.weekend = true
	return true
end

-- The offline reward on join: away at least returns.overnightHours pays one free skip.
-- data.lastSeen 0 is a first visit, which pays nothing.
function Rules.offline(config: any, data: any, now: number): number
	local away = now - (data.lastSeen or 0)
	return if (data.lastSeen or 0) > 0 and away >= config.returns.overnightHours * 3600
		then 1
		else 0
end

-- HUD goals: the next checkpoint (minutes away) and the longer climb (next trail, then the finish).
function Rules.goals(config: any, data: any, eventOn: boolean?): { next: string, long: string? }
	local total, stage = #config.stages, data.stage or 1
	local nextGoal = if stage > total
		then "Finished! Show off a trail"
		elseif stage == total then "Reach the finish"
		else `Reach checkpoint {stage + 1}`
	if eventOn and not data.weekend then -- a limited-time event outranks the climb's goals
		return { next = nextGoal, long = `Weekend: finish a lap for {config.returns.weekend.name}` }
	end
	for _, trail in config.trails do
		if trail.stage > (data.best or 1) then
			return { next = nextGoal, long = `Unlock {trail.name} at checkpoint {trail.stage}` }
		end
	end
	local best = data.bestTime or 0
	return {
		next = nextGoal,
		long = if best > 0
			then `Beat your best lap: {Rules.clock(best)}`
			elseif stage > total then "Next lap: climb it without skips for a time"
			else `Reach the finish: {total} stages`,
	}
end

-- Speedrun laps: "1:05.3" for 65.3 seconds.
function Rules.clock(seconds: number): string
	local tenths = math.floor(seconds * 10 + 0.5)
	return string.format("%d:%04.1f", tenths // 600, (tenths % 600) / 10)
end

-- A lap reached the finish after `seconds`. Only a clean lap (from checkpoint 1, no skips,
-- no lift) can set a record, so paid skips never buy a place on the fastest board.
function Rules.finish(data: any, seconds: number, clean: boolean): boolean
	local best = data.bestTime or 0
	if not clean or (best > 0 and seconds >= best) then
		return false
	end
	data.bestTime = math.floor(seconds * 10 + 0.5) / 10
	return true
end

-- Start the next lap from the bottom; best, trails and tokens stay.
function Rules.lap(data: any)
	data.stage = 1
end

-- Framework LiveOps options (Config.liveops, Config.returns): the daily login streak pays
-- free skip tokens from `returns.daily` (an obby spec has no currencies, so the factory gives
-- it no streak of its own), plus the spec's live events. Obby has no multiplier stack, so an
-- event's boost has nothing to multiply; the panel still shows the event and its end time.
function Rules.liveops(liveops: any?, returns: any): any
	local events = if liveops then liveops.events else nil
	return {
		streak = { currency = "skips", rewards = returns.daily, resetHour = 0 },
		events = events or {},
	}
end

-- Spend one free skip token on the next stage. Refuses at the finish or with no token, so
-- a token is never spent for nothing.
function Rules.useToken(economy: any, owner: any, data: any, total: number): boolean
	if (data.stage or 1) > total or not economy:canAfford(data, "skips", 1) then
		return false
	end
	economy:apply(owner, data, { currency = "skips", amount = -1, reason = "SkipToken" })
	return Rules.skip(data, total)
end

-- The social goal: the friend just ahead of you on best stage ("Pass Name: stage 9"), "Top
-- of your friends" when none is, "" with no friends playing. `entries` are Leaderboards
-- entries for you and your friends; your own score is taken live from `best`.
function Rules.friendGoal(
	entries: { any },
	me: number,
	best: number,
	names: { [number]: string }
): string
	local ahead, friends = nil, 0
	for _, entry in entries do
		if entry.userId ~= me then
			friends += 1
			if entry.score > best and (ahead == nil or entry.score < ahead.score) then
				ahead = entry
			end
		end
	end
	if ahead then
		return `Pass {names[ahead.userId] or ahead.userId}: stage {ahead.score}`
	end
	return if friends > 0 then "Top of your friends" else ""
end

-- Label for the stage counter, e.g. "Stage 3 / 8" or "Finished!".
function Rules.stageLabel(stage: number, total: number): string
	return if stage > total then "Finished!" else `Stage {stage} / {total}`
end

-- The skip-stage product's action. Refuses at the finish so a purchase never does nothing.
function Rules.skip(data: any, total: number): boolean
	return Rules.reach(data, (data.stage or 1) + 1, total)
end

-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield.
function Rules.actions(config: any): { [string]: (any, any, any) -> boolean }
	return {
		skipStage = function(_, data)
			return Rules.skip(data, #config.stages)
		end,
	}
end

return Rules
