--!strict
-- Daily challenges and weekly quests (#849): each UTC day a player gets `picks` challenges and
-- each ISO week (from Monday 00:00 UTC) `picks` quests, drawn from the spec's pools by a seed of
-- their user id and the period, so the same player sees the same picks all day. The server calls
-- `refresh` (new period: new picks), then `progress` from its own confirmed paths and `claim`,
-- which pays once. State lives in data.quests = { daily = Slate, weekly = Slate } (nil on older
-- saves); each slate copies its picks, so a spec edit never changes a running period.
local Quests = {}

export type Reward = { currency: string?, amount: number?, boost: string?, minutes: number? }
export type Template = { id: string, kind: string, goal: number, reward: Reward }
export type Pool = { picks: number, pool: { Template } }
export type Spec = { daily: Pool, weekly: Pool }
export type Slate = {
	period: number,
	picks: { Template },
	progress: { [string]: number },
	claimed: { [string]: boolean },
}

Quests.KINDS = { "train", "earn", "hatch", "unlockZone", "rebirth", "playMinutes" }
Quests.SPANS = { "daily", "weekly" }
local DAY, MONDAY = 86400, 4 -- day 0 (1 Jan 1970) was a Thursday; day 4 a Monday

-- The period `now` (unix seconds) falls in, and the seconds until the next one starts.
function Quests.period(span: string, now: number): number
	local day = now // DAY
	return if span == "daily" then day else (day - MONDAY) // 7
end
function Quests.resetsIn(span: string, now: number): number
	local next = if span == "daily"
		then (Quests.period(span, now) + 1) * DAY
		else ((Quests.period(span, now) + 1) * 7 + MONDAY) * DAY
	return next - now
end

-- `count` distinct templates from `pool`, fixed by `seed` (Park-Miller, exact in doubles).
function Quests.draw(pool: { Template }, count: number, seed: number): { Template }
	local order, state = table.clone(pool), seed % 2147483646 + 1
	for i = #order, 2, -1 do
		state = state * 48271 % 2147483647
		local j = state % i + 1
		order[i], order[j] = order[j], order[i]
	end
	return table.move(order, 1, math.min(count, #order), 1, {})
end

-- Bring both slates to the current period; returns data.quests.
function Quests.refresh(data: any, spec: Spec, userId: number, now: number): any
	data.quests = data.quests or {}
	for salt, span in Quests.SPANS do
		local period, slate = Quests.period(span, now), data.quests[span]
		if slate == nil or slate.period ~= period then
			local seed = math.abs(userId) % 1000003 * 7919 + period * 31 + salt
			local def = (spec :: any)[span]
			local picks = Quests.draw(def.pool, def.picks, seed)
			data.quests[span] = { period = period, picks = picks, progress = {}, claimed = {} }
		end
	end
	return data.quests
end

-- The slates a save holds (none on an old save that was never refreshed).
local function slates(data: any): { Slate }
	local quests, out = data.quests or {}, {}
	for _, span in Quests.SPANS do
		table.insert(out, quests[span])
	end
	return out
end

-- Server-confirmed `amount` of `kind` moves every open pick of that kind, capped at its goal.
function Quests.progress(data: any, kind: string, amount: number)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return -- NaN or a bogus amount never counts
	end
	for _, slate in slates(data) do
		for _, pick in slate.picks do
			if pick.kind == kind and not slate.claimed[pick.id] then
				local have = slate.progress[pick.id] or 0
				slate.progress[pick.id] = math.min(pick.goal, have + amount)
			end
		end
	end
end

-- Claim a finished pick: its reward the first time, nil after that or before it is done.
function Quests.claim(data: any, id: string): Reward?
	for _, slate in slates(data) do
		for _, pick in slate.picks do
			local done = (slate.progress[id] or 0) >= pick.goal
			if pick.id == id and done and not slate.claimed[id] then
				slate.claimed[id] = true
				return pick.reward
			end
		end
	end
	return nil
end

-- Whether a reward pays a known currency a positive amount, or a boost positive minutes. Sky
-- Journey nodes (#852) pay the same rewards.
function Quests.rewardOk(r: Reward, currencies: { string }): boolean
	local paid = r.currency ~= nil
		and table.find(currencies, r.currency) ~= nil
		and (r.amount or 0) > 0
	return paid or (r.boost ~= nil and (r.minutes or 0) > 0)
end

-- What is wrong with a `quests:` spec block (empty when it is fine). Ids are unique across both
-- pools, since a claim names one; a reward pays a known currency amount or boost minutes.
function Quests.validate(spec: any, currencies: { string }): { string }
	local errors, ids = {}, {}
	for _, span in Quests.SPANS do
		local def = spec[span]
		if type(def) ~= "table" or type(def.pool) ~= "table" then
			table.insert(errors, `{span}: needs a pool`)
			continue
		end
		if type(def.picks) ~= "number" or def.picks < 1 or def.picks > #def.pool then
			table.insert(errors, `{span}.picks: must be 1 to {#def.pool}`)
		end
		for index, q in def.pool do
			local path = `{span}.pool[{index}]`
			if ids[q.id] then
				table.insert(errors, `{path}.id: duplicate {q.id}`)
			elseif not table.find(Quests.KINDS, q.kind) then
				table.insert(errors, `{path}.kind: unknown {q.kind}`)
			elseif not Quests.rewardOk(q.reward or {}, currencies) then
				table.insert(errors, `{path}.reward: a known currency amount or boost minutes`)
			end
			ids[q.id] = true
		end
	end
	return errors
end

return Quests
