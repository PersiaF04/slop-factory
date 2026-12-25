--!strict
-- Free daily spin earned by playing (#295 compulsion loop: come-back hooks). Each server day
-- (DailyStreak.dayIndex) a player who has played `need` seconds earns one spin of a weighted
-- prize wheel. It is never sold, so it is not a paid random item, and its odds are shown
-- anyway (`rows`). Missing a day costs nothing: the spin just waits for tomorrow's play.
-- State lives in data.spin = { day, played, used } (nil on older saves).
local DailySpin = {}

export type Prize = { name: string, weight: number, amount: number }

local function today(data: any, day: number): any
	local spin = data.spin
	if spin == nil or spin.day ~= day then
		spin = { day = day, played = 0, used = false }
		data.spin = spin
	end
	return spin
end

-- Count `seconds` of play on server day `day`.
function DailySpin.play(data: any, day: number, seconds: number)
	local spin = today(data, day)
	spin.played += math.max(0, seconds)
end

-- Seconds of play left before today's spin (0 = ready), or nil once it is used.
function DailySpin.left(data: any, day: number, need: number): number?
	local spin = today(data, day)
	return if spin.used then nil else math.max(0, need - spin.played)
end

-- Spend today's spin: the prize from `random()` in [0, 1), or nil if it isn't ready.
function DailySpin.spin(
	data: any,
	day: number,
	need: number,
	prizes: { Prize },
	random: () -> number
): Prize?
	if DailySpin.left(data, day, need) ~= 0 then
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
	data.spin.used = true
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
