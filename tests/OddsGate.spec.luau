-- Paid random items gate (#93): every roll source of every committed game has an odds table
-- that adds up to exactly 100%, with and without its luck passes, and every paid roll source
-- has an Odds UI in its template's client and a RandomPolicy check in its server. Templates whose server rolls must list their
-- roll sources in Rules.rollSources.
local fs = require("@lune/fs")
local Odds = require("../packages/framework/src/Odds")

-- A template still being built (stacked PRs) may not have its server or client yet: it
-- cannot roll without a server, and a missing client fails the Odds UI check.
local function read(path: string): string
	return if fs.isFile(path) then fs.readFile(path) else ""
end

-- Every client file's source: a paid roll's disclosed odds may live in a module (the
-- simulator's OddsShelf or a place event's DuneStore), not only in init.client.
local function clientCode(dir: string, out: { string }): { string }
	if not fs.isDir(dir) then
		return out
	end
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			clientCode(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, fs.readFile(path))
		end
	end
	return out
end

-- The server builds a RandomPolicy gate and asks it whether a player is restricted.
local function policyChecked(server: string): boolean
	return string.find(server, "RandomPolicy.new(", 1, true) ~= nil
		and string.find(server, ".restricted(", 1, true) ~= nil
end

local function sum(rows): number
	local total = 0
	for _, row in rows do
		total += row.hundredths
	end
	return total
end

return function(t)
	t.test("the policy check needs both the gate and a restricted lookup", function()
		t.expect(policyChecked("local p = RandomPolicy.new(lookup)\nif p.restricted(player) then"))
		t.expect(not policyChecked("local p = RandomPolicy.new(lookup)"), "built but never asked")
		t.expect(not policyChecked("Collectibles.roll(c, rng)"), "no gate at all")
	end)

	for _, template in fs.readDir("templates") do
		local root = `templates/{template}/src`
		-- ProductsServer (#1756): the simulator's RandomPolicy gate moved with the pass block.
		local server = read(`{root}/server/init.server.luau`)
			.. read(`{root}/server/ProductsServer.luau`)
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
			local client = table.concat(clientCode(`{root}/client`, {}), "\n")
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
						-- A source whose table is percentages must itself sum to 100:
						-- Odds.rows would silently renormalize a table that doesn't.
						if source.percent then
							local raw = 0
							for _, rarity in source.rarities do
								raw += rarity.weight
							end
							t.expect(math.abs(raw - 100) < 1e-6, `{source.name} odds sum {raw}%`)
						end
						t.expect(
							not source.paid
								or string.find(client, source.ui or "Odds.rows", 1, true) ~= nil,
							`{source.name} is a paid roll without an Odds UI`
						)
						-- Engagement rules R14/R14b: a paid roll reaches no policy-restricted
						-- player, so its server asks RandomPolicy (PolicyService) first.
						t.expect(
							not source.paid or policyChecked(server),
							`{source.name} is a paid roll but the server never asks RandomPolicy`
						)
					end
				end)
			end
		end
	end
end
