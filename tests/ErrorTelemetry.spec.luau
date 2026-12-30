-- Error telemetry (#1756): ScriptContext.Error reports reach AnalyticsService from the
-- server AND each client, deduped by message+line, rate-limited, capped per session.
local fs = require("@lune/fs")
local Errors = require("../packages/framework/src/Errors")

local function setup(options: any?)
	local events, now = {}, 0
	local errors = Errors.new({
		send = function(event)
			table.insert(events, event)
		end,
		clock = function()
			return now
		end,
		version = "1",
		place = 1,
		window = 60,
		perWindow = 3,
		perSession = options and options.perSession,
	})
	return errors, events, function(t: number)
		now = t
	end
end

local function start(players: any, remote: any?)
	local onError, logged = nil, {}
	Errors.start({
		scriptContext = {
			Error = {
				Connect = function(_, fn)
					onError = fn
				end,
			},
		},
		analytics = {
			LogCustomEvent = function(_, player, name, value, custom)
				table.insert(
					logged,
					{ player = player, name = name, value = value, custom = custom }
				)
			end,
		},
		players = players,
		fieldKeys = { "F1", "F2", "F3" },
		clock = function()
			return 0
		end,
		version = "7",
		place = 9,
		remote = remote and function()
			return remote
		end,
	})
	return onError, logged
end

-- An ErrorReport RemoteEvent fake: FireServer records, OnServerEvent captures the guard.
local function fakeRemote()
	local remote = { fired = {}, OnServerEvent = {} }
	function remote:FireServer(...)
		table.insert(self.fired, table.pack(...))
	end
	function remote.OnServerEvent:Connect(fn)
		remote.fn = fn
	end
	return remote
end

local function fakeServerPlayers(list: { any })
	local leaving = {}
	return leaving,
		{
			GetPlayers = function()
				return list
			end,
			PlayerRemoving = {
				Connect = function(_, fn)
					table.insert(leaving, fn)
				end,
			},
		}
end

return function(t)
	t.test("the same message and stack line dedupes; a new line or message passes", function()
		local errors, events = setup()
		for _ = 1, 4 do
			errors.report("Script:3: boom", "Script:3 run\nmore")
		end
		errors.report("Script:3: boom", "Script:4 run\nmore") -- same line, other stack frame
		errors.report("Script:9: boom", "Script:3 run\nmore") -- another message
		t.expect(#events == 3, `dedupe sent {#events}, expected 3`)
	end)

	t.test("the flood is rate-limited: only perWindow distinct errors get through", function()
		local errors, events, at = setup()
		for i = 1, 20 do
			errors.report(`Script:{i}: boom`)
		end
		t.expect(#events == 3)
		at(61)
		errors.flush()
		t.expect(#events == 4 and events[4].name == "ErrorsSuppressed" and events[4].value == 17)
	end)

	t.test("the session cap holds across windows", function()
		local errors, events, at = setup({ perSession = 5 })
		for i = 1, 4 do
			errors.report(`Script:{i}: boom`)
		end
		at(61) -- a new window: perWindow resets, perSession does not
		for i = 5, 10 do
			errors.report(`Script:{i}: boom`)
		end
		local sent = 0
		for _, event in events do
			sent += if event.name == "ScriptError" then 1 else 0
		end
		t.expect(sent == 5, `session cap sent {sent}, expected 5`)
		errors.flush()
		t.expect(
			events[#events].name == "ErrorsSuppressed" and events[#events].value == 4,
			"the held four close out in a summary"
		)
	end)

	t.test("a client forwards its reports to the server, never AnalyticsService", function()
		local me, remote = { UserId = 42 }, fakeRemote()
		local onError, logged = start({ LocalPlayer = me }, remote)
		onError("Client.Hud:5: nil gui", "Client.Hud:5\n")
		onError("Client.Hud:5: nil gui", "Client.Hud:5\n") -- deduped on the client first
		onError(`Client.Hud:6: {string.rep("é", 400)}`, "") -- 800 bytes of two-byte chars
		t.expect(#logged == 0, "LogCustomEvent is server-only")
		t.expect(#remote.fired == 2, `forwarded {#remote.fired}, expected 2`)
		local first, long = remote.fired[1], remote.fired[2][3]
		t.expect(first[1] == "ScriptError" and first[2] == 1)
		t.expect(first[3] == "Client.Hud:5: nil gui @ Client.Hud:5", `signature {first[3]}`)
		t.expect(#long <= 300 and utf8.len(long) ~= nil, "clipped on a character boundary")
		local quiet = start({ LocalPlayer = me }) -- the remote has not replicated yet
		t.expect(pcall(quiet, "Client.Hud:7: early", ""), "no remote yet: dropped, not thrown")
	end)

	t.test("the server logs forwarded reports against the sender, guarded and deduped", function()
		local a, b, remote = { UserId = 1 }, { UserId = 2 }, fakeRemote()
		local leaving, players = fakeServerPlayers({ a, b })
		local _, logged = start(players, remote)
		t.expect(#leaving == 1, "the limiter forgets leaving players")
		remote.fn(b, "ScriptError", 1, "Client.Hud:5: nil gui")
		remote.fn(b, "ScriptError", 1, "Client.Hud:5: nil gui") -- a replay in the window
		remote.fn(a, "ScriptError", 1, "Client.Hud:5: nil gui") -- another player counts
		remote.fn(b, "Sneaky", 1, "x") -- not an error event
		remote.fn(b, "ScriptError", 1, string.rep("x", 301)) -- over the schema
		remote.fn(b, "ScriptError", 1, "x", "extra") -- extra argument
		t.expect(#logged == 2, `logged {#logged}, expected 2`)
		t.expect(logged[1].player == b and logged[1].name == "ScriptError")
		t.expect(logged[1].custom.F1 == "Client.Hud:5: nil gui" and logged[1].custom.F2 == "7")
		t.expect(logged[2].player == a and logged[2].custom.F3 == "9")
		for i = 1, 40 do
			remote.fn(a, "ScriptError", 1, `flood {i}`)
		end
		t.expect(#logged < 20, `the bucket caps a flooding client ({#logged} logged)`)
	end)

	t.test("a server with no LocalPlayer still reports against the first player", function()
		local first = { UserId = 1 }
		local onError, logged = start({
			GetPlayers = function()
				return { first }
			end,
		})
		onError("Server.Shop:9: boom", "")
		t.expect(#logged == 1 and logged[1].player == first)
	end)

	t.test("every template server and client starts live error reporting", function()
		local servers, clients = 0, 0
		for _, name in fs.readDir("templates") do
			local server = `templates/{name}/src/server/init.server.luau`
			local client = `templates/{name}/src/client/init.client.luau`
			if fs.isFile(server) then
				servers += 1
				t.expect(
					string.find(fs.readFile(server), "Errors).startLive()", 1, true) ~= nil,
					`{name} server must call require(Framework.Errors).startLive()`
				)
			end
			if fs.isFile(client) then
				clients += 1
				t.expect(
					string.find(fs.readFile(client), "Errors).startLive()", 1, true) ~= nil,
					`{name} client must call require(Framework.Errors).startLive()`
				)
			end
		end
		t.expect(servers > 0 and clients > 0, "found template entry points")
	end)
end
