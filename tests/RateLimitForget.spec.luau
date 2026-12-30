-- Guarded-remote limiters forget leaving players (findings on #2107): a join -> call ->
-- leave cycle must return each Remote.guard bucket table to empty, not grow for the
-- server's lifetime. Specs inject a fake Players service and a real RateLimit so `size`
-- asserts the real bucket count.
local fs = require("@lune/fs")
local Accessibility = require("../packages/framework/src/Accessibility")
local Leaderboards = require("../packages/framework/src/Leaderboards")
local RateLimit = require("../packages/framework/src/RateLimit")
local Remote = require("../packages/framework/src/Remote")

local function fakePlayers()
	local signal = { fns = {} }
	function signal:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() end }
	end
	function signal:Fire(player)
		for _, fn in self.fns do
			fn(player)
		end
	end
	return { PlayerRemoving = signal }
end

-- A RemoteEvent fake: Connect captures the guarded handler, FireClient is a sink.
local function fakeRemote()
	local remote = { OnServerEvent = {} }
	function remote.OnServerEvent:Connect(fn)
		self.fn = fn
	end
	function remote:FireClient() end
	return remote
end

-- join -> guarded call -> leave, N times; returns the players still bucketed mid-cycle.
local function cycles(players, call)
	for id = 1, 40 do
		local player = { UserId = id }
		call(player)
		players.PlayerRemoving:Fire(player)
	end
end

return function(t)
	t.test("Remote.forgetOnLeave frees each leaving player's bucket", function()
		local players, limiter = fakePlayers(), RateLimit.new(5, 1)
		Remote.forgetOnLeave(limiter, players)
		cycles(players, function(player)
			limiter:allow(player.UserId)
		end)
		t.expect(limiter:size() == 0, "buckets back to zero")
		for id = 1, 40 do
			limiter:allow(id)
		end
		t.expect(limiter:size() == 40, "buckets really do accumulate without a leave")
	end)

	t.test("Accessibility.serve: SetAccessibility buckets empty on leave", function()
		local players, limiter = fakePlayers(), RateLimit.new(5, 1)
		local data, events = { settings = Accessibility.defaults() }, {}
		Accessibility.serve({
			get = function()
				return data
			end,
		}, function(name)
			local remote = fakeRemote()
			events[name] = remote
			return remote
		end, nil, { players = players, limiter = limiter })
		local set = events.SetAccessibility.OnServerEvent.fn
		cycles(players, function(player)
			set(player, "textScale", 1.5)
		end)
		t.expect(limiter:size() == 0, "every leaver's bucket freed")
		t.expect(data.settings.textScale == 1.5, "valid calls still store")
	end)

	t.test("Leaderboards.serve: LeaderboardRequest buckets empty on leave", function()
		local players, limiter = fakePlayers(), RateLimit.new(4, 0.5)
		local remotes = { LeaderboardRequest = fakeRemote(), LeaderboardSync = fakeRemote() }
		Leaderboards.serve(remotes, {}, { players = players, limiter = limiter })
		local request = remotes.LeaderboardRequest.OnServerEvent.fn
		cycles(players, function(player)
			request(player, "top", 1)
		end)
		t.expect(limiter:size() == 0, "every leaver's bucket freed")
	end)

	-- LiveOps.start needs Instances (Lune has none), so its wiring is checked on the
	-- source like LiveOpsWired.spec does; the mechanism itself is covered above.
	t.test("LiveOps.start wires the claim limiter to PlayerRemoving", function()
		local source = fs.readFile("packages/framework/src/LiveOps.luau")
		t.expect(
			source:find("Remote.forgetOnLeave(limiter, options.players)", 1, true) ~= nil,
			"claim bucket forgotten on leave"
		)
	end)
end
