--!strict
-- AtlasEpisodes (#1756 E1): the Sky Atlas's hand-tuned episodes, read from the spec's `atlas`
-- block. Episode e (1-based) overrides Atlas.level for its 15 levels: the type and difficulty
-- come from the table, the goal is rebuilt for them, and the seed stays the generator's, so
-- every level keeps its own course. Past the table the Atlas generator runs on forever.
-- new(spec) returns an Atlas-shaped API (level, stars, base, reward...) the server and the map
-- share; validate(spec, zones) is the factory's check. Pure: specs drive it.
local Atlas = require("./Atlas")

local AtlasEpisodes = {}

export type Episode = { zone: string, types: { string }, difficulty: { number } }
export type Spec = { seed: number, episodes: { Episode } }

-- An Atlas with the spec's episodes laid over it; with no spec it is the plain generator.
function AtlasEpisodes.new(spec: Spec?)
	local episodes: { Episode } = if spec then spec.episodes else {}
	local api = setmetatable({}, { __index = Atlas })
	api.seed = if spec then spec.seed else 1
	function api.level(n: number, seed: number?): Atlas.Level
		local level = Atlas.level(n, seed or api.seed)
		local ep = episodes[level.episode]
		if ep then
			level.type = ep.types[level.pos]
			level.difficulty = ep.difficulty[level.pos]
			level.goal = Atlas.goal(level.type, level.difficulty)
		end
		return level
	end
	return api
end

-- Every rule a hand-tuned table must keep so it reads like the generated sawtooth.
function AtlasEpisodes.validate(spec: Spec, zoneList: { { id: string } }): { string }
	local errors, zones = {}, {}
	for _, zone in zoneList do
		zones[zone.id] = true
	end
	local E, prevPeak = Atlas.EPISODE, math.huge
	for e, ep in spec.episodes do
		local at = `episodes[{e}]`
		local function bad(message: string)
			table.insert(errors, `{at}.{message}`)
		end
		if not zones[ep.zone] then
			bad(`zone: {ep.zone} is not a spec zone`)
		end
		if #ep.types ~= E or #ep.difficulty ~= E then
			bad(`types and difficulty: need {E} levels each`)
			continue
		end
		for pos, t in ep.types do
			local boss = pos == E
			if boss and t ~= Atlas.BOSS then
				bad(`types[{pos}]: level {E} is the {Atlas.BOSS} boss`)
			elseif not boss and not table.find(Atlas.TYPES, t) then
				bad(`types[{pos}]: {t} is not an Atlas type`)
			elseif pos > 1 and ep.types[pos - 1] == t then
				bad(`types[{pos}]: {t} twice in a row`)
			end
			local d = ep.difficulty[pos]
			if d <= 0 or d > Atlas.CAP then
				bad(`difficulty[{pos}]: must be in (0, {Atlas.CAP}]`)
			end
		end
		for _, t in Atlas.TYPES do
			if not table.find(ep.types, t) then
				bad(`types: every episode plays {t} at least once`)
			end
		end
		local d = ep.difficulty
		if not (d[10] > d[9] and d[10] > d[11] and d[12] <= d[11]) then
			bad("difficulty: 10 is a storm spike, 11-12 breathers")
		end
		if d[1] >= prevPeak then
			bad("difficulty[1]: an episode starts below the last one's boss")
		end
		prevPeak = d[E]
	end
	return errors
end

return table.freeze(AtlasEpisodes)
