local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Heist = require("../templates/collector/src/shared/Heist")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/collector/src/shared/Rules")
local StealShield = require("../packages/framework/src/StealShield")

local inventory =
	Inventory.new({ collection = Collectibles.new(Config.collection), capacity = 2, slots = 4 })

-- Victim "v" has a placed Bagelphant (i1) and a stored Toastronaut (i2); thief "t" is empty.
local function setup(shield: any?)
	local victim, thief = Rules.defaults(Config), Rules.defaults(Config)
	inventory:add(victim, "bagelphant")
	inventory:add(victim, "toastronaut")
	inventory:setEquipped(victim, "i1", true)
	return Heist.new(shield), victim, thief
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

	t.test("delivering home moves the character exactly once", function()
		local heist, victim, thief = setup()
		Heist.grab(Config, heist, "t", "v", victim, "i1", 0, 0)
		local function deliver(distance, now)
			return Heist.deliver(Config, heist, inventory, "t", thief, victim, distance, now)
		end
		local _, reason = deliver(31, 5)
		t.expect(reason == "not home yet" and Heist.carried(heist, "v").i1, "still carrying")
		t.expect(deliver(0, 5) == "i1" and thief.inventory.i1.id == "bagelphant")
		t.expect(victim.inventory.i1 == nil and not thief.inventory.i1.equipped)
		t.expect(deliver(0, 5) == nil and inventory:count(thief) == 1, "no second copy")
	end)

	t.test("a steal fails without loss when slow, defended, traded or full", function()
		for _, case in
			{
				{ "slow", 21 },
				{
					"defended",
					5,
					function(heist)
						t.expect(
							not Heist.defend(Config, heist, "u", "t", 0)
								and Heist.defend(Config, heist, "v", "t", 8)
						)
					end,
				},
				{
					"died",
					5,
					function(heist)
						Heist.drop(heist, "t")
					end,
				},
				{
					"victim left",
					5,
					function(heist)
						Heist.forget(heist, "v")
					end,
				},
				{
					"traded away",
					5,
					function(_, victim)
						inventory:remove(victim, "i1")
					end,
				},
				{
					"storage full",
					5,
					function(_, _, thief)
						inventory:add(thief, "toastronaut")
						inventory:add(thief, "toastronaut")
					end,
				},
			}
		do
			local heist, victim, thief = setup()
			Heist.grab(Config, heist, "t", "v", victim, "i1", 0, 0)
			if case[3] then
				case[3](heist, victim, thief)
			end
			local before = inventory:count(thief)
			local uid = Heist.deliver(Config, heist, inventory, "t", thief, victim, 0, case[2])
			t.expect(uid == nil and inventory:count(thief) == before, case[1])
			t.expect(next(Heist.carried(heist, "v")) == nil, `{case[1]}: steal is over`)
			t.expect(case[1] == "traded away" or victim.inventory.i1, `{case[1]}: owner keeps it`)
		end
	end)

	t.test("tagging only works on your own thief, in reach", function()
		local heist, victim = setup()
		Heist.grab(Config, heist, "t", "v", victim, "i1", 0, 0)
		t.expect(not Heist.defend(Config, heist, "v", "t", 9), "out of reach")
		t.expect(not Heist.defend(Config, heist, "u", "t", 0), "not your character")
		t.expect(not Heist.defend(Config, heist, "v", "v", 0), "nobody to tag")
		t.expect(Heist.carried(heist, "v").i1, "still being carried")
		t.expect(Heist.defend(Config, heist, "v", "t", 8) and not Heist.carried(heist, "v").i1)
	end)

	-- The thief steals i1, then the victim places a fresh character (`uid`) for the next try.
	local function robbed(shield: any?): (any, any, string)
		local heist, victim, thief = setup(shield)
		Heist.grab(Config, heist, "t", "v", victim, "i1", 0, 0)
		assert(Heist.deliver(Config, heist, inventory, "t", thief, victim, 0, 5), "delivered")
		local uid = inventory:add(victim, "wobblesock") :: string
		inventory:setEquipped(victim, uid, true)
		return heist, victim, uid
	end

	t.test("a robbed base is shielded for social.stealShield seconds", function()
		local seconds = Config.social.stealShield
		t.expect(not Heist.shielded(setup(StealShield.new({ seconds = seconds })), "v", 0))
		local heist, victim, uid = robbed(StealShield.new({ seconds = seconds }))
		local last = 5 + seconds - 1
		local _, reason = Heist.grab(Config, heist, "u", "v", victim, uid, 0, last)
		t.expect(reason == "base shielded" and Heist.shielded(heist, "v", last), reason)
		t.expect(Heist.grab(Config, heist, "u", "v", victim, uid, 0, last + 1), "shield ran down")
		Heist.forget(heist, "v")
		t.expect(not Heist.shielded(heist, "v", 6), "leaving clears the shield")
	end)

	t.test("without social.stealShield a robbed base can be robbed again", function()
		local heist, victim, uid = robbed(nil)
		t.expect(Heist.grab(Config, heist, "u", "v", victim, uid, 0, 6))
	end)
end
