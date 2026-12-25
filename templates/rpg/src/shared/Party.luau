--!strict
-- Rpg parties (live server state, not saved): up to config.party.size players, and the
-- XP split of a kill among the members close enough to share it.
-- state = { of = { [userId] = party }, nextId, invites = { [target] = host } };
-- a party = { id, leader, members }.

local Party = {}

function Party.state(): any
	return { of = {}, nextId = 0, invites = {} }
end

-- `joiner` joins `host`'s party (made on the spot if the host has none). Fails when the
-- joiner is already in a party or the party is full.
function Party.join(config: any, state: any, host: number, joiner: number): (boolean, string?)
	if host == joiner or state.of[joiner] ~= nil then
		return false, "in a party"
	end
	local party = state.of[host]
	if party == nil then
		state.nextId += 1
		party = { id = state.nextId, leader = host, members = { host } }
		state.of[host] = party
	end
	if #party.members >= config.party.size then
		return false, "full"
	end
	table.insert(party.members, joiner)
	state.of[joiner] = party
	return true, nil
end

-- Leaves (or disconnects from) a party; the next member leads, a lone member disbands it.
function Party.leave(state: any, player: number)
	local party = state.of[player]
	if party == nil then
		return
	end
	state.of[player] = nil
	table.remove(party.members, table.find(party.members, player))
	if party.leader == player then
		party.leader = party.members[1]
	end
	if #party.members == 1 then
		state.of[party.members[1]] = nil
	end
end

-- `host` invites `target`; a later invite replaces it. accept() joins the inviter's party.
function Party.invite(state: any, host: number, target: number)
	state.invites[target] = if host ~= target then host else nil
end

function Party.accept(config: any, state: any, target: number): (boolean, string?)
	local host = state.invites[target]
	state.invites[target] = nil
	if host == nil then
		return false, "no invite"
	end
	return Party.join(config, state, host, target)
end

-- The killer's party, or just the killer.
function Party.members(state: any, player: number): { number }
	local party = state.of[player]
	return if party then table.clone(party.members) else { player }
end

-- XP each sharer gets for a kill worth `xp`: the pool grows by `bonus` per extra sharer
-- and splits evenly, rounded down, never below 1.
function Party.split(config: any, xp: number, sharers: number): number
	assert(sharers >= 1 and sharers <= config.party.size, "bad sharer count")
	local pool = xp * (1 + config.party.bonus * (sharers - 1))
	return math.max(1, math.floor(pool / sharers))
end

return Party
