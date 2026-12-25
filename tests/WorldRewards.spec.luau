-- World rewards (#777): a SecretChest pays its delta once per save and the last chest
-- awards "explorer"; a Lookout awards "lookout".
local Behaviours = require("../packages/framework/src/world/Behaviours")

local function part(attrs: { [string]: any })
	attrs.GetAttribute = function(_, name)
		return attrs[name]
	end
	attrs.SetAttribute = function(_, name, value)
		attrs[name] = value
	end
	return attrs
end

-- A rig with a save table, recording fakes, and a tagged-part list per tag.
local function rig(tagged: { [string]: { any } })
	local log = {}
	local b = Behaviours.start({
		tags = {
			getTagged = function(tag)
				return tagged[tag] or {}
			end,
		},
		players = {},
		data = function()
			return log.data
		end,
		economy = {
			apply = function(_, _, _, delta)
				table.insert(log, delta)
			end,
		},
		badges = {
			award = function(_, _, badge)
				table.insert(log, badge)
			end,
		},
		chestDelta = function()
			return { Coins = 25 }
		end,
		toast = function(_, text)
			table.insert(log, text)
		end,
		now = os.clock,
		delay = function() end,
	})
	return b, log
end

return function(t)
	t.test("a SecretChest pays once per save and awards explorer on the last", function()
		local chests = { part({ id = "a" }), part({ id = "b" }) }
		local b, log = rig({ SecretChest = chests })
		log.data = {}
		local who = {}
		t.expect(b.open(who, chests[1]), "first chest pays")
		t.expect(not b.open(who, chests[1]), "same chest does not pay twice")
		t.expect(#log == 2, "no second delta")
		t.expect(log.data.chests.a == true, "chest recorded on the save")
		t.expect(b.open(who, chests[2]), "second chest pays")
		t.expect(log[3].Coins == 25, "chest delta applied")
		t.expect(log[#log] == "explorer", "every chest opened awards explorer")
	end)

	t.test("a Lookout awards its badge with data and badges wired", function()
		local b, log = rig({})
		log.data = {}
		b.reach({})
		t.expect(log[#log] == "lookout", "lookout badge awarded")
	end)
end
