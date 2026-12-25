--!strict
-- Splits the nightly report by audience tier (#206): per tier, how many games, mean D1/D7
-- retention and ARPDAU over the games with data, and the verdict counts, so the kill/keep
-- job shows which tiers pay off.
local Audience = require("../factory/audience")

local Tiers = {}

local function mean(rows: { any }, field: string): number?
	local total, count = 0, 0
	for _, row in rows do
		if type(row[field]) == "number" then
			total, count = total + row[field], count + 1
		end
	end
	return if count > 0 then total / count else nil
end

-- One entry per tier, in Audience.TIERS order; tiers with no games are left out.
function Tiers.split(games: { any }): { any }
	local out = {}
	for _, tier in Audience.TIERS do
		local rows = {}
		for _, row in games do
			if (row.audience or Audience.DEFAULT) == tier.id then
				table.insert(rows, row)
			end
		end
		if #rows > 0 then
			local verdicts = {}
			for _, row in rows do
				verdicts[row.verdict] = (verdicts[row.verdict] or 0) + 1
			end
			table.insert(out, {
				audience = tier.id,
				games = #rows,
				d1 = mean(rows, "d1"),
				d7 = mean(rows, "d7"),
				arpdau = mean(rows, "arpdau"),
				verdicts = verdicts,
			})
		end
	end
	return out
end

return Tiers
