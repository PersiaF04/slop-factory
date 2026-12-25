-- ElevenLabs sound-generation client: text prompt -> MP3 bytes. `request` is @lune/net's
-- net.request (injected for tests). The key is only sent as a header, never logged.
local serde = require("@lune/serde")

local URL = "https://api.elevenlabs.io/v1/sound-generation"
local TTS = "https://api.elevenlabs.io/v1/text-to-speech/"

local ElevenLabs = {}

function ElevenLabs.new(apiKey: string, request: (options: any) -> any)
	local self = {}

	local function post(url: string, body: any, what: string): string
		local response = request({
			url = url,
			method = "POST",
			headers = {
				["xi-api-key"] = apiKey,
				["content-type"] = "application/json",
				accept = "audio/mpeg",
			},
			body = serde.encode("json", body),
		})
		if not response.ok then
			error(`ElevenLabs {what} failed: {response.statusCode} {response.statusMessage}`, 0)
		end
		return response.body
	end

	function self.generate(prompt: string, seconds: number): string
		local body = { text = prompt, duration_seconds = seconds, prompt_influence = 0.5 }
		return post(URL, body, "sound generation")
	end

	-- Text to speech with one of the account's voices (a stock or designed voice, never a clone).
	function self.speak(text: string, voiceId: string): string
		return post(TTS .. voiceId, { text = text, model_id = "eleven_multilingual_v2" }, "speech")
	end

	return self
end

return ElevenLabs
