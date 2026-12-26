--!strict
-- Skit voices (#982 part 2): each shot's line becomes an mp3 plus per-character timings.
-- Real speech goes through ElevenLabs with-timestamps (ELEVENLABS_API_KEY, env only —
-- never committed); a nil client is the offline fixture, deterministic timings for
-- tests and dry runs.
local serde = require("@lune/serde")

local Voices = {}

-- voice_settings per shot emotion: lower stability acts the line harder.
Voices.EMOTION = {
	deadpan = { stability = 0.55, style = 0.1 },
	cheerful = { stability = 0.4, style = 0.5 },
	smug = { stability = 0.45, style = 0.6 },
	panic = { stability = 0.15, style = 0.9 },
	menacing = { stability = 0.5, style = 0.8 },
	awe = { stability = 0.35, style = 0.7 },
}

-- Fixture timings: ~12 chars a second, pauses at punctuation — monotone and repeatable.
function Voices.fixture(text: string): { any }
	local chars, at = {}, 0.05
	for i = 1, #text do
		local c = string.sub(text, i, i)
		local stop = at + (if c == " " then 0.04 else 0.08)
		chars[i] = { c = c, t0 = at, t1 = stop }
		at = stop + 0.005 + (if string.find(",.!?", c, 1, true) then 0.15 else 0)
	end
	return chars
end

-- One shot's voice track: its actor's voice reads the line; `client` is an
-- ElevenLabs instance or nil for the fixture (no mp3 then).
function Voices.speak(client: any, shot: any, voice: string): (string?, { any })
	if client == nil then
		return nil, Voices.fixture(shot.line)
	end
	return client.speakTimed(shot.line, voice, Voices.EMOTION[shot.emotion])
end

-- Every shot's track, in order: { shot, line, file, chars }. `write` is injected
-- (fs.writeFile in the CLI, a test double in specs).
function Voices.render(skit: any, client: any, write: (path: string, bytes: string) -> ()): { any }
	local voices = {}
	for _, actor in skit.actors do
		voices[actor.id] = actor.voice
	end
	local tracks = {}
	for i, shot in skit.shots do
		local mp3, chars = Voices.speak(client, shot, voices[shot.actor])
		local file = nil
		if mp3 then
			file = `shot-{i}.mp3`
			write(file, mp3)
		end
		tracks[i] = { shot = i, actor = shot.actor, line = shot.line, file = file, chars = chars }
	end
	return tracks
end

-- The tracks table as JSON (the runner's timing input), for callers persisting it.
function Voices.encode(tracks: { any }): string
	return serde.encode("json", tracks)
end

return Voices
