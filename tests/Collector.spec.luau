local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Rules = require("../templates/collector/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

return function(t)
	t.test("sample config passes the framework validators", function()
		Collectibles.new(Config.collection)
		t.expect(Config.inventory.slots <= Config.inventory.capacity, "slots fit the capacity")
	end)

	t.test("defaults give a fresh, unshared save", function()
		local a, b = Rules.defaults(Config), Rules.defaults(Config)
		t.expect(a.currencies.Coins == 0 and a.currencies.Gems == 0)
		t.expect(a.defence == 0 and a.lockedUntil == 0 and next(a.inventory) == nil)
		a.thefts.x = true
		a.inventory.y = true
		t.expect(next(b.thefts) == nil and next(b.inventory) == nil, "tables are not shared")
		SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) }):fresh()
	end)
end
