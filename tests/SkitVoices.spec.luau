-- Skit voices (#982 part 2): fixture timings are monotone and offline; the
-- with-timestamps call maps ElevenLabs' alignment onto flat char timings; render
-- pairs each shot with its actor's voice and writes the mp3s.
local serde = require("@lune/serde")

local B64 = require("../tools/factory/assets/base64")

local ElevenLabs = require("../tools/factory/assets/elevenlabs")
local Voices = require("../tools/skit/voices")

local SKIT = {
	id = "s",
	title = "t",
	aspect = "9:16",
	actors = { { id = "narrator", voice = "v-narr" }, { id = "sov", voice = "v-sov" } },
	shots = {
		{
			actor = "narrator",
			line = "Hi there",
			emotion = "deadpan",
			camera = "close",
			duration = 2,
		},
		{ actor = "sov", line = "Mine!", emotion = "menacing", camera = "wide", duration = 2 },
	},
}

return function(t)
	t.test("base64 decodes the mp3 payload", function()
		t.expect(B64.decode("TVAzQllURVM=") == "MP3BYTES")
		t.expect(B64.decode("aGVsbG8=\n") == "hello", "padding/whitespace skipped")
	end)

	t.test("fixture timings are monotone and roughly speech-paced", function()
		local chars = Voices.fixture("In this town, we kite.")
		local at = 0
		for _, c in chars do
			t.expect(c.t0 >= at and c.t1 > c.t0, "times go forward")
			at = c.t1
		end
		local cps = #chars / chars[#chars].t1
		t.expect(cps > 6 and cps < 20, `{cps} chars/sec is not speech`)
	end)

	t.test("speakTimed hits with-timestamps and flattens the alignment", function()
		local seen
		local fake = function(options)
			seen = options
			return {
				ok = true,
				body = serde.encode("json", {
					audio_base64 = "TVAzQllURVM=", -- "MP3BYTES"
					alignment = {
						characters = { "h", "i" },
						character_start_times_seconds = { 0, 0.1 },
						character_end_times_seconds = { 0.1, 0.25 },
					},
				}),
			}
		end
		local client = ElevenLabs.new("k", fake)
		local mp3, chars = client.speakTimed("hi", "v1")
		t.expect(string.find(seen.url, "/with-timestamps", 1, true) ~= nil, seen.url)
		t.expect(mp3 == "MP3BYTES")
		t.expect(chars[2].c == "i" and chars[2].t0 == 0.1 and chars[2].t1 == 0.25)
	end)

	t.test("render voices each shot by its actor and writes mp3s only with a client", function()
		local written = {}
		local client = {
			speakTimed = function(_line, voice, settings)
				return "MP3:" .. voice, { { c = "x", t0 = 0, t1 = 0.1, s = settings } }
			end,
		}
		local tracks = Voices.render(SKIT, client, function(path, bytes)
			written[path] = bytes
		end)
		t.expect(written["shot-1.mp3"] == "MP3:v-narr" and written["shot-2.mp3"] == "MP3:v-sov")
		t.expect(tracks[1].file == "shot-1.mp3" and tracks[2].actor == "sov")
		-- the fixture: timings but no audio
		local dry = Voices.render(SKIT, nil, function()
			error("fixture writes nothing", 0)
		end)
		t.expect(dry[1].file == nil and #dry[1].chars > 0)
	end)
end
