local Text = require("../packages/framework/src/Text")

-- Fake TextFilterResult: hashes "bad" and tags the recipient so modes are distinguishable.
local function fakeFilter(failures: number)
	local calls = { filter = 0, waits = {} }
	local function filter(text, fromUserId)
		calls.filter += 1
		calls.from = fromUserId
		if calls.filter <= failures then
			error("TextService unavailable")
		end
		local clean = string.gsub(text, "bad", "###")
		return {
			GetNonChatStringForBroadcastAsync = function()
				return clean
			end,
			GetNonChatStringForUserAsync = function(_, toUserId)
				return `{clean}@{toUserId}`
			end,
		}
	end
	local function wait(seconds)
		table.insert(calls.waits, seconds)
	end
	return calls, filter, wait
end

return function(t)
	t.test("broadcast returns the filtered string", function()
		local calls, filter, wait = fakeFilter(0)
		local text = Text.new(filter, { wait = wait })
		local out, ok = text.broadcast("a bad name", 42)
		t.expect(ok and out == "a ### name", `got {out}`)
		t.expect(calls.from == 42 and calls.filter == 1 and #calls.waits == 0)
	end)

	t.test("per-recipient mode filters for that player", function()
		local _, filter, wait = fakeFilter(0)
		local text = Text.new(filter, { wait = wait })
		local out, ok = text.forUser("bad trade", 1, 7)
		t.expect(ok and out == "### trade@7", `got {out}`)
	end)

	t.test("retries with backoff, then succeeds", function()
		local calls, filter, wait = fakeFilter(2)
		local text = Text.new(filter, { wait = wait })
		local out, ok = text.broadcast("hi", 1)
		t.expect(ok and out == "hi" and calls.filter == 3, `got {out} after {calls.filter}`)
		t.expect(calls.waits[1] == 0.5 and calls.waits[2] == 1, "backoff doubles")
	end)

	t.test("hides the text when filtering keeps failing", function()
		local calls, filter, wait = fakeFilter(99)
		local text = Text.new(filter, { attempts = 2, wait = wait })
		local out, ok = text.forUser("hello", 1, 2)
		t.expect(not ok and out == Text.HIDDEN and out == "", `got {out}`)
		t.expect(calls.filter == 2 and #calls.waits == 1, "no wait after the last attempt")
	end)

	t.test("a non-string result counts as a failure", function()
		local text = Text.new(function()
			return {
				GetNonChatStringForBroadcastAsync = function()
					return nil
				end,
			}
		end, { attempts = 1 })
		local out, ok = text.broadcast("x", 1)
		t.expect(not ok and out == "")
	end)
end
