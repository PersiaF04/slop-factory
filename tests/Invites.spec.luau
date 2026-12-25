local Economy = require("../packages/framework/src/Economy")
local Invites = require("../packages/framework/src/Invites")

local function setup()
	local economy = Economy.new({ "Coins" })
	local online = { [1] = { player = "host", data = {} } }
	local invites = Invites.new({
		economy = economy,
		currency = "Coins",
		inviteeReward = 100,
		inviterReward = 50,
		maxInviterRewards = 2,
		findPlayer = function(userId)
			local entry = online[userId]
			if entry then
				return entry.player, entry.data
			end
			return nil, nil
		end,
	})
	local function coins(data)
		return economy:balance(data, "Coins")
	end
	return invites, online, coins
end

return function(t)
	t.test("first join from an invite pays both players exactly once", function()
		local invites, online, coins = setup()
		local data = {}
		t.expect(invites.onJoin("guest", 2, data, 1), "invited first join pays")
		t.expect(coins(data) == 100 and coins(online[1].data) == 50)
		t.expect(not invites.onJoin("guest", 2, data, 1), "rejoining pays nothing")
		t.expect(coins(data) == 100 and coins(online[1].data) == 50, "no double reward")
	end)

	t.test("only the first join counts and bad referrers pay nothing", function()
		local invites, online, coins = setup()
		local plain = {}
		t.expect(not invites.onJoin("solo", 3, plain, nil), "no referrer")
		t.expect(
			not invites.onJoin("solo", 3, plain, 1),
			"an invite after the first join is too late"
		)
		local selfInvite = {}
		t.expect(
			not invites.onJoin("me", 1, selfInvite, 1) and coins(selfInvite) == 0,
			"self-invite"
		)
		t.expect(not invites.onJoin("odd", 4, {}, -5) and coins(online[1].data) == 0, "bad id")
	end)

	t.test("an inviter who left still gives the invitee their reward", function()
		local invites, _, coins = setup()
		local data = {}
		t.expect(invites.onJoin("guest", 5, data, 99) and coins(data) == 100)
		t.expect(data.invite.by == 99)
	end)

	t.test("inviter rewards stop at the cap", function()
		local invites, online, coins = setup()
		for userId = 10, 13 do
			invites.onJoin(`alt{userId}`, userId, {}, 1)
		end
		t.expect(coins(online[1].data) == 100 and online[1].data.invitesRewarded == 2)
	end)
end
