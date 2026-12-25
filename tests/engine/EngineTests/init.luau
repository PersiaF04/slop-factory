-- Runs inside the private test place through Open Cloud Luau Execution (tools/luau-exec):
--   require(ServerScriptService.EngineTests)(shard, shards) -> { passed, failed }
-- Each shard runs its share of the Jest Roblox suites under Suites.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shard = require(script.Shard)

return function(shard: number, shards: number)
	local suites = script.Suites
	local names = {}
	for _, module in suites:GetDescendants() do
		local name = string.match(module.Name, "^(.+)%.spec$")
		if module:IsA("ModuleScript") and name then
			table.insert(names, name)
		end
	end
	local mine = Shard.pick(names, shard, shards)
	if #mine == 0 then
		return { passed = 0, failed = 0 }
	end
	local runCLI = require(ReplicatedStorage.Jest["@jsdotlua"].jest).runCLI
	local options = { ci = true, testPathPattern = Shard.pattern(mine) }
	local ok, output = runCLI(suites, options, { suites }):await()
	if not ok then
		error(`Jest failed to run: {output}`)
	end
	local results = output.results
	-- A suite that errors while loading has no failing tests, but it must still fail the run.
	return {
		passed = results.numPassedTests,
		failed = results.numFailedTests + results.numRuntimeErrorTestSuites,
	}
end
