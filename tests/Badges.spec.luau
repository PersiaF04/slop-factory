local Badges = require("../packages/framework/src/Badges")

local function fakeService(held: { [number]: boolean })
	local calls = { has = 0, award = 0, fail = false }
	local service = {
		userHasBadge = function(_userId: number, badgeId: number): boolean
			calls.has += 1
			return held[badgeId] == true
		end,
		awardBadge = function(_userId: number, badgeId: number): boolean
			calls.award += 1
			if calls.fail then
				error("BadgeService is down")
			end
			held[badgeId] = true
			return true
		end,
	}
	return service, calls
end

return function(t)
	local player = { UserId = 7 }

	t.test("badge is awarded once and recorded in the save", function()
		local service, calls = fakeService({})
		local badges = Badges.new({ firstRebirth = 101 }, service)
		local data = {}
		t.expect(badges.award(player, data, "firstRebirth"))
		t.expect(badges.award(player, data, "firstRebirth"))
		t.expect(calls.award == 1 and calls.has == 1, "second award makes no Roblox calls")
		t.expect(data.badges.firstRebirth == true)
	end)

	t.test("badge already held on Roblox is recorded without awarding again", function()
		local service, calls = fakeService({ [101] = true })
		local badges = Badges.new({ firstRebirth = 101 }, service)
		local data = {}
		t.expect(badges.award(player, data, "firstRebirth"))
		t.expect(calls.award == 0 and data.badges.firstRebirth == true)
	end)

	t.test("failed award is not recorded and is retried next time", function()
		local service, calls = fakeService({})
		local badges = Badges.new({ firstLegendary = 202 }, service)
		local data = {}
		calls.fail = true
		t.expect(not badges.award(player, data, "firstLegendary"))
		t.expect(data.badges.firstLegendary == nil)
		calls.fail = false
		t.expect(badges.award(player, data, "firstLegendary"))
		t.expect(calls.award == 2 and data.badges.firstLegendary == true)
	end)

	t.test("award while one is in flight does not call Roblox again", function()
		local data = {}
		local badges
		local inner
		local awards = 0
		badges = Badges.new({ firstRebirth = 101 }, {
			userHasBadge = function()
				return false
			end,
			awardBadge = function()
				awards += 1
				inner = badges.award(player, data, "firstRebirth")
				return true
			end,
		})
		t.expect(badges.award(player, data, "firstRebirth"))
		t.expect(inner == false and awards == 1, "re-entrant award was skipped")
	end)

	t.test("unknown badge name is an error", function()
		local service = fakeService({})
		t.expect(not pcall(Badges.new({}, service).award, player, {}, "nope"))
	end)
end
