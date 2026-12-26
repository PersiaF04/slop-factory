--!strict
-- Free daily spins earned by playing (#295 compulsion loop: come-back hooks; #888 adds a
-- second spin deeper into the day and paid extra spins). Each server day
-- (DailyStreak.dayIndex) a player who has played `needs[i]` seconds earns the i-th spin of
-- a weighted prize wheel. It is never sold at random, so it is not a paid random item, and
-- its odds are shown anyway (`rows`). Missing a day costs nothing: spins wait for tomorrow.
-- State lives in data.spin = { day, played, used, extra } (nil on older saves; `used` was a
-- boolean once and `extra` only exists on saves that bought a spin).
local DailySpin = {}

export type Prize = { name: string, weight: number, amount: number }

local function today(data: any, day: number): any
	local spin = data.spin
	if spin == nil or spin.day ~= day then
		spin = { day = day, played = 0, used = 0, extra = spin and spin.extra or 0 }
		data.spin = spin
	end
	if spin.used == true then -- saves from before multi-spin marked the one spin used
		spin.used = 1
	end
	spin.extra = spin.extra or 0
	return spin
end

local function list(need: number | { number }): { number }
	return if type(need) == "number" then { need } else need
end

-- Count `seconds` of play on server day `day`.
function DailySpin.play(data: any, day: number, seconds: number)
	local spin = today(data, day)
	spin.played += math.max(0, seconds)
end

-- Seconds of play left before the next spin (0 = ready), or nil once every spin is spent.
function DailySpin.left(data: any, day: number, need: number | { number }): number?
	local spin = today(data, day)
	if spin.extra > 0 then
		return 0
	end
	local needs = list(need)
	if spin.used < #needs then
		return math.max(0, needs[spin.used + 1] - spin.played)
	end
	return nil
end

-- Paid extra spins still waiting on this save (a bought spin survives the day rollover).
function DailySpin.extra(data: any, day: number): number
	return today(data, day).extra
end

-- Grant `count` paid spins (the extra-spin product; money already changed hands).
function DailySpin.grant(data: any, day: number, count: number)
	local spin = today(data, day)
	spin.extra += math.max(0, count)
end

-- Spend a spin: the prize from `random()` in [0, 1), or nil if none is ready. A ready free
-- spin goes first (bought extras are conserved), then an extra, which needs no play at all.
function DailySpin.spin(
	data: any,
	day: number,
	need: number | { number },
	prizes: { Prize },
	random: () -> number
): Prize?
	local spin = today(data, day)
	local needs = list(need)
	if spin.used < #needs and spin.played >= needs[spin.used + 1] then
		spin.used += 1
	elseif spin.extra > 0 then
		spin.extra -= 1
	else
		return nil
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
	return prize
end

-- Odds rows ("Big gust 20%", to 0.1%) for the wheel, shown before the player spins.
function DailySpin.rows(prizes: { Prize }): { string }
	local total, rows = 0, {}
	for _, prize in prizes do
		total += prize.weight
	end
	for _, prize in prizes do
		table.insert(rows, `{prize.name} {math.floor(prize.weight / total * 1000 + 0.5) / 10}%`)
	end
	return rows
end

return DailySpin
