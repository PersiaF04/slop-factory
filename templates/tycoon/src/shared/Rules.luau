--!strict
-- Pure tycoon rules shared by server and client (the client only uses them for display).
-- data.slot is the claimed plot (0 = none); data.plot[id] = true marks bought buttons.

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
	return data.plot[id] == true
end

-- Buys one button with the config's currency through the economy ledger. Needs a claimed
-- plot, an unowned button and its `requires` bought.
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
	elseif data.slot == 0 then
		return false, "no plot"
	elseif Rules.isBought(data, id) then
		return false, "already bought"
	elseif button.requires and not Rules.isBought(data, button.requires) then
		return false, "locked"
	end
	local delta = { currency = config.currency, amount = -button.cost, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, delta)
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
	return {
		currencies = currencies,
		plot = {},
		slot = 0,
		buffer = 0,
		carry = 0,
		lastSeen = 0,
		rebirths = 0,
	}
end

return Rules
