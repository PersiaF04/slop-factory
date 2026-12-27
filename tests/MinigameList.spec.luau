-- The Minigames panel's list (#1562): only what the Config runs, in one order, each open now or
-- opening in m:ss on the shared clocks; the event raid and dune place drop out once over.
local List = require("../templates/simulator/src/shared/MinigameList")
local KR = require("../games/kite-rush/Config")

local START, LIVE = KR.event.starts, { placeId = KR.publish.livePlaceId }

local function chip(id: string, now: number, state: any?): string?
	local entry = List.find(KR, id, now, state or LIVE)
	return entry and entry.chip
end

return function(t)
	t.test("Kite Rush lists every minigame it runs, other places last", function()
		local out = {}
		for _, entry in List.list(KR, START + 7300, LIVE) do
			table.insert(out, entry.id)
			t.expect(entry.pitch ~= "" and entry.where ~= "", entry.id)
			t.expect((entry.go == "place") == (entry.id == "dune" or entry.id == "afk"), entry.id)
		end
		local want = "dive,rings,tangle,rush,race,pinata,gust,obby,defence,raid,hurricane,dune,afk"
		t.expect(table.concat(out, ",") == want, table.concat(out, ","))
		t.expect((List.find(KR, "dive", 0) :: any).name == KR.dive.name, "dive's spec name")
		t.expect((List.find(KR, "hurricane", 0) :: any).name == KR.hurricane.name, "storm name")
	end)

	t.test("a Config without a minigame never lists it; unknown ids find nothing", function()
		local list = List.list({ train = { currency = "Breeze" } }, 0)
		t.expect(#list == 1 and list[1].id == "rush", tostring(#list))
		t.expect(List.find(KR, "nope", 0) == nil and List.find(KR, 7, 0) == nil, "bad id")
	end)

	t.test("the shared clocks say open now or opens in m:ss", function()
		local now = START + 7300
		t.expect(chip("rings", now) == "Opens in 0:20", chip("rings", now))
		t.expect(
			chip("rush", now) == List.TEXT.open and chip("dive", now) == List.TEXT.open,
			"open"
		)
		local race, pinata =
			List.find(KR, "race", now) :: any, List.find(KR, "pinata", START + 30) :: any
		t.expect(not race.open and race.left == 900 - 100 - 20, "race: its lobby opens 20 s early")
		t.expect(pinata.open and pinata.left == 30, "an open round counts to its own close")
		t.expect((List.find(KR, "raid", now, LIVE) :: any).left == 80, "raid closes in 80 s")
		t.expect(chip("raid", START + 7100) == "Opens in 1:40", chip("raid", START + 7100))
		t.expect(chip("raid", START + 7800) == "Opens in 50:00", chip("raid", START + 7800))
	end)

	t.test("the event raid waits for its window and leaves once it ends", function()
		t.expect(chip("raid", START - 3600) == "Opens in 1:00:00", chip("raid", START - 3600))
		t.expect(chip("raid", KR.event.ends + 10) == nil, "no raid after the event")
		t.expect(chip("raid", START - 3600, { placeId = KR.publish.devPlaceId }) ~= nil, "Dev")
	end)

	t.test("the hurricane counts to the server's HurricaneAt, else reads Soon", function()
		local now = START + 7300
		t.expect(chip("hurricane", now, {}) == List.TEXT.soon, "no attribute yet")
		t.expect(chip("hurricane", now, { hurricaneAt = now + 30 }) == "Opens in 0:30", "warn")
		local on = List.find(KR, "hurricane", now, { hurricaneAt = now - 10 }) :: any
		t.expect(on.open and on.left == KR.hurricane.lasts - 10, tostring(on.left))
	end)

	t.test("the dune place opens with its event window", function()
		local dune = KR.events[1]
		t.expect(chip("dune", dune.starts - 90) == "Opens in 1:30", chip("dune", dune.starts - 90))
		t.expect(chip("dune", dune.starts + 60) == List.TEXT.open, "open in its window")
		t.expect(chip("dune", dune.ends + 1) == nil, "gone once over")
	end)
end
