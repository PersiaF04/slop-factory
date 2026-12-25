--!strict
-- PvP duels (#295): one player challenges another, who accepts within `inviteSeconds`; both
-- start at `health` and trade server-paced hits with their unlocked techniques at base damage.
-- No pass, product or transformation multiplier applies, so nothing paid wins a duel. The
-- winner earns `reward` coins for at most `dailyWins` wins a day; a forfeit pays nothing.
-- State lives in server memory; players are any keys (Player instances in game).
local Rules = require("./Rules")

local Duel = {}

function Duel.new(): any
	return { invites = {}, fights = {} }
end

-- `from` invites `to`; a newer invite to the same player replaces the older one.
function Duel.challenge(state: any, from: any, to: any, now: number): (boolean, string?)
	if from == to then
		return false, "not yourself"
	elseif state.fights[from] or state.fights[to] then
		return false, "already dueling"
	end
	state.invites[to] = { from = from, at = now }
	return true
end

-- `to` accepts its pending invite: the fight starts with both at full health.
function Duel.accept(config: any, state: any, to: any, now: number): any?
	local invite = state.invites[to]
	state.invites[to] = nil
	if not invite or now - invite.at > config.duel.inviteSeconds or now < invite.at then
		return nil
	elseif state.fights[invite.from] or state.fights[to] then
		return nil
	end
	local fight = {
		players = { invite.from, to },
		health = { [invite.from] = config.duel.health, [to] = config.duel.health },
		hitAt = {},
	}
	state.fights[invite.from], state.fights[to] = fight, fight
	return fight
end

local function opponent(fight: any, player: any): any
	return if fight.players[1] == player then fight.players[2] else fight.players[1]
end

local function finish(state: any, fight: any)
	for _, player in fight.players do
		state.fights[player] = nil
	end
end

-- A hit with an unlocked technique, at most once per attack cooldown. Returns the damage and,
-- when it ends the fight, the winner and loser.
function Duel.hit(
	config: any,
	state: any,
	player: any,
	data: any,
	id: string,
	now: number
): (number, any?, any?)
	local fight = state.fights[player]
	if not fight then
		return 0
	end
	local last = fight.hitAt[player]
	if last and now - last < config.attack.cooldown and now >= last then
		return 0
	end
	local damage = 0
	for _, technique in Rules.techniques(config, data) do
		damage = if technique.id == id then technique.damage else damage
	end
	if damage == 0 then
		return 0
	end
	fight.hitAt[player] = now
	local target = opponent(fight, player)
	fight.health[target] = math.max(0, fight.health[target] - damage)
	if fight.health[target] > 0 then
		return damage
	end
	finish(state, fight)
	return damage, player, target
end

-- A player who leaves forfeits: the fight ends and the opponent is returned (no reward).
function Duel.leave(state: any, player: any): any?
	state.invites[player] = nil
	local fight = state.fights[player]
	if not fight then
		return nil
	end
	finish(state, fight)
	return opponent(fight, player)
end

-- Coins a win pays today (`day` from the server clock): `reward` for the first `dailyWins`.
function Duel.reward(config: any, data: any, day: number): number
	if data.duelDay ~= day then
		data.duelDay, data.duelWins = day, 0
	end
	if data.duelWins >= config.duel.dailyWins then
		return 0
	end
	data.duelWins += 1
	return config.duel.reward
end

return Duel
