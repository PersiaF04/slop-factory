local Audio = require("../tools/trailer/audio")
local Plan = require("../tools/trailer/plan")
local serde = require("@lune/serde")

return function(t)
	local plan = Plan.build({ template = "obby", name = "Lantern Climb" })

	t.test("offline without a key: no audio, no requests", function()
		local result = Audio.make(plan, {}, function()
			error("no network offline")
		end)
		t.expect(result == nil)
		t.expect(Audio.make(plan, { ELEVENLABS_API_KEY = "" }, error) == nil)
	end)

	t.test("the voice-over reads every shot in order", function()
		t.expect(
			Audio.script(plan)
				== "Lantern Climb. Jump. Climb. Don't fall. Beat every stage. Race your friends to the top. Play Lantern Climb on Roblox!",
			Audio.script(plan)
		)
	end)

	t.test("with a key: speaks the script and generates the whoosh", function()
		local sent = {}
		local result = Audio.make(plan, { ELEVENLABS_API_KEY = "xi-test" }, function(request)
			table.insert(sent, request)
			return { ok = true, statusCode = 200, body = `mp3:{#sent}` }
		end)
		assert(result, "expected audio")
		t.expect(result.audio.voice == "voice.mp3" and result.audio.whoosh == "whoosh.mp3")
		t.expect(result.files["voice.mp3"] and result.files["whoosh.mp3"])
		local urls = {}
		for _, request in sent do
			urls[request.url] = serde.decode("json", request.body)
			t.expect(request.headers["xi-api-key"] == "xi-test")
		end
		local speech = urls[`https://api.elevenlabs.io/v1/text-to-speech/{Audio.DEFAULT_VOICE}`]
		t.expect(speech and speech.text == Audio.script(plan))
		local sfx = urls["https://api.elevenlabs.io/v1/sound-generation"]
		t.expect(sfx and sfx.text == Audio.WHOOSH and sfx.duration_seconds == 1)
	end)

	t.test(
		"a clip series shares one whoosh and scratch, and voices each clip under its own id",
		function()
			local clips = { { id = "a-1", plan = plan }, { id = "a-2", plan = plan } }
			t.expect(Audio.series(clips, {}, error) == nil)
			local urls = {}
			local files, audio = Audio.series(
				clips,
				{ ELEVENLABS_API_KEY = "xi-test" },
				function(request)
					table.insert(urls, request.url)
					return { ok = true, statusCode = 200, body = "mp3" }
				end
			)
			assert(files and audio, "expected audio")
			t.expect(#urls == 4 and files["whoosh.mp3"] and files["a-1.mp3"] and files["a-2.mp3"])
			t.expect(files["scratch.mp3"] and audio["a-1"].scratch == "scratch.mp3")
			t.expect(audio["a-2"].voice == "a-2.mp3" and audio["a-2"].whoosh == "whoosh.mp3")
		end
	)

	t.test("anime series add an original stinger and read as an announcer", function()
		local clips = { { id = "a-1", plan = plan } }
		local requests = {}
		local files, audio = Audio.series(
			clips,
			{ ELEVENLABS_API_KEY = "xi-test" },
			function(request)
				table.insert(requests, request)
				return { ok = true, statusCode = 200, body = "mp3" }
			end,
			"anime"
		)
		assert(files and audio, "expected audio")
		t.expect(files["stinger.mp3"] and audio["a-1"].stinger == "stinger.mp3")
		local saw = { stinger = false, announcer = false }
		for _, request in requests do
			local body = serde.decode("json", request.body)
			saw.stinger = saw.stinger or body.text == Audio.STINGER
			saw.announcer = saw.announcer
				or (body.voice_settings and body.voice_settings.style == 1)
		end
		t.expect(saw.stinger and saw.announcer, "stinger prompt and announcer settings sent")
		local _, classic = Audio.series(clips, { ELEVENLABS_API_KEY = "xi-test" }, function()
			return { ok = true, statusCode = 200, body = "mp3" }
		end)
		assert(classic, "expected audio")
		t.expect(classic["a-1"].stinger == nil, "classic series have no stinger")
	end)
end
