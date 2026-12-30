--!strict
-- Daily Trio (#888) on the server: shared/DailyTrio's rules over the save. The pool is read from
-- Config, so every place of a game picks the same three. Every minigame result goes through `run`;
-- ClaimTrio pays the next rung through deps.pay (a failed pay puts the rung back); `publish` gets
-- DailyTrio.view on join, after a run moves a slot and after every claim (a claim past midnight
-- just re-syncs the new day). Deps keep it Lune-testable.
local Trio = {}

export type Deps = {
	rules: any, -- shared/DailyTrio
	now: () -> number, -- os.time: the UTC day the picks seed from
	data: (player: any) -> any?, -- saves.get
	publish: (player: any, view: any) -> (),
	pay: (player: any, data: any, reward: any) -> boolean,
}

-- The minigames that report a scored result for every run, by the Config key that turns them on.
local GAMES: { [string]: string } = { race = "race", gust = "catch", obby = "obby" }
Trio.GAMES = table.freeze(GAMES)

function Trio.pool(config: any): { string }
	local pool: { string } = {}
	for key, id in GAMES do
		if (config.minigames or {})[key] then
			table.insert(pool, id)
		end
	end
	if config.event and config.event.raid then
		table.insert(pool, "raid")
	end
	table.sort(pool)
	return pool
end

function Trio.new(config: any, deps: Deps)
	local R, pool, self = deps.rules, Trio.pool(config), {}

	function self.sync(player: any)
		local data = deps.data(player)
		if data and #pool > 0 then
			deps.publish(player, R.view(data, pool, deps.now()))
		end
	end

	-- A finished run's result ({ id, stars, outcome }).
	function self.run(player: any, result: any?)
		local data = deps.data(player)
		if data and result and R.record(data, pool, result, deps.now()) then
			self.sync(player)
		end
	end

	function self.claim(player: any): boolean
		local data = deps.data(player)
		if not data then
			return false
		end
		local rung, reward = R.claim(data, pool, deps.now())
		local paid = rung ~= nil and deps.pay(player, data, reward)
		if rung and not paid then
			data.trio.claimed = rung - 1
		end
		self.sync(player)
		return paid
	end

	return self
end

return table.freeze(Trio)
