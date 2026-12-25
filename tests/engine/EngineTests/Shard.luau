--!strict
-- Splits Jest suites across Luau Execution shards. Pure, so Lune specs cover it.
local Shard = {}

-- The suite names shard `shard` of `shards` runs: sorted, de-duplicated, round-robin.
function Shard.pick(names: { string }, shard: number, shards: number): { string }
	local sorted, seen = {}, {}
	for _, name in names do
		if not seen[name] then
			seen[name] = true
			table.insert(sorted, name)
		end
	end
	table.sort(sorted)
	local mine = {}
	for i, name in sorted do
		if (i - 1) % shards == shard - 1 then
			table.insert(mine, name)
		end
	end
	return mine
end

-- A Jest testPathPattern matching exactly these suites. Jest paths look like `Suites/Name.spec`.
function Shard.pattern(names: { string }): string
	local escaped = {}
	for _, name in names do
		table.insert(escaped, (string.gsub(name, "[^%w_]", "\\%0")))
	end
	return `/({table.concat(escaped, "|")})\\.spec$`
end

return Shard
