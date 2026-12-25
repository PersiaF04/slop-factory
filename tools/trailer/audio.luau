--!strict
-- Original voice-over and SFX for a trailer plan from ElevenLabs. Without ELEVENLABS_API_KEY
-- it returns nil and the trailer renders silent, so CI and forks work.
local ElevenLabs = require("../factory/assets/elevenlabs")

local Audio = {}

-- A stock ElevenLabs voice; set ELEVENLABS_VOICE_ID to use another of the account's voices.
Audio.DEFAULT_VOICE = "21m00Tcm4TlvDq8ikWAM"
Audio.WHOOSH =
	"Video game trailer transition: a short punchy whoosh with a soft impact. No music, no voice."
Audio.SCRATCH =
	"A short comedic vinyl record scratch, like a joke stopping mid-sentence. No music, no voice."

export type Result = { files: { [string]: string }, audio: { voice: string, whoosh: string } }

-- The voice-over reads every shot's text in order, e.g. "Kite Rush. Tap to train. ...".
function Audio.script(plan: any): string
	local lines = {}
	for _, shot in plan.shots do
		table.insert(lines, (string.gsub(shot.text, "[%.!]+$", "")))
	end
	return table.concat(lines, ". ") .. "!"
end

function Audio.make(plan: any, env: { [string]: string? }, request: (any) -> any): Result?
	local key = env.ELEVENLABS_API_KEY
	if not key or key == "" then
		return nil
	end
	local client = ElevenLabs.new(key, request)
	return {
		files = {
			["voice.mp3"] = client.speak(
				Audio.script(plan),
				env.ELEVENLABS_VOICE_ID or Audio.DEFAULT_VOICE
			),
			["whoosh.mp3"] = client.generate(Audio.WHOOSH, 1),
		},
		audio = { voice = "voice.mp3", whoosh = "whoosh.mp3" },
	}
end

-- A clip series shares one whoosh and gets its own voice-over per clip, named `<id>.mp3`.
-- Returns the files to write and each clip's `audio`, or nil without a key.
function Audio.series(
	clips: { { id: string, plan: any } },
	env: { [string]: string? },
	request: (any) -> any
): ({ [string]: string }?, {
	[string]: { voice: string, whoosh: string, scratch: string },
}?)
	local key = env.ELEVENLABS_API_KEY
	if not key or key == "" then
		return nil, nil
	end
	local client = ElevenLabs.new(key, request)
	local files = {
		["whoosh.mp3"] = client.generate(Audio.WHOOSH, 1),
		["scratch.mp3"] = client.generate(Audio.SCRATCH, 1),
	}
	local audio = {}
	for _, clip in clips do
		local voice = `{clip.id}.mp3`
		files[voice] =
			client.speak(Audio.script(clip.plan), env.ELEVENLABS_VOICE_ID or Audio.DEFAULT_VOICE)
		audio[clip.id] = { voice = voice, whoosh = "whoosh.mp3", scratch = "scratch.mp3" }
	end
	return files, audio
end

return Audio
