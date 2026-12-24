--!strict
-- Pure collector rules shared by server and client. State changes take `now` and `roll`
-- as arguments so they can be tested without a clock or RNG.

local Rules = {}

-- A fresh save: every currency at 0 and an empty inventory.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, inventory = {}, nextUid = 0 }
end

return Rules
