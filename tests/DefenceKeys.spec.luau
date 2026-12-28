-- DefenceSync's breeze rows cross the wire keyed by UserId (#1611): a RemoteEvent would turn
-- Player keys into "<Instance> (Name)" strings, and the client could never find its own row.
local DefenceKeys = require("../templates/simulator/src/shared/DefenceKeys")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local ana, bo = { Name = "ana", UserId = 11 }, { Name = "bo", UserId = 22 }

return function(t)
	t.test("the run's state keys breeze by UserId string, never by Player", function()
		local api = DefenceRun.new({})
		api.join(ana)
		api.join(bo)
		local rows = api.state().breeze
		t.expect(rows["11"] ~= nil and rows["22"] ~= nil, "one row per player, by UserId")
		for key in rows do
			t.expect(type(key) == "string", "every key is a string")
		end
	end)

	t.test("decode keeps only this client's row, keyed by its Player", function()
		local state = { phase = "wave", wave = 3, breeze = { ["11"] = 120, ["22"] = 40 } }
		local mine = DefenceKeys.decode(state, ana)
		t.expect(mine.breeze[ana] == 120 and mine.breeze[bo] == nil, "ana's row only")
		t.expect(mine.wave == 3 and state.breeze["11"] == 120, "other fields kept, wire untouched")
		t.expect(
			next(DefenceKeys.decode(state, { UserId = 99 }).breeze) == nil,
			"not joined: empty"
		)
		t.expect(DefenceKeys.decode(nil, ana) == nil, "nil passes through")
	end)
end
