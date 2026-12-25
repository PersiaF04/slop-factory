local LiveEvents = require("../packages/framework/src/LiveEvents")
local RemoteConfig = require("../packages/framework/src/RemoteConfig")

local defaults = { eggPrice = 100, events = {} }
local function validate(values)
	return LiveEvents.validate(values.events)
end

local function withRemote(remote)
	local fetch = function()
		if remote.down then
			error("DataStore request failed")
		end
		return remote.value
	end
	return RemoteConfig.new({ defaults = defaults, fetch = fetch, validate = validate })
end

local FakeStore = {}
function FakeStore:GetAsync(key)
	return self[key], { Version = "1" }
end

return function(t)
	t.test("remote values overlay the defaults", function()
		local config = withRemote({ value = { eggPrice = 80 } })
		t.expect(config:refresh() and config.source == "remote")
		t.expect(config:get("eggPrice") == 80 and #config:get("events") == 0)
	end)

	t.test("an unreachable store falls back to the defaults", function()
		local config = withRemote({ down = true })
		local ok, reason = config:refresh()
		t.expect(not ok and string.find(reason, "unreachable", 1, true), reason)
		t.expect(config:get("eggPrice") == 100 and config.source == "defaults")
	end)

	t.test("a failed refresh keeps the last good values", function()
		local remote = { value = { eggPrice = 80 } }
		local config = withRemote(remote)
		config:refresh()
		remote.down = true
		t.expect(not config:refresh() and config:get("eggPrice") == 80)
		remote.down, remote.value = false, nil
		t.expect(
			not config:refresh() and config:get("eggPrice") == 80,
			"a missing entry keeps them too"
		)
	end)

	t.test("invalid schedules are rejected whole", function()
		local bad = { eggPrice = 1, events = { { id = "x", startsAt = 10, endsAt = 5 } } }
		local config = withRemote({ value = bad })
		local ok, reason = config:refresh()
		t.expect(not ok and string.find(reason, "endsAt", 1, true), reason)
		t.expect(config:get("eggPrice") == 100, "no partial apply")
	end)

	t.test("unknown keys and wrongly typed values are ignored", function()
		local config = withRemote({ value = { eggPrice = "free", admin = true } })
		t.expect(config:refresh() and config:get("eggPrice") == 100)
		t.expect(not pcall(config.get, config, "admin"))
	end)

	t.test("reads a DataStore entry", function()
		local store = setmetatable({ live = { eggPrice = 70 } }, { __index = FakeStore })
		local config = RemoteConfig.new({
			defaults = defaults,
			fetch = RemoteConfig.fromDataStore(store, "live"),
		})
		t.expect(config:refresh() and config:get("eggPrice") == 70)
	end)
end
