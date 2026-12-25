local Calendar = require("../tools/trailer/calendar")
local Cli = require("../tools/factory/cli")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")

return function(t)
	local spec = assert(Spec.parse(fs.readFile("games/kite-rush/spec.yaml"), "simulator"))
	local slots = Calendar.build(spec)

	t.test("launch burst of three per platform, then one per platform per day", function()
		local perDay = {}
		for _, slot in slots do
			local key = `{slot.day}:{slot.platform}`
			perDay[key] = (perDay[key] or 0) + 1
		end
		for key, count in perDay do
			t.expect(count == (if string.match(key, "^0:") then 3 else 1), `{key} has {count}`)
		end
		t.expect(slots[1].day == 0 and slots[1].time == "12:00" and slots[1].platform == "tiktok")
		for i = 2, #slots do
			local a, b = slots[i - 1], slots[i]
			t.expect(a.day < b.day or (a.day == b.day and a.time < b.time), `out of order at {i}`)
		end
	end)

	t.test("every -a variant posts before any -b, and -b before -c, per platform", function()
		local seen = {}
		for _, slot in slots do
			local letter = string.match(slot.post.file, "%-(%a)%.mp4$")
			local last = seen[slot.platform] or "a"
			t.expect(letter >= last, `{slot.post.file} after a -{last}`)
			seen[slot.platform] = letter
		end
	end)

	t.test("the checklist has a line per post and `factory promo plan` parses", function()
		local text = Calendar.checklist(spec, slots)
		local _, lines = string.gsub(text, "\n%- %[ %] Day", "")
		t.expect(lines == #slots and string.find(text, "AI-generated-content label", 1, true))
		local cmd = Cli.parse({ "promo", "plan", "games/kite-rush/spec.yaml" })
		t.expect(cmd ~= nil and cmd.name == "promo" and cmd.spec == "games/kite-rush/spec.yaml")
		t.expect(Cli.parse({ "promo", "post", "games/kite-rush/spec.yaml" }) == nil)
	end)
end
