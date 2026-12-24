--!strict
-- Pure tycoon rules shared by server and client (the client only uses them for display).
-- Save shape: currencies, plot (bought button ids), buffer (ore), carry (fractional cash),
-- slot (claimed plot index, nil when unclaimed), lastSeen, rebirths.

local Rules = {}

function Rules.button(config: any, id: string): any
	for _, button in config.buttons do
		if button.id == id then
			return button
		end
	end
	return nil
end

function Rules.isBought(data: any, id: string): boolean
	return data.plot ~= nil and data.plot[id] == true
end

-- Buys one button: needs a claimed plot, an unbought button whose `requires` is bought, and
-- the cost through the economy ledger. Records the purchase only if the spend succeeded.
function Rules.buy(
	config: any,
	economy: any,
	owner: any,
	data: any,
	id: string
): (boolean, string?)
	local button = Rules.button(config, id)
	if not button then
		return false, "unknown button"
	end
	if data.slot == nil then
		return false, "no plot claimed"
	end
	if Rules.isBought(data, id) then
		return false, "already bought"
	end
	if button.requires and not Rules.isBought(data, button.requires) then
		return false, "requires " .. button.requires
	end
	local ok, reason =
		economy:apply(owner, data, { currency = "Cash", amount = -button.cost, reason = "Shop" })
	if ok then
		data.plot[id] = true
	end
	return ok, reason
end

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, plot = {}, buffer = 0, carry = 0, lastSeen = 0, rebirths = 0 }
end

return Rules
