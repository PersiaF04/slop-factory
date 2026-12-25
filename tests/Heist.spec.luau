local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Heist = require("../templates/collector/src/shared/Heist")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/collector/src/shared/Rules")

local inventory =
	Inventory.new({ collection = Collectibles.new(Config.collection), capacity = 2, slots = 4 })

-- Victim "v" has a placed Bagelphant (i1) and a stored Toastronaut (i2); thief "t" is empty.
local function setup()
	local victim, thief = Rules.defaults(Config), Rules.defaults(Config)
	inventory:add(victim, "bagelphant")
	inventory:add(victim, "toastronaut")
	inventory:setEquipped(victim, "i1", true)
	return Heist.new(), victim, thief
end

return function(t)
	t.test("locking a base blocks steals, then waits out a cooldown", function()
		local heist, victim = setup()
		t.expect(Heist.lock(Config, heist, "v", 0) and Heist.isLocked(heist, "v", 29))
		t.expect(not Heist.grab(Config, heist, "t", "v", victim, "i1", 0, 10), "locked")
		t.expect(not Heist.isLocked(heist, "v", 30) and not Heist.lock(Config, heist, "v", 89))
		t.expect(Heist.lock(Config, heist, "v", 90), "cooldown over")
	end)

	t.test("only a placed character in reach of a free thief can be grabbed", function()
		local heist, victim = setup()
		local function grab(thief, uid, distance)
			return (Heist.grab(Config, heist, thief, "v", victim, uid, distance, 0))
		end
		t.expect(not grab("v", "i1", 0), "own base")
		t.expect(not grab("t", "i1", 31), "too far")
		t.expect(not grab("t", "i2", 0) and not grab("t", "i9", 0), "stored or unknown")
		t.expect(grab("t", "i1", 30) and Heist.carried(heist, "v").i1)
		t.expect(not grab("t", "i1", 0) and not grab("u", "i1", 0), "already carried")
	end)
end
