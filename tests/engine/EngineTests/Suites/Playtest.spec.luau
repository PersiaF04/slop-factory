-- The playtest gate (tests/PlaytestGate.spec) replayed in the real engine: the same bots, harness
-- and seed, with every module required as an instance in the test place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.Jest["@jsdotlua"]["jest-globals"])
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

local Bots = ReplicatedStorage.Playtest
local Harness = require(Bots.Harness)
local FRAMEWORK = {}
for _, name in
	{ "Collectibles", "Economy", "Inventory", "Multipliers", "Odds", "Playtest", "Rebirth" }
do
	FRAMEWORK[name] = require(ReplicatedStorage.Framework[name])
end

describe("Playtest", function()
	for _, bot in Bots:GetChildren() do
		if bot.Name ~= "Harness" then
			it(`{bot.Name}: a new player meets the bar, or it is pending its lift`, function()
				local shared = ReplicatedStorage.Templates[bot.Name]
				local ok, report = Harness.play(bot.Name, FRAMEWORK, {
					Config = require(shared.Config),
					Rules = require(shared.Rules),
					Meta = shared:FindFirstChild("Meta") and require(shared.Meta),
					Sim = shared:FindFirstChild("Sim") and require(shared.Sim),
					Bot = require(bot),
				})
				expect(if ok then "ok" else report).toBe("ok")
			end)
		end
	end
end)
