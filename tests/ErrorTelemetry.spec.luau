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

local function start(players: any)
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
	})
	return onError, logged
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

	t.test("a client reports its own errors against LocalPlayer", function()
		local me = { UserId = 42 }
		local onError, logged = start({
			LocalPlayer = me,
			GetPlayers = function()
				return { me, { UserId = 7 } }
			end,
		})
		onError("Client.Hud:5: nil gui", "Client.Hud:5\n")
		t.expect(#logged == 1 and logged[1].player == me, "logged against LocalPlayer")
		t.expect(logged[1].name == "ScriptError" and logged[1].custom.F3 == "9")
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
