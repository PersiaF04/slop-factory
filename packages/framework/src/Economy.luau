--!strict
-- Server-authoritative balances stored in the player's save data (`data.currencies`).
-- Only server code calls this. Clients see balances through `onChanged` replication and
-- send intents (never amounts) through guarded remotes, so no client can set a balance.

export type Delta = { currency: string, amount: number, reason: string }
export type OnChanged = (owner: any, currency: string, balance: number, delta: Delta) -> ()

local Economy = {}
Economy.__index = Economy

export type Economy = typeof(setmetatable(
	{} :: { currencies: { string }, onChanged: OnChanged? },
	Economy
))

function Economy.new(currencies: { string }, onChanged: OnChanged?): Economy
	return setmetatable({ currencies = currencies, onChanged = onChanged }, Economy)
end

function Economy.balance(_self: Economy, data: any, currency: string): number
	local currencies = data.currencies or {}
	return currencies[currency] or 0
end

-- Applies every delta or none (e.g. a price in two currencies). Amounts must be finite
-- integers; positive earns, negative spends; no balance may go below zero.
function Economy.applyAll(
	self: Economy,
	owner: any,
	data: any,
	deltas: { Delta }
): (boolean, string?)
	local totals: { [string]: number } = {}
	for _, delta in deltas do
		local amount = delta.amount
		if not table.find(self.currencies, delta.currency) then
			return false, `unknown currency {delta.currency}`
		end
		if
			type(amount) ~= "number"
			or amount ~= amount
			or math.abs(amount) == math.huge
			or amount % 1 ~= 0
		then
			return false, `invalid amount for {delta.currency}`
		end
		totals[delta.currency] = (totals[delta.currency] or 0) + amount
	end
	for currency, total in totals do
		if self:balance(data, currency) + total < 0 then
			return false, `not enough {currency}`
		end
	end
	data.currencies = data.currencies or {}
	for _, delta in deltas do
		local balance = self:balance(data, delta.currency) + delta.amount
		data.currencies[delta.currency] = balance
		if self.onChanged then
			self.onChanged(owner, delta.currency, balance, delta)
		end
	end
	return true, nil
end

function Economy.apply(self: Economy, owner: any, data: any, delta: Delta): (boolean, string?)
	return self:applyAll(owner, data, { delta })
end

function Economy.canAfford(self: Economy, data: any, currency: string, amount: number): boolean
	return self:balance(data, currency) >= amount
end

return Economy
