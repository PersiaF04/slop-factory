-- FriendParty (#1212): the friends boost chip spells exactly what the server's FriendBonus pays
-- for its "Friends" count, counts party members sharing the server, and only celebrates a
-- counted friend joining.
local fs = require("@lune/fs")
local Config = require("../games/kite-rush/Config")
local FriendBonus = require("../packages/framework/src/FriendBonus")
local FriendParty = require("../templates/simulator/src/shared/FriendParty")
local Icons = require("../templates/simulator/src/shared/Icons")

return function(t)
	local spec = Config.social.friendBonus

	t.test("the chip's % matches the server's bonus at every friend count", function()
		for n = 0, spec.maxFriends + 3 do
			local friends = FriendBonus.new({
				perFriend = spec.perFriend,
				maxFriends = spec.maxFriends,
				isFriends = function()
					return true
				end,
			})
			local me, others = {}, {}
			friends.join(me, {})
			for i = 1, n do
				others[i] = {}
				friends.join(others[i], { me })
			end
			local view = FriendParty.view(spec, friends.count(me))
			t.expect(view.pct == math.floor(friends.bonus(me) * 100 + 0.5), `{n} friends: same %`)
			t.expect(view.count == math.min(n, spec.maxFriends), `{n} friends: counted to the cap`)
			t.expect(view.full == (n >= spec.maxFriends), `{n} friends: full at the cap`)
		end
	end)

	t.test("the chip reads +bonus% counted/cap and survives a missing attribute", function()
		local view = FriendParty.view({ perFriend = 0.1, maxFriends = 3 }, 2)
		t.expect(view.text == "+20% 2/3", view.text)
		for _, bad in { nil, "2", -4, 0 / 0, 2.7 } do
			local v = FriendParty.view(spec, bad)
			t.expect(v.count >= 0 and v.count <= spec.maxFriends, `{bad} stays in range`)
			t.expect(v.count == math.floor(v.count), `{bad} is a whole friend count`)
		end
		t.expect(FriendParty.view(spec, nil).text == FriendParty.view(spec, 0).text, "nil is none")
	end)

	t.test("party size counts only others sharing my non-empty PartyId", function()
		t.expect(FriendParty.partySize("", { "", "" }) == 0, "no party: none, even with others")
		t.expect(FriendParty.partySize(nil, { "a" }) == 0, "an unset PartyId is no party")
		t.expect(FriendParty.partySize("a", { "a", "b", "", "a" }) == 2, "two mates here")
		t.expect(FriendParty.partySize("a", {}) == 0, "alone in the server")
	end)

	t.test("only a counted friend joining or leaving moves the chip", function()
		local cap = spec.maxFriends
		local at = function(n)
			return FriendParty.view(spec, n)
		end
		t.expect(FriendParty.change(nil, at(1)) == nil, "the first read is quiet")
		t.expect(FriendParty.change(at(0), at(1)) == "up", "a friend joined")
		t.expect(FriendParty.change(at(2), at(1)) == "down", "a friend left")
		t.expect(FriendParty.change(at(cap), at(cap + 1)) == nil, "past the cap changes nothing")
	end)

	t.test("the chip's three icons are their own art", function()
		local seen = {}
		for _, name in { "friends", "party", "invite" } do
			local art = Icons.ART[name]
			t.expect(art ~= nil and not seen[art], `{name} is drawn`)
			seen[art] = true
		end
	end)

	t.test("the chip shows the server's count, never one it counted itself", function()
		local chip = fs.readFile("templates/simulator/src/client/ui/FriendsChip.luau")
		t.expect(string.find(chip, 'GetAttributeChangedSignal("Friends")', 1, true) ~= nil)
		t.expect(string.find(chip, "IsFriendsWith", 1, true) == nil, "no client friend count")
		t.expect(string.find(chip, "fx.coins", 1, true) ~= nil, "confetti through FxPool")
	end)

	t.test("the chip's invite and party go through Roblox and clean up", function()
		local chip = fs.readFile("templates/simulator/src/client/ui/FriendsChip.luau")
		for _, call in
			{
				"pcall(o.social.CanSendGameInviteAsync",
				"pcall(o.social.PromptGameInvite",
				"GameInvitePromptClosed",
				'FireServer("open")',
				'FireServer("sent")',
				"PartyId",
				"watching[p]:Disconnect()",
			}
		do
			t.expect(string.find(chip, call, 1, true) ~= nil, `FriendsChip uses {call}`)
		end
	end)

	t.test("the HUD mounts the chip on the server's count and its invite funnel", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(string.find(client, "ui.FriendsChip", 1, true) ~= nil, "init mounts FriendsChip")
		t.expect(string.find(client, "IsFriendsWith", 1, true) == nil, "no client friend count")
		-- ZonesServer (#1756): the invite funnel remote moved with the zone intents.
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
			.. fs.readFile("templates/simulator/src/server/ZonesServer.luau")
		t.expect(string.find(server, 'remote("InvitePrompt"', 1, true) ~= nil, "server takes it")
		t.expect(string.find(server, 'SetAttribute("Friends"', 1, true) ~= nil, "server publishes")
	end)
end
