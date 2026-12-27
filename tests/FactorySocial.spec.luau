local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Spec = require("../tools/factory/spec")

local SAMPLE = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))

local function parse(social)
	local spec = table.clone(SAMPLE)
	spec.social = social
	local parsed, errors = Spec.parse(serde.encode("yaml", spec), "simulator")
	return parsed, table.concat(errors, "\n")
end

return function(t)
	t.test("any template opts into social loops with a valid block", function()
		local spec, errors = parse({
			friendBonus = { perFriend = 0.1, maxFriends = 4 },
			invites = {
				currency = "Gems",
				inviteeReward = 50,
				inviterReward = 25,
				maxInviterRewards = 20,
			},
			visits = "friends",
			stealShield = 30,
			paidTrading = true,
			groupReward = { currency = "Gems", amount = 25, groupId = 42 },
		})
		t.expect(spec ~= nil and errors == "", errors)
		t.expect(spec.social.friendBonus.maxFriends == 4, "the block reaches Config")
		t.expect(parse(nil) ~= nil, "the block is optional")
		local _, errors2 = Spec.parse("template: social", "social")
		t.expect(errors2[1] == "template: unknown template social", "social is not a template")
	end)

	t.test("bad social fields are named", function()
		local cases = {
			{ { friendBonus = { perFriend = 2, maxFriends = 1 } }, "social.friendBonus.perFriend" },
			{ { visits = "strangers" }, "social.visits" },
			{ { stealShield = -1 }, "social.stealShield" },
			{ { chat = true }, "social.chat" },
			{ "yes", "social: " },
			{
				{
					invites = {
						currency = "Bones",
						inviteeReward = 1,
						inviterReward = 1,
						maxInviterRewards = 1,
					},
				},
				"social.invites.currency: unknown currency Bones",
			},
			{ { groupReward = { currency = "Gems", amount = 0 } }, "social.groupReward.amount" },
			{ { groupReward = { currency = "Bones", amount = 5 } }, "social.groupReward.currency" },
		}
		for _, case in cases do
			local spec, errors = parse(case[1])
			t.expect(spec == nil and string.find(errors, case[2], 1, true) ~= nil, errors)
		end
	end)
end
