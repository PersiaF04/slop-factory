-- GroupReward (#1211): ClaimGroupReward pays a member once per save (GroupService past a cached
-- "no"), retries errors and never pays on a guess, rate-limits taps, publishes GroupClaimed.
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local Economy = require("../packages/framework/src/Economy")
local GroupReward = require("../templates/simulator/src/server/GroupReward")
local RateLimit = require("../packages/framework/src/RateLimit")

-- `answers`: IsInGroup's replies in turn ("error" throws); `joined`: GroupService's fresh list.
local function setup(answers: { any }, joined: { any }?)
	local saves, logged, made, waits = {}, {}, {} :: any, 0
	local player = { attrs = {}, calls = 0, UserId = 9 }
	function player.IsInGroup(self, id)
		self.calls += 1
		local answer = answers[math.min(self.calls, #answers)]
		assert(id == 77 and answer ~= "error", "HTTP 500")
		return answer
	end
	function player.SetAttribute(self, key, value)
		self.attrs[key] = value
	end
	local function log(_, a, b, c, _, why)
		table.insert(logged, if why then `{a}:{b}:{c}:{why}` else a)
	end
	local group = GroupReward.mount({
		spec = { currency = "Gems", amount = 25 },
		groupId = 77,
		desk = CodeDesk,
		Instance = {
			new = function(class)
				made.class = class
				return made
			end,
		},
		groups = {
			GetGroupsAsync = function(_, id)
				assert(id == 9 and joined, "HTTP 500")
				return joined
			end,
		},
		data = function(p)
			return saves[p]
		end,
		economy = Economy.new({ "Gems" }),
		analytics = { custom = log, economy = log },
		RateLimit = RateLimit,
		wait = function()
			waits += 1
		end,
	})
	saves[player] = { currencies = { Gems = 0 } }
	return player, saves[player], made.OnServerInvoke, group, logged, function()
		return waits
	end
end

return function(t)
	t.test("a member is paid once, logged, and the card hears it", function()
		local player, data, claim, group, logged = setup({ true })
		group.join(player, data)
		t.expect(player.attrs.GroupClaimed == false, "unpaid on join")
		local reply = claim(player)
		t.expect(reply.ok and reply.kind == "joined" and data.currencies.Gems == 25)
		t.expect(player.attrs.GroupClaimed == true and data.groupClaimed == true)
		t.expect(table.concat(logged, " ") == "Source:Gems:25:GroupReward GroupRewardClaimed")
		local again = claim(player)
		t.expect(again.kind == "claimed" and data.currencies.Gems == 25 and player.calls == 1)
	end)

	t.test("past a cached no, GroupService decides; errors retry and never pay", function()
		local late, lateData, lateClaim = setup({ false }, { { Id = 77 } })
		t.expect(lateClaim(late).ok and lateData.currencies.Gems == 25, "joined this session")
		local player, data, claim, _, logged = setup({ false }, { { Id = 5 } })
		t.expect(claim(player).kind == "notMember" and not data.groupClaimed)
		t.expect(table.find(logged, "GroupRewardNotMember") ~= nil)
		local flaky, flakyData, flakyClaim, _, _, waits = setup({ "error", "error", true })
		t.expect(flakyClaim(flaky).ok and flakyData.currencies.Gems == 25)
		t.expect(flaky.calls == 3 and waits() == 2, "two retries, then the answer")
		local down, downData, downClaim = setup({ false }) -- GroupService errors too
		local busy = downClaim(down).kind == "busy" and down.calls == GroupReward.TRIES
		t.expect(busy and not downData.groupClaimed, "every try failed: no pay")
	end)

	t.test("taps past the rate limit and players without a save get no lookup", function()
		local player, _, claim = setup({ false }, {})
		for _ = 1, GroupReward.ATTEMPTS do
			claim(player)
		end
		t.expect(claim(player).kind == "slow" and player.calls == GroupReward.ATTEMPTS)
		t.expect(claim({ calls = 0 }).kind == "slow")
	end)
end
