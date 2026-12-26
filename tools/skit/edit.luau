--!strict
-- Skit edit plan (#982 part 6): a shot list + its voice tracks (tracks.json from
-- `lune run tools/skit voices`, or fixture timings) -> the props the Remotion `Skit`
-- composition in tools/trailer renders. Pure: file names only, no I/O.
-- Each shot plays footage shot-NN.mp4 under its voice shot-N.mp3; the card shot plays
-- gameplay.mp4 (real gameplay) under the end card.
local DateTime = require("@lune/datetime")

local Contrast = require("../../packages/framework/src/Contrast")
local Plan = require("../trailer/plan")
local Voices = require("./voices")

local Edit = {}

Edit.FPS = 30
Edit.TAIL = 0.2 -- seconds of air after a line's last character
Edit.PAGE = 3 -- caption words on screen at once
Edit.GAMEPLAY = "gameplay.mp4"
local BACKGROUND = "#101418"
local DAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
local MONTHS =
	{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function day(unix: number): (string, string)
	local d = DateTime.fromUnixTimestamp(unix):toUniversalTime()
	-- 1970-01-01 was a Thursday.
	local weekday = DAYS[(math.floor(unix / 86400) + 4) % 7 + 1]
	return `{weekday} {MONTHS[d.month]} {d.day}`, tostring(d.year)
end

-- "Fri Jan 8 – Mon Jan 11, 2027" from the event's UTC start and end.
function Edit.dates(starts: number, ends: number): string
	local from = day(starts)
	local to, year = day(ends)
	return `{from} – {to}, {year}`
end

-- The footage file a shot plays: shot-01.mp4 ...; the card shot plays gameplay.
function Edit.clip(skit: any, i: number): string
	return if skit.shots[i].beat == "card" then Edit.GAMEPLAY else string.format("shot-%02d.mp4", i)
end

local function frames(seconds: number): number
	return math.round(seconds * Edit.FPS)
end

-- Character timings -> words { text, from, to } (frames into the shot) -> pages of
-- Edit.PAGE words, each page on screen from its first word to the next page.
function Edit.captions(chars: { any }): { any }
	local words, word = {}, nil
	for _, ch in chars do
		if ch.c == " " then
			word = nil
		elseif word then
			word.text ..= ch.c
			word.to = frames(ch.t1)
		else
			word = { text = ch.c, from = frames(ch.t0), to = frames(ch.t1) }
			table.insert(words, word)
		end
	end
	local pages = {}
	for i = 1, #words, Edit.PAGE do
		local page = table.move(words, i, math.min(i + Edit.PAGE - 1, #words), 1, {})
		table.insert(pages, { from = page[1].from, to = page[#page].to, words = page })
	end
	for i, page in pages do
		page.to = if pages[i + 1] then pages[i + 1].from else page.to + frames(Edit.TAIL)
	end
	return pages
end

-- The whole plan; `tracks` nil means fixture timings and a silent edit.
function Edit.build(skit: any, spec: any, tracks: { any }?): any
	local voiced = tracks or Voices.render(skit, nil, function() end)
	local shots, at = {}, 0
	for i, shot in skit.shots do
		local track = voiced[i]
		local last = track.chars[#track.chars]
		local length = frames(math.max(shot.duration, (last and last.t1 or 0) + Edit.TAIL))
		table.insert(shots, {
			from = at,
			frames = length,
			clip = Edit.clip(skit, i),
			voice = track.file,
			beat = shot.beat,
			fx = shot.fx,
			actor = shot.actor,
			captions = Edit.captions(track.chars),
		})
		at += length
	end
	local theme, event = spec.theme or {}, spec.event or {}
	return {
		id = skit.id,
		fps = Edit.FPS,
		width = 1080,
		height = 1920,
		durationInFrames = at,
		title = spec.name,
		search = Plan.search(spec.name),
		colors = { primary = theme.primary or "#4dabf7", accent = theme.accent or "#ffd43b" },
		captions = { color = Contrast.textOn(BACKGROUND), background = BACKGROUND },
		card = {
			title = spec.name,
			event = event.name,
			dates = if event.starts then Edit.dates(event.starts, event.ends) else nil,
		},
		shots = shots,
	}
end

return Edit
