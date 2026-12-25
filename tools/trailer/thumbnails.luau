--!strict
-- Plans a game's 3-5 thumbnails for the Remotion `Thumbnail` still. Each one is a real gameplay
-- capture with only the game's exact name on it: no invented scenes, prizes or claims, so a
-- thumbnail never promises what the game doesn't show.

export type Thumb = {
	file: string,
	capture: string,
	title: string,
	colors: { primary: string, accent: string },
}

local Thumbnails = {}

Thumbnails.MIN, Thumbnails.MAX = 3, 5 -- Roblox tests 2-5; 3+ leaves a real A/B choice

-- `captures` are file names of gameplay screenshots (PNG or JPEG), e.g. a game's captures/ dir.
function Thumbnails.plan(spec: any, captures: { string }): { Thumb }
	local shots = {}
	for _, name in captures do
		if
			string.match(string.lower(name), "%.png$")
			or string.match(string.lower(name), "%.jpe?g$")
		then
			table.insert(shots, name)
		end
	end
	table.sort(shots)
	if #shots < Thumbnails.MIN then
		error(`{spec.name}: needs at least {Thumbnails.MIN} gameplay captures, found {#shots}`)
	end
	local theme = spec.theme or {}
	local thumbs = {}
	for i = 1, math.min(#shots, Thumbnails.MAX) do
		table.insert(thumbs, {
			file = `thumb-{i}.png`,
			capture = shots[i],
			title = spec.name,
			colors = { primary = theme.primary or "#4dabf7", accent = theme.accent or "#ffd43b" },
		})
	end
	return thumbs
end

return Thumbnails
