--!strict
-- The prize-wheel spin bank (#2185): the hourly timer banks spins up to its cap, while
-- reward and Robux spins ignore it. data.spin = { bank, paid, timer }. Old saves migrate once.
local SpinBank = {}

export type Prize = { name: string, weight: number, amount: number }

SpinBank.INTERVAL = 3600
SpinBank.CAP = 10
SpinBank.LEGACY_NEEDS = { 300, 900 } -- the replaced model's 5/15-minute thresholds

local function state(data: any, day: number?): any
	local spin = data.spin
	if spin == nil then
		spin = { bank = 0, paid = 0, timer = 0 }
		data.spin = spin
	elseif spin.bank == nil then
		local used = if spin.used == true then 1 else spin.used or 0
		local ready = spin.day == day
			and used < #SpinBank.LEGACY_NEEDS
			and (spin.played or 0) >= SpinBank.LEGACY_NEEDS[used + 1]
		local paid = spin.extra or 0
		spin = { bank = paid + (if ready then 1 else 0), paid = paid, timer = 0 }
		data.spin = spin
	end
	spin.bank, spin.paid, spin.timer = spin.bank or 0, spin.paid or 0, spin.timer or 0
	return spin
end

-- Count in-game seconds toward the timer. A full interval banks one spin only below the cap;
-- timer spins due while the bank is at the cap are lost, not queued.
function SpinBank.tick(data: any, day: number, seconds: number, interval: number?, cap: number?)
	local spin = state(data, day)
	local every = interval or SpinBank.INTERVAL
	spin.timer += math.max(0, seconds)
	while spin.timer >= every do
		spin.timer -= every
		if spin.bank < (cap or SpinBank.CAP) then
			spin.bank += 1
		end
	end
end

-- Seconds until the next timer spin; the timer runs even while banked spins are unspent.
function SpinBank.left(data: any, day: number, interval: number?): number
	return math.max(0, (interval or SpinBank.INTERVAL) - state(data, day).timer)
end

function SpinBank.bank(data: any, day: number): number
	return state(data, day).bank
end

function SpinBank.paid(data: any, day: number): number
	return state(data, day).paid
end

-- Reward or purchase spins ignore the timer cap. Paid spins are spent last so a restricted
-- player can still receive their deterministic prize.
function SpinBank.grant(data: any, day: number, count: number, paid: boolean?)
	local spin = state(data, day)
	count = math.max(0, count)
	spin.bank += count
	if paid then
		spin.paid += count
	end
end

-- Gem skip price: whole minutes left, rounded up, times the spec's per-minute price.
function SpinBank.skipCost(data: any, day: number, interval: number, perMinute: number): number
	return math.max(1, math.ceil(SpinBank.left(data, day, interval) / 60)) * perMinute
end

-- Finish the current timer. This is a timer spin, so the cap applies; false at the cap.
function SpinBank.finish(data: any, day: number, cap: number?): boolean
	local spin = state(data, day)
	if spin.bank >= (cap or SpinBank.CAP) then
		return false
	end
	spin.bank += 1
	spin.timer = 0
	return true
end

-- The cheapest wedge worth at least the wheel's average, for a restricted player's paid spin.
function SpinBank.fixed(prizes: { Prize }): Prize
	local total, paid = 0, 0
	for _, prize in prizes do
		total += prize.weight
		paid += prize.weight * prize.amount
	end
	local best = prizes[1]
	for _, prize in prizes do
		if
			prize.amount * total >= paid
			and (best.amount * total < paid or prize.amount < best.amount)
		then
			best = prize
		end
	end
	return best
end

-- Spend one spin if the bank has one, rolling `prizes` with `random()` in [0, 1). Unpaid
-- spins go first. The second return marks a paid spin; `fixedPaid` makes that one `fixed`.
function SpinBank.spin(
	data: any,
	day: number,
	prizes: { Prize },
	random: () -> number,
	fixedPaid: boolean?
): (Prize?, boolean)
	local spin = state(data, day)
	if spin.bank <= 0 then
		return nil, false
	end
	local paidSpin = spin.bank <= spin.paid
	spin.bank -= 1
	if paidSpin then
		spin.paid -= 1
		if fixedPaid then
			return SpinBank.fixed(prizes), true
		end
	end
	local total = 0
	for _, prize in prizes do
		total += prize.weight
	end
	local pick, prize = random() * total, prizes[#prizes]
	for _, candidate in prizes do
		pick -= candidate.weight
		if pick < 0 then
			prize = candidate
			break
		end
	end
	return prize, paidSpin
end

return SpinBank
