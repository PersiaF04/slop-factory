--!strict
-- Funny voice packs: every comedy cast member (spec `comedy.cast`) gets an over-the-top
-- reaction line for rare pulls, losses and evolutions, read by its own stock ElevenLabs voice
-- with exaggerated settings. The same files play in game and in clips. Lines are our own.
local ElevenLabs = require("../factory/assets/elevenlabs")

export type Line = { who: string, event: string, line: string, voice: string, file: string }

local VoicePack = {}

VoicePack.EVENTS = { "rare-pull", "loss", "evolution" }

-- Original reaction lines; each cast member takes a different one per event.
local LINES: { [string]: { string } } = {
	["rare-pull"] = {
		"No way. No WAY. Somebody clip that!",
		"I'm framing this. I'm framing this right now.",
		"Everyone be cool. Be COOL. Okay I'm not cool!",
		"Did that just happen? That just happened!",
	},
	loss = {
		"I meant to do that. Obviously.",
		"That was a warm-up. Totally a warm-up.",
		"Okay. Okay. Nobody saw that, right?",
		"I'm not crying, my eyes are just sweating.",
	},
	evolution = {
		"Look at me. LOOK at me! I'm magnificent!",
		"Is it glowing? It's glowing! Why is it glowing?",
		"Bigger! Shinier! Slightly confused!",
		"I have become... even more fabulous.",
	},
}

-- Stock ElevenLabs voices (never clones), one per cast member in order.
VoicePack.VOICES = {
	"pNInz6obpgDQGcFmaJgB",
	"EXAVITQu4vr4xnSDxMaL",
	"ErXwobaYiN019PkySvjV",
	"MF3mGyEYCl7XYWbV9V6O",
	"TxGEqnHWrfWFTfGW9XjX",
	"AZnzlk1XvdvUeBnXmlld",
}
VoicePack.SETTINGS = { stability = 0.3, similarity_boost = 0.75, style = 0.9 }

local function slug(text: string): string
	return (string.gsub(string.lower(text), "[^%w]+", "-"))
end

function VoicePack.lines(spec: any): { Line }
	local out = {}
	for i, member in spec.comedy.cast do
		for _, event in VoicePack.EVENTS do
			local options = LINES[event]
			table.insert(out, {
				who = member.who,
				event = event,
				line = options[(i - 1) % #options + 1],
				voice = VoicePack.VOICES[(i - 1) % #VoicePack.VOICES + 1],
				file = `{spec.slug}-{slug(member.who)}-{event}.mp3`,
			})
		end
	end
	return out
end

-- Returns { [file] = mp3 bytes }, or nil without ELEVENLABS_API_KEY.
function VoicePack.make(
	spec: any,
	env: { [string]: string? },
	request: (any) -> any
): { [string]: string }?
	local key = env.ELEVENLABS_API_KEY
	if not key or key == "" then
		return nil
	end
	local client = ElevenLabs.new(key, request)
	local files = {}
	for _, line in VoicePack.lines(spec) do
		files[line.file] = client.speak(line.line, line.voice, VoicePack.SETTINGS)
	end
	return files
end

return VoicePack
