--!strict
-- Budget guard (#487 part 5): ad caps from factory.yaml and kill streaks from docs/retros/.
-- It only records and recommends; spend is always the owner's call, never automation's.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Market = require("./market")

local Budget = {}

Budget.PATH = "factory.yaml"
Budget.RETROS = "docs/retros"
Budget.DEFAULTS = { per_game_cap = 50, monthly_cap = 150 }
Budget.STREAK = 3

-- The caps in factory.yaml's `ads` block, each falling back to its default.
function Budget.caps(path: string?): { per_game_cap: number, monthly_cap: number }
	local file = path or Budget.PATH
	local ads = fs.isFile(file) and (serde.decode("yaml", fs.readFile(file)) or {}).ads or {}
	return {
		per_game_cap = tonumber(ads.per_game_cap) or Budget.DEFAULTS.per_game_cap,
		monthly_cap = tonumber(ads.monthly_cap) or Budget.DEFAULTS.monthly_cap,
	}
end

-- Every retro record (docs/retros/<slug>.yaml) with its slug, oldest launch first.
function Budget.retros(folder: string?): { any }
	local dir, records = folder or Budget.RETROS, {}
	if not fs.isDir(dir) then
		return records
	end
	for _, name in fs.readDir(dir) do
		local slug = string.match(name, "^(.+)%.ya?ml$")
		if slug then
			local record = serde.decode("yaml", fs.readFile(`{dir}/{name}`))
			record.slug = record.slug or slug
			table.insert(records, record)
		end
	end
	table.sort(records, function(a, b)
		local ka, kb = tostring(a.launched or ""), tostring(b.launched or "")
		return if ka == kb then a.slug < b.slug else ka < kb
	end)
	return records
end

-- The hottest genre in the brief other than `skip` (ties: alphabetical), or nil.
local function hottest(market: any?, skip: { [string]: boolean }): (string?, number?)
	local best, heat = nil, -math.huge
	for _, entry in if market then market.genres else {} do
		local h = Market.heat(market, entry.genre) or 0
		if not skip[entry.genre] and (h > heat or (h == heat and entry.genre < (best or ""))) then
			best, heat = entry.genre, h
		end
	end
	return best, if best then heat else nil
end

-- Warnings for `factory ideas`: games and months over their ad caps, and templates whose last
-- three games were killed, with a genre to switch to from the market heat.
function Budget.warnings(records: { any }, caps: any, market: any?): { string }
	local notes, months, order, kills = {}, {}, {}, {}
	for _, record in records do
		local spend, cap = tonumber(record.ad_spend) or 0, caps.per_game_cap
		if spend > cap then
			table.insert(
				notes,
				`budget: {record.slug} spent ${spend} on ads, over the ${cap} per-game cap`
			)
		end
		local month = string.sub(tostring(record.launched or "unknown"), 1, 7)
		if months[month] == nil then
			table.insert(order, month)
		end
		months[month] = (months[month] or 0) + spend
		kills[record.template] = if record.verdict == "kill"
			then (kills[record.template] or 0) + 1
			else 0
	end
	for _, month in order do
		local spend, cap = months[month], caps.monthly_cap
		if spend > cap then
			table.insert(notes, `budget: {month} ad spend is ${spend}, over the ${cap} monthly cap`)
		end
	end
	local streaks, cold = {}, {}
	for template, run in kills do
		if run >= Budget.STREAK then
			table.insert(streaks, template)
			cold[template] = true
		end
	end
	table.sort(streaks)
	for _, template in streaks do
		local genre, heat = hottest(market, cold)
		local advice = if genre then `switch to {genre} (heat {heat})` else "switch genre"
		table.insert(notes, `budget: {template} has {Budget.STREAK} kills in a row; {advice}`)
	end
	return notes
end

return Budget
