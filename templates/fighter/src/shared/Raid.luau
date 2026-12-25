--!strict
-- Transformation and PvE raid bosses, all on the server. Clients send "transform" and
-- "hit <technique>" intents; the server checks unlocks, pacing and its own clock, keeps the
-- boss's health, and pays every fighter who dealt damage exactly once when the boss falls.
local Rules = require("./Rules")

local Raid = {}

-- Starts a transformation if the fighter has the total and is off cooldown.
function Raid.transform(config: any, data: any, now: number): (boolean, string?)
	local form = config.transformation
	if Rules.total(config, data) < form.total then
		return false, "not strong enough"
	elseif data.transformedAt and now < data.transformedAt + form.seconds + form.cooldown then
		return false, "cooling down"
	end
	data.transformedAt = now
	return true
end

-- The Instant Transform product: transforms now, whatever the total or cooldown. Granted
-- through Receipts, so each purchase applies exactly once; never yields.
function Raid.force(_config: any, data: any, now: number): boolean
	data.transformedAt = now
	return true
end

-- Training and damage multiplier from an active transformation (1 otherwise).
function Raid.multiplier(config: any, data: any, now: number): number
	local at = data.transformedAt
	local active = at ~= nil and now >= at and now < at + config.transformation.seconds
	return if active then config.transformation.multiplier else 1
end

export type State = { boss: any, health: number, damage: { [any]: number }, paid: { [any]: boolean } }

function Raid.start(boss: any): State
	return { boss = boss, health = boss.health, damage = {}, paid = {} }
end

-- One server-paced hit with an unlocked technique; returns the damage dealt.
function Raid.hit(
	config: any,
	state: State,
	data: any,
	player: any,
	id: string,
	now: number
): (number, string?)
	if state.health <= 0 then
		return 0, "already defeated"
	elseif data.hitAt and now >= data.hitAt and now - data.hitAt < config.attack.cooldown then
		return 0, "too fast"
	end
	for _, technique in Rules.techniques(config, data) do
		if technique.id == id then
			local amount =
				math.min(state.health, technique.damage * Raid.multiplier(config, data, now))
			state.health -= amount
			state.damage[player] = (state.damage[player] or 0) + amount
			data.hitAt = now
			return amount
		end
	end
	return 0, "technique locked"
end

-- Rewards still owed once the boss has fallen: one per fighter who dealt damage, marked paid
-- as they are returned, so calling it again never pays twice.
function Raid.rewards(state: State): { { player: any, amount: number } }
	local owed = {}
	if state.health > 0 then
		return owed
	end
	for player in state.damage do
		if not state.paid[player] then
			state.paid[player] = true
			table.insert(owed, { player = player, amount = state.boss.reward })
		end
	end
	return owed
end

return Raid
