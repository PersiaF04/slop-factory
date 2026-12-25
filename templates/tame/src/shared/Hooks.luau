--!strict
-- Tame return hooks, on the server's clock (unix seconds, UTC):
-- * a daily streak that pays lures (DailyStreak's day rules, so time zones can't skip a day),
-- * the Glimmer Surge, a timed event for the first SURGE_SECONDS of every UTC hour where
--   wild spawns favour rarer creatures,
-- * overnight bond: followers keep bonding while the player is away, at half rate, capped.

local Hooks = {}

-- HUD strings (string table, never literals in the client).
Hooks.TEXT = {
	claimed = "Day %d streak: +%d lures",
	tomorrow = "Come back tomorrow for more lures",
	surge = "Glimmer Surge! Rare creatures for %d:%02d",
	nextSurge = "Next Glimmer Surge in %d min",
	welcome = "Welcome back! Your followers bonded +%d while you were away",
}

Hooks.DAILY = { currency = "lures", rewards = { 1, 1, 2, 1, 1, 2, 3 }, resetHourUtc = 0 }
Hooks.SURGE_SECONDS = 600
Hooks.SURGE_RARE_BOOST = 3 -- weight multiplier for every rarity except the commonest
Hooks.OFFLINE_RATE = 0.5
Hooks.OFFLINE_CAP = 8 * 3600

-- Framework LiveOps options (Config.liveops): the daily streak pays Hooks.DAILY's lures (a
-- tame spec has no currencies, so the factory gives it no streak of its own), plus the
-- spec's live events.
function Hooks.liveops(liveops: any?): any
	local events = if liveops then liveops.events else nil
	return {
		streak = { currency = "lures", rewards = Hooks.DAILY.rewards, resetHour = 0 },
		events = events or {},
	}
end

-- Lures live in data.lures, not an Economy balance: this stands in for one in
-- DailyStreak.claim(Hooks.DAILY, Hooks.WALLET, player, data, now).
Hooks.WALLET = {
	apply = function(_self: any, _owner: any, data: any, grant: any): (boolean, string?)
		data.lures += grant.amount
		return true, nil
	end,
} :: any

-- Whether the Surge runs at `now`, and seconds until its next change (start or end).
function Hooks.surge(now: number): (boolean, number)
	local into = now % 3600
	if into < Hooks.SURGE_SECONDS then
		return true, Hooks.SURGE_SECONDS - into
	end
	return false, 3600 - into
end

-- The Surge banner at `now`.
function Hooks.surgeText(now: number): string
	local running, left = Hooks.surge(math.floor(now))
	if running then
		return string.format(Hooks.TEXT.surge, left // 60, left % 60)
	end
	return string.format(Hooks.TEXT.nextSurge, math.ceil(left / 60))
end

-- The daily result line: lures paid (0 when already claimed) and the streak day.
function Hooks.dailyText(paid: number, streak: number): string
	return if paid > 0 then string.format(Hooks.TEXT.claimed, streak, paid) else Hooks.TEXT.tomorrow
end

-- The Surge as LiveEvents events (the hour of `now` and the next), so the server asks the
-- framework's LiveEvents.active whether it runs, the same way as remote-config events.
function Hooks.surgeEvents(now: number): { any }
	local hour = now // 3600
	local events = {}
	for h = hour, hour + 1 do
		table.insert(events, {
			id = `surge-{h}`,
			startsAt = h * 3600,
			endsAt = h * 3600 + Hooks.SURGE_SECONDS,
			boost = Hooks.SURGE_RARE_BOOST,
		})
	end
	return events
end

-- A zone spawn spec (Rules.zoneSpec) with rarer weights boosted while the Surge `running`.
function Hooks.surgeSpec(spec: any, running: boolean): any
	if not running then
		return spec
	end
	local top = 0
	for _, rarity in spec.rarities do
		top = math.max(top, rarity.weight)
	end
	local rarities = {}
	for _, rarity in spec.rarities do
		local boost = if rarity.weight < top then Hooks.SURGE_RARE_BOOST else 1
		table.insert(rarities, { name = rarity.name, weight = rarity.weight * boost })
	end
	return { rarities = rarities, collectibles = spec.collectibles }
end

local Rules = require("./Rules")

-- Bond each follower earned while away since data.lastSeen; stamps lastSeen = now.
function Hooks.offlineBond(config: any, data: any, now: number): number
	local away = if data.lastSeen > 0
		then math.clamp(now - data.lastSeen, 0, Hooks.OFFLINE_CAP)
		else 0
	local gained = away * Rules.bondRate(config, data) * Hooks.OFFLINE_RATE
	for _, creature in data.roster do
		if creature.following then
			creature.bond += gained
		end
	end
	data.lastSeen = now
	return gained
end

return Hooks
