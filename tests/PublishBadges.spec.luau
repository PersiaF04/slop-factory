local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Badges = require("../tools/publish/badges")

local RECORDED = serde.decode("json", fs.readFile("tests/fixtures/opencloud/badge.json"))
local SPEC = {
	slug = "demo",
	publish = { universeId = 1, devPlaceId = 2, livePlaceId = 3 },
	badges = {
		{ id = "firstRebirth", name = "Born Again", description = "Rebirth for the first time" },
		{ id = "allZones", name = "Explorer", description = "Unlock every zone", badgeId = 77 },
	},
}

local function run(overrides: any, reply: any?)
	local calls = {}
	local opts = {
		spec = SPEC,
		key = "k",
		icon = function()
			return "PNG"
		end,
		http = function(request)
			table.insert(calls, request)
			return reply or { ok = true, status = 200, body = RECORDED }
		end,
	}
	for k, v in overrides do
		opts[k] = v
	end
	return Badges.create(opts), calls
end

return function(t)
	t.test("creates only badges without an id, from the recorded response", function()
		local result, calls = run({})
		t.expect(result.status == "created" and #calls == 1, result.message)
		t.expect(result.created.firstRebirth == 2147483901 and result.created.allZones == nil)
		t.expect(string.find(result.message, "firstRebirth: badgeId 2147483901", 1, true) ~= nil)
		local request = calls[1]
		t.expect(request.url == "https://apis.roblox.com/legacy-badges/v1/universes/1/badges")
		t.expect(request.headers["x-api-key"] == "k")
		for _, part in
			{
				'name="name"\r\n\r\nBorn Again',
				'name="expectedCost"\r\n\r\n0',
				'name="paymentSourceType"\r\n\r\n1',
				Badges.uuid("demo-firstRebirth"),
			}
		do
			t.expect(string.find(request.body, part, 1, true) ~= nil, `body has {part}`)
		end
		t.expect(
			string.find(
				request.body,
				'filename="firstRebirth.png"\r\nContent-Type: image/png\r\n\r\nPNG',
				1,
				true
			)
		)
	end)

	t.test("skips cleanly without a key or anything to create", function()
		for _, overrides in { { key = "" }, { spec = { slug = "demo", badges = SPEC.badges } } } do
			local result, calls = run(overrides)
			t.expect(result.status == "skipped" and #calls == 0, result.message)
		end
		local done = { slug = "demo", publish = SPEC.publish, badges = { SPEC.badges[2] } }
		t.expect(run({ spec = done }).status == "skipped")
	end)

	t.test("a failed creation fails with the badge id and status", function()
		local result = run(
			{},
			{ ok = false, status = 403, body = { message = "insufficient scope" } }
		)
		t.expect(
			result.status == "failed"
				and string.find(
					result.message,
					"firstRebirth returned 403: insufficient scope",
					1,
					true
				)
		)
	end)

	t.test("idempotency keys are stable UUIDs, one per game and badge", function()
		local key = Badges.uuid("demo-firstRebirth")
		t.expect(#key == 36 and string.match(key, "^%x+%-%x+%-4%x+%-8%x+%-%x+$") ~= nil, key)
		t.expect(key == Badges.uuid("demo-firstRebirth"))
		t.expect(key ~= Badges.uuid("demo-allZones"))
	end)
end
