-- ElevenLabs sound-generation client: text prompt -> MP3 bytes. `request` is @lune/net's
-- net.request (injected for tests). The key is only sent as a header, never logged.
local serde = require("@lune/serde")

local B64 = require("./base64")

local URL = "https://api.elevenlabs.io/v1/sound-generation"
local TTS = "https://api.elevenlabs.io/v1/text-to-speech/"

local ElevenLabs = {}

function ElevenLabs.new(apiKey: string, request: (options: any) -> any)
	local self = {}

	local function post(url: string, body: any, what: string, accept: string?): string
		local response = request({
			url = url,
			method = "POST",
			headers = {
				["xi-api-key"] = apiKey,
				["content-type"] = "application/json",
				accept = accept or "audio/mpeg",
			},
			body = serde.encode("json", body),
		})
		if not response.ok then
			-- The error body names the reason (quota, bad prompt); withheld if it echoes the key.
			local reason = string.sub(tostring(response.body or ""), 1, 300)
			if string.find(reason, apiKey, 1, true) then
				reason = "(body withheld)"
			end
			error(
				`ElevenLabs {what} failed: {response.statusCode} {response.statusMessage} {reason}`,
				0
			)
		end
		return response.body
	end

	function self.generate(prompt: string, seconds: number): string
		local body = { text = prompt, duration_seconds = seconds, prompt_influence = 0.5 }
		return post(URL, body, "sound generation")
	end

	-- Text to speech with one of the account's voices (a stock or designed voice, never a clone).
	-- `settings` (e.g. { stability = 0.3, style = 0.9 }) push a read towards over-the-top.
	function self.speak(text: string, voiceId: string, settings: any?): string
		local body = { text = text, model_id = "eleven_multilingual_v2", voice_settings = settings }
		return post(TTS .. voiceId, body, "speech")
	end

	-- Speech with per-character alignment (#982 skit lip-sync): the JSON answer carries
	-- base64 mp3 plus `characters` and their start/end seconds. Returns decoded mp3 bytes
	-- and a flat { { c, t0, t1 } } list the viseme mapper reads.
	function self.speakTimed(text: string, voiceId: string, settings: any?): (string, { any })
		local body = { text = text, model_id = "eleven_multilingual_v2", voice_settings = settings }
		local raw =
			post(TTS .. voiceId .. "/with-timestamps", body, "timed speech", "application/json")
		local answer = serde.decode("json", raw)
		local align = answer.alignment or answer.normalized_alignment
		local chars = {}
		for i, c in align.characters do
			chars[i] = {
				c = c,
				t0 = align.character_start_times_seconds[i],
				t1 = align.character_end_times_seconds[i],
			}
		end
		return B64.decode(answer.audio_base64), chars
	end

	return self
end

return ElevenLabs
