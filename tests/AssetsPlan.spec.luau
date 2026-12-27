local ElevenLabs = require("../tools/factory/assets/elevenlabs")
local Plan = require("../tools/factory/assets/plan")
local serde = require("@lune/serde")

return function(t)
	t.test("plans sounds per template and an icon and thumbnail for every game", function()
		local plan = Plan.build({ template = "simulator", name = "Kite Rush" })
		t.expect(
			#plan.sounds == 5
				and plan.sounds[1].key == "train"
				and plan.sounds[4].key == "rushTap"
				and plan.sounds[5].key == "crinkle"
		)
		t.expect(string.find(plan.sounds[1].prompt, '"Kite Rush"', 1, true))
		t.expect(#Plan.build({ template = "obby", name = "Lantern Climb" }).sounds == 3)
		t.expect(plan.images[1].key == "icon" and plan.images[2].width == 1920)
	end)

	t.test("a wurm event adds its surfacing roar, once", function()
		local with = Plan.build({
			template = "simulator",
			name = "Kite Rush",
			events = { { wurm = { every = 1800 } }, { wurm = {} } },
		})
		t.expect(#with.sounds == 6 and with.sounds[6].key == "wurmRoar")
		t.expect(with.sounds[6].seconds > 1.5, "a bellow, not a tap")
		local without = Plan.build({
			template = "simulator",
			name = "Kite Rush",
			events = { { id = "no-boss" } },
		})
		t.expect(#without.sounds == 5, "no wurm, no roar")
	end)

	t.test("ElevenLabs client sends the prompt and returns audio bytes", function()
		local sent
		local client = ElevenLabs.new("xi-test", function(request)
			sent = request
			return { ok = true, statusCode = 200, body = "ID3-mp3-bytes" }
		end)
		t.expect(client.generate("a whoosh", 1.5) == "ID3-mp3-bytes")
		t.expect(
			sent.url == "https://api.elevenlabs.io/v1/sound-generation" and sent.method == "POST"
		)
		t.expect(sent.headers["xi-api-key"] == "xi-test")
		local body = serde.decode("json", sent.body)
		t.expect(body.text == "a whoosh" and body.duration_seconds == 1.5)
	end)

	t.test("ElevenLabs errors never include the key", function()
		local client = ElevenLabs.new("xi-secret", function()
			return { ok = false, statusCode = 401, statusMessage = "Unauthorized" }
		end)
		local ok, err = pcall(client.generate, "x", 1)
		t.expect(
			not ok and string.find(err, "401", 1, true) and not string.find(err, "secret", 1, true)
		)
	end)
end
