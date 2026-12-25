-- Every framework module must load in the real engine, where string requires resolve
-- against instances rather than files.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.Jest["@jsdotlua"]["jest-globals"])
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it

describe("Framework", function()
	for _, module in ReplicatedStorage.Framework:GetChildren() do
		if module:IsA("ModuleScript") then
			it(`loads {module.Name}`, function()
				expect(function()
					require(module)
				end).never.toThrow()
			end)
		end
	end
end)
