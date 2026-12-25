-- ElevenLabs sound-generation client: text prompt -> MP3 bytes. `request` is @lune/net's
-- net.request (injected for tests). The key is only sent as a header, never logged.
local serde = require("@lune/serde")

local URL = "https://api.elevenlabs.io/v1/sound-generation"

local ElevenLabs = {}

function ElevenLabs.new(apiKey: string, request: (options: any) -> any)
	local self = {}

	function self.generate(prompt: string, seconds: number): string
		local response = request({
			url = URL,
			method = "POST",
			headers = {
				["xi-api-key"] = apiKey,
				["content-type"] = "application/json",
				accept = "audio/mpeg",
			},
			body = serde.encode(
				"json",
				{ text = prompt, duration_seconds = seconds, prompt_influence = 0.5 }
			),
		})
		if not response.ok then
			error(
				`ElevenLabs sound generation failed: {response.statusCode} {response.statusMessage}`,
				0
			)
		end
		return response.body
	end

	return self
end

return ElevenLabs
