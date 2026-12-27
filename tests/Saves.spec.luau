local FakeProfileStore = require("./FakeProfileStore")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")

local schema = SaveSchema.new({
	version = 2,
	defaults = { coins = 0 },
	migrations = {
		[1] = function(data)
			data.coins, data.money = data.money, nil
			return data
		end,
	},
})

local function player(id)
	return {
		UserId = id,
		Parent = "Players",
		Kick = function(self, message)
			self.kicked, self.Parent = message, nil
		end,
	}
end

-- `waiting` runs once inside awaitSaved's first wait, to stage what happens meanwhile.
local function server(saved, sessions, withSchema, waiting)
	local fake = FakeProfileStore(saved, sessions)
	local options = { profileStore = fake, storeName = "Players", schema = withSchema or schema }
	options.wait = function(seconds)
		local run = waiting
		waiting = nil
		if run then
			run()
		end
		return seconds
	end
	options.warn = function() end
	return Saves.new(options), fake
end

return function(t)
	t.test("load, change, release, reload elsewhere", function()
		local saved, sessions = {}, {}
		local a, b, alice = server(saved, sessions), server(saved, sessions), player(1)
		local data = a.load(alice)
		t.expect(data and data.coins == 0 and data._version == 2, "fresh defaults")
		data.coins = 40
		a.release(alice)
		t.expect(a.get(alice) == nil and alice.kicked == nil and sessions.Player_1 == nil)
		t.expect(b.load(alice).coins == 40, "saved on release")
	end)

	t.test("session lock conflict: the old server kicks, the new one gets saved data", function()
		local saved, sessions = {}, {}
		local a, b = server(saved, sessions), server(saved, sessions)
		local onA, onB = player(3), player(3)
		a.load(onA).coins = 7
		t.expect(b.load(onB).coins == 7, "new server sees data saved at steal")
		t.expect(onA.kicked ~= nil and a.get(onA) == nil, "old server kicked its copy")
		t.expect(onB.kicked == nil and b.get(onB) ~= nil)
	end)

	t.test("failed or cancelled loads keep no session", function()
		local saved, sessions = {}, {}
		local a, fake = server(saved, sessions)
		local bob = player(4)
		fake.failNext = true
		t.expect(a.load(bob) == nil and bob.kicked ~= nil, "kicked on failure")
		local gone = player(5)
		gone.Parent = nil
		t.expect(a.load(gone) == nil and sessions.Player_5 == nil, "left during load")
	end)

	t.test("refuses saves from a newer version without overwriting them", function()
		local saved = { Player_6 = { _version = 9, coins = 1, future = true } }
		local carol = player(6)
		t.expect(server(saved, {}).load(carol) == nil and carol.kicked ~= nil)
		t.expect(saved.Player_6.future == true and saved.Player_6._version == 9)
	end)

	t.test("keys come from the UserId alone (right-to-erasure)", function()
		t.expect(Saves.key(123) == "Player_123")
	end)

	t.test("a migration that throws keeps the stored save untouched and holds no lock", function()
		local broken = SaveSchema.new({
			version = 2,
			defaults = { coins = 0 },
			migrations = {
				[1] = function(data)
					data.money = nil -- mutates, then fails halfway
					error("bad migration")
				end,
			},
		})
		local saved, sessions = { Player_7 = { money = 99 } }, {}
		local dave = player(7)
		t.expect(server(saved, sessions, broken).load(dave) == nil and dave.kicked ~= nil)
		t.expect(saved.Player_7.money == 99 and saved.Player_7._version == nil, "raw save kept")
		t.expect(sessions.Player_7 == nil, "lock released")
	end)

	t.test("shutdown ends sessions without blaming another server", function()
		local saved, sessions = {}, {}
		local a, fake = server(saved, sessions)
		local erin = player(8)
		a.load(erin).coins = 12
		fake.IsClosing = true
		sessions.Player_8:EndSession() -- ProfileStore's BindToClose
		t.expect(erin.kicked == nil and a.get(erin) == nil, "no kick, no more grants")
		t.expect(saved.Player_8.coins == 12, "saved at shutdown")
	end)

	t.test(
		"teleport race: the hub's late writes never reach the save the dune place holds",
		function()
			local saved, sessions = {}, {}
			local hub, dune = server(saved, sessions), server(saved, sessions)
			local onHub, onDune = player(9), player(9)
			hub.load(onHub).coins = 30
			local data = dune.load(onDune) -- arrives before the hub released
			t.expect(data.coins == 30, "the dune place gets the hub's progress")
			t.expect(hub.get(onHub) == nil, "the hub can no longer grant into its old copy")
			t.expect(not hub.awaitSaved(onHub, function()
				return true
			end), "nor confirm a save it no longer owns")
			data.coins = 31
			hub.release(onHub) -- the hub's PlayerRemoving lands late
			dune.release(onDune)
			t.expect(saved.Player_9.coins == 31, "the dune place's save wins")
		end
	)

	t.test(
		"double join: leaving mid-load and rejoining the same server keeps one session",
		function()
			local saved, sessions = { Player_10 = { _version = 2, coins = 5 } }, {}
			local a, fake = server(saved, sessions)
			local first, second = player(10), player(10)
			local rejoined
			fake.during = function()
				fake.during = nil
				first.Parent = nil -- left while the first load was waiting
				a.release(first)
				rejoined = a.load(second)
			end
			t.expect(a.load(first) == nil and a.get(first) == nil, "the stale join holds nothing")
			t.expect(rejoined and rejoined.coins == 5 and a.get(second) == rejoined)
			t.expect(second.kicked == nil and sessions.Player_10 ~= nil)
			rejoined.coins = 6
			a.release(second)
			t.expect(saved.Player_10.coins == 6 and sessions.Player_10 == nil)
		end
	)

	t.test("awaitSaved fails when another server takes the session mid-wait", function()
		local saved, sessions = {}, {}
		local dune = server(saved, sessions)
		local onHub, onDune = player(11), player(11)
		local hub = server(saved, sessions, nil, function()
			local old = sessions.Player_11
			dune.load(onDune)
			old.LastSavedData = { coins = 99 } -- ProfileStore: the new owner's save
		end)
		hub.load(onHub)
		t.expect(not hub.awaitSaved(onHub, function(last)
			return last.coins == 99
		end, 5), "a save this server no longer owns confirms nothing")
	end)

	t.test("awaitSaved succeeds when the player leaves and the final save has it", function()
		local saved, sessions = {}, {}
		local frank = player(12)
		local a
		a = server(saved, sessions, nil, function()
			a.release(frank)
		end)
		a.load(frank).coins = 3
		t.expect(a.awaitSaved(frank, function(last)
			return last.coins == 3
		end, 5))
	end)
end
