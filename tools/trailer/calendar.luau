--!strict
-- A posting calendar for a clip series: a launch burst (three posts per platform on day 0),
-- at 12:00, 16:00 and 20:00, then one post per platform per day at 18:00. Every clip's -a
-- variant goes out first, then the -b and -c openings, so A/B results come from later days.
-- Platforms post 20 minutes apart.
local Export = require("./export")

export type Slot = { day: number, time: string, platform: string, post: Export.Post }

local LAUNCH = 3
local ORDER = { "tiktok", "reels", "shorts" }
local MINUTES = { tiktok = "00", reels = "20", shorts = "40" }
local NAMES = { tiktok = "TikTok", reels = "Reels", shorts = "Shorts" }

local Calendar = {}

local function byVariant(posts: { Export.Post }): { Export.Post }
	local sorted = {}
	for _, letter in { "a", "b", "c" } do
		for _, post in posts do
			if string.match(post.file, `%-{letter}%.mp4$`) then
				table.insert(sorted, post)
			end
		end
	end
	return sorted
end

function Calendar.build(spec: any): { Slot }
	local manifests = Export.manifests(spec)
	local slots: { Slot } = {}
	for _, platform in ORDER do
		for i, post in byVariant(manifests[platform]) do
			local day = if i <= LAUNCH then 0 else i - LAUNCH
			local hour = if day == 0 then 8 + 4 * i else 18
			local time = `{hour}:{MINUTES[platform]}`
			table.insert(slots, { day = day, time = time, platform = platform, post = post })
		end
	end
	table.sort(slots, function(a, b)
		if a.day ~= b.day then
			return a.day < b.day
		end
		return a.time < b.time
	end)
	return slots
end

-- Markdown checklist, one line per post, for whoever posts by hand.
function Calendar.checklist(spec: any, slots: { Slot }): string
	local lines = {
		`# {spec.name} posting checklist`,
		"",
		"Times are local. Turn on each platform's AI-generated-content label.",
		"",
	}
	for _, slot in slots do
		table.insert(
			lines,
			`- [ ] Day {slot.day} {slot.time} {NAMES[slot.platform]}: {slot.post.file}, "{slot.post.title}"`
		)
	end
	return table.concat(lines, "\n") .. "\n"
end

return Calendar
