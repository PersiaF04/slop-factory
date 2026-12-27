--!strict
-- TrainPower (#1204, part of #1175): the Train button's pure rules. Its charge ring fills with
-- the server's Momentum combo (Rules.COMBO, set as the "Combo" attribute), its ring colour is
-- the power tier the server's "Upgrade" level has reached, a Breeze burst flies on each
-- confirmed gain (throttled, so Turbo Clicker never floods the FX budget), and an auto-train
-- tag shows when an existing autoTrain pass is owned. Display only: the server decides every
-- gain, combo and pass; nothing here changes a reward. Text is a string table (localisable).

local TrainPower = {}

-- Power tiers by upgrade level (upgrades restart each rebirth). `tone` is a Theme.base token.
TrainPower.TIERS = table.freeze({
	table.freeze({ at = 0, tone = "sky" }),
	table.freeze({ at = 5, tone = "buy" }),
	table.freeze({ at = 15, tone = "skyDeep" }),
	table.freeze({ at = 30, tone = "close" }),
	table.freeze({ at = 50, tone = "premium" }),
})
TrainPower.BURST_GAP = 0.35 -- seconds between Breeze bursts
TrainPower.BURST_MAX = 4 -- paper bits a burst, inside FxPool.BUDGET.coins
TrainPower.AUTO_IDLE = 1.2 -- seconds with no tap before a gain counts as Auto Train's
TrainPower.TEXT = table.freeze({ auto = "Auto", autoTimes = "Auto x%d", rate = "+%s %s per tap" })

-- The tier index and its tone for an upgrade level (nil or negative reads as 0).
function TrainPower.tier(upgrade: number?): (number, string)
	local level, index = math.max(upgrade or 0, 0), 1
	for i, t in TrainPower.TIERS do
		if level >= t.at then
			index = i
		end
	end
	return index, TrainPower.TIERS[index].tone
end

-- How full the charge ring is: combo 1 is empty, Rules.COMBO.max is full.
function TrainPower.fill(combo: number?, max: number): number
	if max <= 1 then
		return 0
	end
	return math.clamp(((combo or 1) - 1) / (max - 1), 0, 1)
end

-- The two half-ring gradient rotations (degrees) that draw `fill` clockwise from the top: the
-- right half sweeps 0..180 first, then the left half 180..360.
function TrainPower.ring(fill: number): (number, number)
	local f = math.clamp(fill, 0, 1)
	return math.min(f, 0.5) * 360, 180 + math.max(f - 0.5, 0) * 360
end

-- Paper bits for a gain of `amount` at `now`, after the last burst at `last`: 0 inside the gap.
function TrainPower.burst(amount: number, last: number, now: number): number
	if amount <= 0 or now - last < TrainPower.BURST_GAP then
		return 0
	end
	local digits = math.floor(math.log10(math.max(amount, 1)))
	return math.clamp(1 + digits, 1, TrainPower.BURST_MAX)
end

-- Taps a second the owned autoTrain passes give (true is 1, a number that many; they stack),
-- 0 when none is owned. `owns(id)` is the caller's ownership check; id 0 is an unset pass.
function TrainPower.autoTaps(passes: { any }, owns: (number) -> boolean): number
	local taps = 0
	for _, pass in passes do
		local perk = pass.perk and pass.perk.autoTrain
		if perk and pass.id ~= 0 and owns(pass.id) then
			taps += if perk == true then 1 else math.floor(perk)
		end
	end
	return taps
end

-- The auto-train tag's text for `taps` a second ("" when none).
-- The Train button's per-tap line from the server's PerTap attribute ("" until it arrives).
function TrainPower.rateText(perTap: any, currency: string, abbr: (number) -> string): string
	if type(perTap) ~= "number" or perTap <= 0 then
		return ""
	end
	return string.format(TrainPower.TEXT.rate, abbr(math.floor(perTap)), currency)
end

function TrainPower.autoText(taps: number): string
	if taps <= 0 then
		return ""
	end
	return if taps == 1
		then TrainPower.TEXT.auto
		else string.format(TrainPower.TEXT.autoTimes, taps)
end

return table.freeze(TrainPower)
