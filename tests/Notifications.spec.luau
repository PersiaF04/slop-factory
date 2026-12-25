local fs = require("@lune/fs")
local Notifications = require("../packages/framework/src/Notifications")

local DAY = 86400
local T0 = 1798761600 -- 2027-01-01 00:00 UTC

local function luauFiles(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			luauFiles(path, out)
		elseif string.match(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

return function(t)
	t.test("at most one notification per player per UTC day", function()
		local budget = Notifications.new({ events = { "crop-ready", "gift" } })
		t.expect(budget.allow(1, "crop-ready", T0 + 60))
		local ok, reason = budget.allow(1, "gift", T0 + 23 * 3600)
		t.expect(not ok and reason == "already notified today", tostring(reason))
		t.expect(budget.allow(2, "gift", T0 + 120), "budgets are per player")
		t.expect(budget.allow(1, "gift", T0 + DAY), "the next UTC day allows one more")
		t.expect(Notifications.PER_DAY == 1)
	end)

	t.test("only declared real events may notify", function()
		local budget = Notifications.new({ events = { "crop-ready" } })
		local ok, reason = budget.allow(1, "come-back", T0)
		t.expect(not ok and string.find(tostring(reason), "not a declared game event", 1, true))
		t.expect(budget.allow(1, "crop-ready", T0), "a refused nudge spends no budget")
	end)

	t.test("every notification goes through the budget, which has no reward hook", function()
		local files = luauFiles("packages", {})
		luauFiles("templates", files)
		for _, path in files do
			local source = fs.readFile(path)
			if not string.find(path, "Notifications%.luau$") then
				t.expect(
					not string.find(source, "ExperienceNotificationService", 1, true),
					`{path} uses ExperienceNotificationService; go through Notifications`
				)
			end
		end
		local module = fs.readFile("packages/framework/src/Notifications.luau")
		t.expect(not string.find(module, "Economy", 1, true), "opting in must never pay out")
	end)
end
