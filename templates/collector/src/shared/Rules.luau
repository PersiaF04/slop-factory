--!strict
-- Pure collector rules shared by server and client. Time (`now`) and randomness (`roll`)
-- are injected by callers so Lune can test every rule.

local Rules = {}

-- A fresh save: zeroed currencies, empty inventory and base-defence state.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return {
		currencies = currencies,
		inventory = {},
		nextUid = 0,
		defence = 0,
		lockedUntil = 0,
		lastSteal = 0,
		thefts = {},
	}
end

return Rules
