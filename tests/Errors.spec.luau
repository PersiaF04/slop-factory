local fs = require("@lune/fs")
local Errors = require("../packages/framework/src/Errors")
local RateLimit = require("../packages/framework/src/RateLimit")
local Remote = require("../packages/framework/src/Remote")

local function setup(perWindow: number?)
	local events, now = {}, 0
	local errors = Errors.new({
		send = function(event)
			table.insert(events, event)
		end,
		clock = function()
			return now
		end,
		version = "1.2.0",
		place = 42,
		window = 60,
		perWindow = perWindow,
	})
	return errors, events, function(t: number)
		now = t
	end
end

return function(t)
	t.test("signatures keep the line and drop other numbers", function()
		local a = Errors.signature("Server.Shop:12: no item 4471 for player 99")
		local b = Errors.signature("Server.Shop:12: no item 18 for player 7")
		t.expect(a == b and a == "Server.Shop:12: no item # for player #", a)
		t.expect(a ~= Errors.signature("Server.Shop:13: no item 18 for player 7"), "other line")
		t.expect(
			Errors.signature("boom 3", "Script:4 function x\nmore")
				== "boom # @ Script:4 function x"
		)
	end)

	t.test("repeats are sent once per window and counted in the summary", function()
		local errors, events, at = setup()
		for i = 1, 5 do
			errors.report(`Script:3: bad value {i}`)
		end
		errors.report("Script:9: other")
		t.expect(
			#events == 2
				and events[1].name == "ScriptError"
				and events[2].fields.signature == "Script:9: other"
		)
		at(61)
		errors.report("Script:3: bad value 6")
		t.expect(#events == 4, "summary, then the error again in the new window")
		t.expect(events[3].name == "ErrorsSuppressed" and events[3].value == 4)
		t.expect(events[4].name == "ScriptError")
	end)

	t.test("at most perWindow distinct errors per window", function()
		local errors, events, at = setup(3)
		for i = 1, 10 do
			errors.report(`Script:{i}: boom`)
		end
		t.expect(#events == 3)
		at(120)
		errors.flush()
		t.expect(#events == 4 and events[4].value == 7, "seven held back")
		errors.flush()
		t.expect(#events == 4, "nothing held, no empty summary")
	end)

	t.test("events carry version, place, signature and a short message", function()
		local errors, events = setup()
		errors.report(`Script:1: {string.rep("x", 500)}`, "Script:1\n")
		local event = events[1]
		t.expect(event.value == 1 and event.fields.version == "1.2.0" and event.fields.place == 42)
		t.expect(
			#event.fields.message == 200
				and string.find(event.fields.signature, "@ Script:1", 1, true)
		)
	end)

	t.test("live wiring: ScriptContext and guarded remotes reach AnalyticsService", function()
		local onError, logged, players = nil, {}, {}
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
			players = {
				GetPlayers = function()
					return players
				end,
			},
			fieldKeys = { "F1", "F2", "F3" },
			clock = function()
				return 0
			end,
			version = "7",
			place = 9,
		})
		onError("Script:1: lonely", "")
		t.expect(#logged == 0, "dropped on an empty server")
		players[1] = { UserId = 1 }
		onError("Script:2: boom", "Script:2\n")
		t.expect(
			#logged == 1 and logged[1].name == "ScriptError" and logged[1].player == players[1]
		)
		t.expect(logged[1].custom.F1 == "Script:2: boom @ Script:2" and logged[1].custom.F3 == "9")
		local guarded = Remote.guard({
			checks = {},
			limiter = RateLimit.new(5, 1),
			handler = function()
				error("handler broke")
			end,
		})
		t.expect(pcall(guarded, players[1]), "the error is caught, not thrown")
		t.expect(#logged == 2 and string.find(logged[2].custom.F1, "handler broke", 1, true))
		Remote.onError = nil
	end)

	t.test("every template server starts live error reporting", function()
		local checked = 0
		for _, name in fs.readDir("templates") do
			local path = `templates/{name}/src/server/init.server.luau`
			if fs.isFile(path) then
				checked += 1
				t.expect(
					string.find(fs.readFile(path), "Errors).startLive()", 1, true) ~= nil,
					`{name} server must call require(Framework.Errors).startLive()`
				)
			end
		end
		t.expect(checked > 0, "found template servers")
	end)
end
