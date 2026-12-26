-- The skit edit plan (#982 part 6): every Kite Rush Short builds offline from fixture
-- timings into a 20-30 s 9:16 plan whose shots butt together, whose captions are the
-- spoken words in order, and whose card plays real gameplay with the event dates.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Edit = require("../tools/skit/edit")
local Shotlist = require("../tools/skit/shotlist")

local SPEC = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
local IDS = { "walk-kite", "weather-boss", "hatch-heroes", "map-broke" }

return function(t)
	t.test("event dates read Fri to Mon in UTC", function()
		t.expect(Edit.dates(SPEC.event.starts, SPEC.event.ends) == "Fri Jan 8 – Mon Jan 11, 2027")
	end)

	t.test("captions page the spoken words with their frames", function()
		local chars = {}
		for i, c in { "H", "i", " ", "y", "o" } do
			chars[i] = { c = c, t0 = (i - 1) / 10, t1 = i / 10 }
		end
		local pages = Edit.captions(chars)
		t.expect(#pages == 1 and #pages[1].words == 2)
		local hi, yo = pages[1].words[1], pages[1].words[2]
		t.expect(hi.text == "Hi" and hi.from == 0 and hi.to == 6, serde.encode("json", hi))
		t.expect(yo.text == "yo" and yo.from == 9 and yo.to == 15, serde.encode("json", yo))
	end)

	t.test("every Short builds a 20-30 s plan ending on gameplay and the card", function()
		for _, id in IDS do
			local skit = Shotlist.load(`games/kite-rush/skits/{id}.yaml`)
			local plan = Edit.build(skit, SPEC)
			local seconds = plan.durationInFrames / plan.fps
			t.expect(seconds >= 20 and seconds <= 30, `{id}: {seconds} s`)
			t.expect(plan.width == 1080 and plan.height == 1920)
			local at = 0
			for i, shot in plan.shots do
				t.expect(shot.from == at and shot.frames > 0, `{id} shot {i} starts at {at}`)
				at += shot.frames
				local spoken = {}
				for _, page in shot.captions do
					t.expect(page.to <= shot.frames + 6, `{id} shot {i} caption overruns`)
					for _, word in page.words do
						table.insert(spoken, word.text)
					end
				end
				t.expect(table.concat(spoken, " ") == skit.shots[i].line, `{id} shot {i} captions`)
				t.expect(shot.voice == nil, "fixture timings render silent")
			end
			local last = plan.shots[#plan.shots]
			t.expect(last.clip == "gameplay.mp4" and plan.shots[1].clip == "shot-01.mp4", id)
			t.expect(plan.card.title == "Kite Rush" and plan.card.dates ~= nil, id)
			t.expect(plan.search == 'Search "Kite Rush" on Roblox', plan.search)
		end
	end)

	t.test("voice tracks name their mp3 and set the shot length", function()
		local skit = Shotlist.load("games/kite-rush/skits/map-broke.yaml")
		local tracks = {}
		for i, shot in skit.shots do
			local chars = { { c = "x", t0 = 0, t1 = if i == 1 then 5 else 0.5 } }
			tracks[i] = { shot = i, line = shot.line, file = `shot-{i}.mp3`, chars = chars }
		end
		local plan = Edit.build(skit, SPEC, tracks)
		t.expect(plan.shots[1].voice == "shot-1.mp3")
		t.expect(plan.shots[1].frames == math.round(5.2 * 30), "a long line stretches its shot")
		t.expect(plan.shots[2].frames == math.round(skit.shots[2].duration * 30))
	end)
end
