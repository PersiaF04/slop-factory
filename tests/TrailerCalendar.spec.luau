local Calendar = require("../tools/trailer/calendar")
local Clips = require("../tools/trailer/clips")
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

	t.test("each week queues 3-5 distinct concepts and rotates the leading format", function()
		local clips = {}
		for _, clip in Clips.build(spec) do
			clips[clip.id] = clip.format
		end
		local leads = {}
		for week = 1, 3 do
			local ids = Calendar.week(spec, week)
			t.expect(#ids == 4, `week {week}: {#ids}`)
			local formats = {}
			for _, id in ids do
				t.expect(clips[id] ~= nil, `{id} is a clip of the series`)
				formats[clips[id]] = true
			end
			local distinct = 0
			for _ in formats do
				distinct += 1
			end
			t.expect(distinct >= 3, `week {week}: {distinct} formats`)
			table.insert(leads, clips[ids[1]])
		end
		t.expect(leads[1] ~= leads[2] and leads[2] ~= leads[3], table.concat(leads, ","))
		t.expect(#Calendar.week(spec, 1, 9) == 5 and #Calendar.week(spec, 1, 1) == 3, "clamped")
	end)

	t.test("the game's name is on screen from the first frame of every clip", function()
		local trailer = fs.readFile("tools/trailer/src/Trailer.tsx")
		local shots = string.find(trailer, "{plan.shots.map", 1, true)
		local bar = string.find(trailer, "<SearchBar plan={plan} />", 1, true)
		local close = string.find(trailer, "))}", shots or 1, true)
		t.expect(shots and bar and close and bar > close, "the search bar sits outside every shot")
		for _, clip in Clips.build(spec) do
			t.expect(string.find(clip.plan.search, spec.name, 1, true), clip.id)
		end
	end)
end
