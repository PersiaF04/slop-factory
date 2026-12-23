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

local function server(saved, sessions)
	local fake = FakeProfileStore(saved, sessions)
	return Saves.new({ profileStore = fake, storeName = "Players", schema = schema }), fake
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
end
