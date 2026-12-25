local Spec = require("../tools/factory/spec")
local VoicePack = require("../tools/trailer/voicepack")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(t)
	local spec = assert(Spec.parse(fs.readFile("games/goofball-heist/spec.yaml"), "collector"))

	t.test("every cast member reacts to every event in its own voice", function()
		local lines = VoicePack.lines(spec)
		t.expect(#lines == #spec.comedy.cast * #VoicePack.EVENTS, `{#lines} lines`)
		local files, voices = {}, {}
		for _, line in lines do
			t.expect(
				not files[line.file] and string.match(line.file, "^goofball%-heist%-[%w%-]+%.mp3$"),
				line.file
			)
			files[line.file] = true
			voices[line.who] = voices[line.who] or line.voice
			t.expect(voices[line.who] == line.voice, `{line.who} switches voice`)
			t.expect(#line.line > 10)
		end
		t.expect(voices["Sir Wobblesock"] ~= voices["Pickle Pharaoh"])
		t.expect(lines[1].file == "goofball-heist-sir-wobblesock-rare-pull.mp3", lines[1].file)
	end)

	t.test("cast members get different lines for the same event", function()
		local lines = VoicePack.lines(spec)
		t.expect(lines[1].event == lines[4].event and lines[1].line ~= lines[4].line)
	end)

	t.test("offline without a key; with one, exaggerated stock-voice speech per line", function()
		t.expect(VoicePack.make(spec, {}, error) == nil)
		local sent = {}
		local files = VoicePack.make(spec, { ELEVENLABS_API_KEY = "xi" }, function(request)
			table.insert(sent, request)
			return { ok = true, statusCode = 200, body = "mp3" }
		end)
		assert(files, "expected files")
		t.expect(
			#sent == #VoicePack.lines(spec) and files["goofball-heist-pickle-pharaoh-loss.mp3"]
		)
		local body = serde.decode("json", sent[1].body)
		t.expect(body.voice_settings.style == 0.9 and body.text == VoicePack.lines(spec)[1].line)
		t.expect(string.find(sent[1].url, VoicePack.VOICES[1], 1, true))
	end)
end
