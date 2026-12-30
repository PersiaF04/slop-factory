local fs = require("@lune/fs")
local Economy = require("../packages/framework/src/Economy")
local Social = require("../packages/framework/src/Social")
local Config = require("../games/kite-rush/Config")

-- Fake players: friends by a shared `circle`, join data from an invite link.
local circles: { [number]: string } = {}
local function fake(userId: number, circle: string?, referrer: number?)
	circles[userId] = circle :: string
	return {
		UserId = userId,
		IsFriendsWith = function(_, other: number)
			return circle ~= nil and other ~= userId and circles[other] == circle
		end,
		GetJoinData = function()
			return { ReferredByPlayerId = referrer }
		end,
	}
end

local function setup(online: { any }, onFriends: any?)
	local saves, byId, economy = {}, {}, Economy.new(Config.currencies)
	for _, p in online do
		byId[p.UserId] = p
	end
	local social = Social.new({
		social = Config.social,
		economy = economy,
		players = {
			GetPlayers = function()
				return online
			end,
			GetPlayerByUserId = function(_, id)
				return byId[id]
			end,
		}, -- stylua: ignore
		data = function(p)
			return saves[p]
		end, -- stylua: ignore
		spawn = function(fn, ...)
			fn(...)
		end, -- stylua: ignore
		onFriends = onFriends,
	})
	return social, saves, function(data)
		return economy:balance(data, "Gems")
	end -- stylua: ignore
end

return function(t)
	t.test("kite-rush turns both loops on: invites pay once, friends boost", function()
		local host, guest = fake(1, "kites"), fake(2, "kites", 1)
		local online = { host, guest }
		local social, saves, gems = setup(online)
		saves[host], saves[guest] = {}, {}
		social.join(host, saves[host], true)
		t.expect(social.join(guest, saves[guest], false), "the invited first join pays")
		t.expect(gems(saves[guest]) == 25 and gems(saves[host]) == 25)
		t.expect(not social.join(guest, saves[guest], true), "rejoining pays nothing")
		t.expect(gems(saves[guest]) == 25 and gems(saves[host]) == 25, "exactly once")
		t.expect(math.abs(social.bonus(guest) - 0.1) < 1e-9, "one friend, +10%")
		social.leave(host)
		t.expect(social.bonus(guest) == 0, "the bonus ends when the friend leaves")
	end)

	t.test("the server hears each friend count it pays for, on join and on leave", function()
		local a, b, c = fake(11, "crew"), fake(12, "crew"), fake(13)
		local online, heard = { a, b, c }, {}
		local social, saves = setup(online, function(p, n)
			heard[p] = n
		end)
		saves[a], saves[b], saves[c] = {}, {}, {}
		social.join(a, saves[a], true)
		social.join(b, saves[b], true)
		social.join(c, saves[c], true)
		t.expect(heard[a] == 1 and heard[b] == 1 and heard[c] == 0, "a and b are friends")
		t.expect(social.count(a) == 1, "count matches")
		heard[a] = nil
		social.leave(b)
		t.expect(heard[a] == 0 and heard[b] == 1, "a's friend left; the leaver hears nothing")
	end)

	t.test("a save from before invites gets the migration default, not a reward", function()
		local old = fake(3, nil, 1)
		local social, saves, gems = setup({ fake(1), old })
		saves[old] = { currencies = { Breeze = 500 } }
		t.expect(not social.join(old, saves[old], true) and gems(saves[old]) == 0)
		t.expect(saves[old].invite.by == 0)
	end)

	t.test("no social block, no loops", function()
		local p = fake(4, "kites", 1)
		local social = Social.new({ economy = Economy.new({ "Gems" }), players = {}, data = print })
		local data = {}
		t.expect(not social.join(p, data, false) and data.invite == nil and social.bonus(p) == 0)
	end)

	t.test("wired templates start the social block on their server", function()
		for _, template in { "simulator", "tycoon", "grow", "collector" } do
			-- JoinServer/EconomyServer (#1756): the simulator's join and gain moved.
			local join = `templates/{template}/src/server/JoinServer.luau`
			local eco = `templates/{template}/src/server/EconomyServer.luau`
			local server = fs.readFile(`templates/{template}/src/server/init.server.luau`)
				.. (fs.isFile(join) and fs.readFile(join) or "")
				.. (fs.isFile(eco) and fs.readFile(eco) or "")
			for _, call in
				{ "Social.new%(", "social%.join%(", "social%.leave%(", "social%.bonus%(" }
			do
				t.expect(string.find(server, call) ~= nil, `{template} lacks {call}`)
			end
		end
	end)
end
