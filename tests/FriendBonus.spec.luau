local FriendBonus = require("../packages/framework/src/FriendBonus")
local Multipliers = require("../packages/framework/src/Multipliers")

-- "a" is friends with b, c and d; b and c are not friends with each other.
local PAIRS = { ab = true, ac = true, ad = true }

local function setup()
	local lookups = 0
	local bonus = FriendBonus.new({
		perFriend = 0.1,
		maxFriends = 2,
		isFriends = function(x, y)
			lookups += 1
			return PAIRS[x .. y] or PAIRS[y .. x] or false
		end,
	})
	return bonus, function()
		return lookups
	end
end

return function(t)
	t.test("bonus per friend in the server, capped at maxFriends", function()
		local bonus = setup()
		bonus.join("a", {})
		t.expect(bonus.bonus("a") == 0, "alone: no bonus")
		bonus.join("b", { "a" })
		t.expect(
			math.abs(bonus.bonus("a") - 0.1) < 1e-9 and math.abs(bonus.bonus("b") - 0.1) < 1e-9
		)
		bonus.join("c", { "a", "b" })
		t.expect(bonus.count("c") == 1, "c is only friends with a")
		t.expect(math.abs(bonus.bonus("b") - 0.1) < 1e-9, "a non-friend join leaves b alone")
		bonus.join("d", { "a", "b", "c" })
		t.expect(bonus.count("a") == 3, "three friends present")
		t.expect(math.abs(bonus.bonus("a") - 0.2) < 1e-9, "bonus stops stacking at maxFriends")
		local total = Multipliers.total({ pass = { 1 }, friend = { bonus.bonus("a") } })
		t.expect(math.abs(total - 2.4) < 1e-9, "friend source multiplies with the rest")
	end)

	t.test("leaving drops the bonus both ways; lookups run once per pair", function()
		local bonus, lookups = setup()
		bonus.join("a", {})
		bonus.join("b", { "a" })
		bonus.join("c", { "a", "b" })
		t.expect(lookups() == 3, "one lookup per pair on join")
		for _ = 1, 10 do
			bonus.bonus("a")
		end
		t.expect(lookups() == 3, "bonus reads the cache")
		bonus.leave("b")
		t.expect(bonus.count("a") == 1 and bonus.count("b") == 0 and bonus.bonus("b") == 0)
		bonus.join("x", { "ghost" })
		t.expect(bonus.count("x") == 0, "players that never joined are ignored")
	end)

	t.test("a player gone before the deferred join ran counts for nobody", function()
		local bonus = setup()
		bonus.join("b", {})
		-- Social spawns the join lookups: PlayerRemoving can land first.
		bonus.leave("a")
		bonus.join("a", { "b" })
		t.expect(bonus.count("b") == 0 and bonus.bonus("b") == 0, "no ghost friend")
		t.expect(bonus.count("a") == 0, "no resurrected entry")
	end)

	t.test("a player leaving during the yielding lookup is skipped", function()
		local bonus
		bonus = FriendBonus.new({
			perFriend = 0.1,
			maxFriends = 2,
			isFriends = function(_, other)
				bonus.leave(other)
				return true
			end,
		})
		bonus.join("a", {})
		bonus.join("b", { "a" })
		t.expect(bonus.count("b") == 0 and bonus.count("a") == 0)
	end)

	t.test("negative bonuses are rejected", function()
		t.expect(not pcall(FriendBonus.new, { perFriend = -1, maxFriends = 1, isFriends = print }))
	end)
end
