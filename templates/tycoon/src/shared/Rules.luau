--!strict
-- Pure tycoon rules: plot claims and build buttons.
-- data.built[id] = true for every bought button; data.pending is cash waiting in the collector.

local Rules = {}

-- Gives `owner` the first free plot (plots[i] is its owner or false); one plot per owner.
function Rules.claim(plots: { any }, owner: any): number?
	if table.find(plots, owner) then
		return nil
	end
	local index = table.find(plots, false)
	if index then
		plots[index] = owner
	end
	return index
end

-- Frees the owner's plot when they leave; returns its index.
function Rules.release(plots: { any }, owner: any): number?
	local index = table.find(plots, owner)
	if index then
		plots[index] = false
	end
	return index
end

function Rules.button(config: any, id: string): any
	for _, button in config.buttons do
		if button.id == id then
			return button
		end
	end
	return nil
end

-- A button is shown (and buyable) once its requirement is built and until it is bought.
function Rules.available(config: any, data: any, id: string): boolean
	local button = Rules.button(config, id)
	local built = data.built or {}
	return button ~= nil and not built[id] and (button.requires == nil or built[button.requires])
end

-- Buys a button with the cash currency through the economy ledger, once.
function Rules.buy(config: any, economy: any, owner: any, data: any, id: string): (boolean, string?)
	if not Rules.available(config, data, id) then
		return false, "not available"
	end
	local cost = Rules.button(config, id).cost
	local ok, reason =
		economy:apply(owner, data, { currency = config.cash, amount = -cost, reason = "Shop" })
	if ok then
		data.built = data.built or {}
		data.built[id] = true
	end
	return ok, reason
end

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, built = {}, pending = 0, rebirths = 0 }
end

return Rules
