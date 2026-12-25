--!strict
-- Visiting another player's base. The host picks who may visit ("everyone", "friends" or
-- "nobody"); the server checks it and returns where to put the visitor. Visitors only look:
-- the template's server still refuses any base action from a player who isn't the owner.

export type Setting = "everyone" | "friends" | "nobody"
export type Options = {
	-- Host's chosen setting, from their save (default "friends").
	settingOf: (host: any) -> Setting?,
	isFriends: (a: any, b: any) -> boolean,
	-- Where a visitor spawns at the host's base, or nil if the host has no base yet.
	spawnOf: (host: any) -> any,
}

local Visits = {}

Visits.SETTINGS = { "everyone", "friends", "nobody" }

-- The host's next setting, for a HUD button that cycles everyone -> friends -> nobody.
function Visits.nextSetting(current: string): Setting
	return Visits.SETTINGS[(table.find(Visits.SETTINGS, current) or 0) % #Visits.SETTINGS + 1] :: any
end

-- The next other player after `last` in user-id order, wrapping round; nil when alone.
function Visits.nextHost(userIds: { number }, me: number, last: number?): number?
	local others = {}
	for _, userId in userIds do
		if userId ~= me then
			table.insert(others, userId)
		end
	end
	table.sort(others)
	for _, userId in others do
		if last == nil or userId > last then
			return userId
		end
	end
	return others[1]
end

function Visits.new(options: Options)
	local self = {}

	-- Server handler for a visit intent. Returns the spawn point, or nil and a reason.
	function self.request(visitor: any, host: any): (any, string?)
		if visitor == host then
			return nil, "that's your base"
		end
		local setting = options.settingOf(host) or "friends"
		if
			setting == "nobody" or (setting == "friends" and not options.isFriends(visitor, host))
		then
			return nil, "base closed to visitors"
		end
		local spawn = options.spawnOf(host)
		if spawn == nil then
			return nil, "no base yet"
		end
		return spawn, nil
	end

	return self
end

return Visits
