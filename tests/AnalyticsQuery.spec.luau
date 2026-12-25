local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Query = require("../tools/analytics/query")

return function(t)
	local fixture =
		serde.decode("json", fs.readFile("tools/analytics/fixtures/query-response.json"))

	t.test("replays the recorded response into our fields", function()
		local seen
		local result = Query.fetch("4100000001", "2026-12-24", "test-key", function(request)
			seen = request
			return { ok = true, status = 200, body = fixture }
		end)
		t.expect(result.d1 == 0.142 and result.d7 == 0.034 and result.d30 == 0.011)
		t.expect(result.arpdau == 2.15 and result.arppu == 96.4)
		t.expect(result.dau == 2400 and result.errors == 18)
		t.expect(result.cohort == 1180, "smaller of the D1 and D7 cohorts")
		t.expect(seen.method == "POST" and string.find(seen.url, "4100000001", 1, true))
		t.expect(seen.body.date == "2026-12-24" and #seen.body.metrics == 12)
		t.expect(result.bounce == 0.2 and result.session == 5.5, "from the band counts")
		t.expect(result.SessionUnder3m == nil, "band counts stay inside the query")
	end)

	t.test("the key only travels as a header", function()
		local request = Query.request("1", "2026-12-24", "secret-123")
		t.expect(request.headers["x-api-key"] == "secret-123")
		t.expect(not string.find(request.url, "secret", 1, true))
		t.expect(not string.find(serde.encode("json", request.body), "secret", 1, true))
	end)

	t.test("missing rows give nil, not errors", function()
		local result =
			Query.parse({ metrics = { { name = "D1Retention", cohortSize = 10, value = 0.2 } } })
		t.expect(result.d1 == 0.2 and result.d7 == nil and result.cohort == nil)
		t.expect(not pcall(Query.parse, {}), "no metrics list")
	end)

	t.test("HTTP failures name the universe and status", function()
		local ok, err = pcall(Query.fetch, "77", "2026-12-24", "k", function()
			return { ok = false, status = 403, body = nil }
		end)
		t.expect(not ok and string.find(tostring(err), "universe 77 failed: HTTP 403", 1, true))
	end)
	t.test("bounce and the median band's midpoint from the session bands", function()
		local function counts(a, b, c, d, e)
			return Query.sessions({
				SessionUnder3m = a,
				Session3to8m = b,
				Session8to12m = c,
				Session12to20m = d,
				SessionOver20m = e,
			})
		end
		local bounce, median = counts(10, 0, 40, 30, 20)
		t.expect(bounce == 0.1 and median == 10, `{bounce} {median}`)
		t.expect(select(2, counts(0, 0, 0, 60, 40)) == 16, "12-20 band")
		t.expect(select(2, counts(0, 0, 0, 0, 5)) == 25, "open top band sits above 20")
		t.expect(select(2, counts(5, 0, 0, 0, 0)) == 1.5 and counts() == nil)
	end)
end
