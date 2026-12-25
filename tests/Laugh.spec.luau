local Clips = require("../tools/trailer/clips")
local Laugh = require("../tools/trailer/laugh")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(t)
	local spec = assert(Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator"))
	local clips = Clips.build(spec)

	t.test(
		"asks the judge for schema-shaped scores with the brief and every clip's lines",
		function()
			local sent
			local scores = Laugh.judge(
				spec,
				clips,
				{ ANTHROPIC_API_KEY = "sk-test" },
				function(request)
					sent = request
					local out = {}
					for i, clip in clips do
						table.insert(out, { id = clip.id, funny = i, kidSafe = true, note = "ok" })
					end
					local text = serde.encode("json", { scores = out })
					local body =
						{ stop_reason = "end_turn", content = { { type = "text", text = text } } }
					return { ok = true, statusCode = 200, body = serde.encode("json", body) }
				end
			)
			t.expect(sent.headers["x-api-key"] == "sk-test" and sent.headers["anthropic-version"])
			local body = serde.decode("json", sent.body)
			t.expect(
				body.model == "claude-opus-5-6" and body.output_config.format.type == "json_schema"
			)
			local input = serde.decode("json", body.messages[1].content)
			t.expect(input.comedy.premise == spec.comedy.premise and #input.clips == #clips)
			t.expect(input.clips[1].lines[1] == clips[1].plan.shots[1].text)
			t.expect(scores[clips[2].id].funny == 2)
		end
	)

	t.test(
		"cuts unsafe and unscored clips, then the weakest third, and waits for a viewer",
		function()
			local six = {}
			for i = 1, 6 do
				table.insert(six, { id = `c{i}` })
			end
			local scores = {
				c1 = { funny = 9, kidSafe = true },
				c2 = { funny = 2, kidSafe = true },
				c3 = { funny = 10, kidSafe = false },
				c4 = { funny = 5, kidSafe = true },
				c5 = { funny = 5, kidSafe = true },
			}
			local result = Laugh.cut(six, scores)
			t.expect(table.concat(result.keep, ",") == "c1,c4,c5", table.concat(result.keep, ","))
			t.expect(table.concat(result.cut, ",") == "c3,c6,c2" and result.viewer == "pending")
		end
	)
end
