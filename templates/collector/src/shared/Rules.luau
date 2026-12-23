--!strict
-- Pure collector rules shared by server and client. `now` and `roll` are injected by callers.

local Rules = {}

-- Defaults for a new save, derived from the config.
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
		thefts = {},
	}
end

return Rules
