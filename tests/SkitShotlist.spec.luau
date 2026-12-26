-- The skit shot-list contract (#982): schema accept/reject cases, cross-field checks
-- (unique actor ids, shots name a real actor), and every games/*/skits/*.yaml validates.
-- The four Kite Rush Shorts each run the hijack arc in 20-30 s of shots.
local fs = require("@lune/fs")
local Shotlist = require("../tools/skit/shotlist")

local function skit(shots: any): any
	return {
		id = "test-skit",
		title = "A test",
		aspect = "9:16",
		actors = { { id = "narrator", voice = "v1" } },
		shots = shots,
	}
end

local SHOT = {
	actor = "narrator",
	line = "In this town...",
	emotion = "deadpan",
	camera = "close",
	duration = 3,
}

return function(t)
	t.test("a minimal shot list validates", function()
		t.expect(#Shotlist.validate(skit({ SHOT })) == 0)
	end)

	t.test("the schema rejects bad shapes", function()
		local noLine = table.clone(SHOT)
		noLine.line = nil
		local errors = table.concat(Shotlist.validate(skit({ noLine })), "\n")
		t.expect(string.find(errors, "line", 1, true) ~= nil, errors)
		local badEmotion = table.clone(SHOT)
		badEmotion.emotion = "furious"
		errors = table.concat(Shotlist.validate(skit({ badEmotion })), "\n")
		t.expect(string.find(errors, "emotion", 1, true) ~= nil, errors)
		local slow = table.clone(SHOT)
		slow.duration = 60
		errors = table.concat(Shotlist.validate(skit({ slow })), "\n")
		t.expect(string.find(errors, "duration", 1, true) ~= nil, errors)
	end)

	t.test("shots must name a listed actor and actors are unique", function()
		local ghost = table.clone(SHOT)
		ghost.actor = "ghost"
		local errors = table.concat(Shotlist.validate(skit({ ghost })), "\n")
		t.expect(string.find(errors, "unknown actor ghost", 1, true) ~= nil, errors)
		local dup = skit({ SHOT })
		dup.actors = { { id = "a", voice = "v" }, { id = "a", voice = "w" } }
		errors = table.concat(Shotlist.validate(dup), "\n")
		t.expect(string.find(errors, "duplicate a", 1, true) ~= nil, errors)
	end)

	t.test("every skit under games/*/skits validates", function()
		for _, slug in fs.readDir("games") do
			local dir = `games/{slug}/skits`
			if fs.isDir(dir) then
				for _, file in fs.readDir(dir) do
					if string.find(file, "%.yaml$") then
						local _, errors = Shotlist.load(`{dir}/{file}`)
						t.expect(#errors == 0, `{file}: {table.concat(errors, "; ")}`)
					end
				end
			end
		end
	end)

	t.test("the four Kite Rush Shorts run the hijack arc in 20-30 s", function()
		for _, id in { "walk-kite", "weather-boss", "hatch-heroes", "map-broke" } do
			local short = Shotlist.load(`games/kite-rush/skits/{id}.yaml`)
			t.expect(short ~= nil, id)
			local seconds, beats = 0, {}
			for _, shot in short.shots do
				seconds += shot.duration
				table.insert(beats, shot.beat or "")
			end
			t.expect(seconds >= 20 and seconds <= 30, `{id}: {seconds} s`)
			local arc = table.concat(beats, " ")
			t.expect(string.find(arc, "^calm .*hijack .*chaos .*stare card$") ~= nil, `{id}: {arc}`)
			t.expect(
				string.find(short.shots[1].line, "^In this town") ~= nil,
				`{id} opens on the rule`
			)
			t.expect(string.find(short.shots[#short.shots].line, "Kite Rush", 1, true) ~= nil, id)
		end
	end)
end
