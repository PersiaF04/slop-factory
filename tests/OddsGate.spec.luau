-- Paid random items gate (#93): every roll source of every committed game has an odds table
-- that adds up to exactly 100%, with and without its luck passes, and every paid roll source
-- has an Odds UI in its template's client. Templates whose server rolls must list their
-- roll sources in Rules.rollSources.
local fs = require("@lune/fs")
local Odds = require("../packages/framework/src/Odds")

-- A template still being built (stacked PRs) may not have its server or client yet: it
-- cannot roll without a server, and a missing client fails the Odds UI check.
local function read(path: string): string
	return if fs.isFile(path) then fs.readFile(path) else ""
end

local function sum(rows): number
	local total = 0
	for _, row in rows do
		total += row.hundredths
	end
	return total
end

return function(t)
	for _, template in fs.readDir("templates") do
		local root = `templates/{template}/src`
		local server = read(`{root}/server/init.server.luau`)
		local rolls = string.find(server, "Collectibles.roll", 1, true)
			or string.find(server, "Odds.roll", 1, true)
		local Rules = require(`../{root}/shared/Rules`)
		t.test(`{template}: rolling templates list their roll sources`, function()
			t.expect(
				not rolls or Rules.rollSources,
				`{template} rolls but has no Rules.rollSources`
			)
		end)
		if Rules.rollSources then
			local client = read(`{root}/client/init.client.luau`)
			local configs = { `{root}/shared/Config` }
			for _, slug in fs.readDir("games") do
				local spec = `games/{slug}/spec.yaml`
				if
					fs.isFile(spec)
					and string.find(fs.readFile(spec), `\ntemplate: {template}\n`, 1, true)
				then
					table.insert(configs, `games/{slug}/Config`)
				end
			end
			for _, path in configs do
				t.test(`{path}: odds add up to 100% and paid rolls show odds`, function()
					local config = require(`../{path}`)
					local maxLuck = 1
					for _, pass in config.monetization.passes do
						maxLuck += pass.perk.luck or 0
					end
					for _, source in Rules.rollSources(config) do
						for _, luck in { 1, maxLuck } do
							local total = sum(Odds.rows(Odds.weights(source.rarities, luck)))
							t.expect(total == 10000, `{source.name} at luck {luck}: {total / 100}%`)
						end
						t.expect(
							not source.paid or string.find(client, "Odds.rows", 1, true),
							`{source.name} is a paid roll without an Odds UI`
						)
					end
				end)
			end
		end
	end
end
