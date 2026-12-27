--!strict
-- Achievements (#1201): the spec's BadgeService badges plus in-game milestones (hatch and
-- rebirth ladders, every paid zone), toasted as they unlock and listed in the Goals panel's
-- log. Pure: the SERVER records what a save has earned (record) and syncs the map; clients
-- only show it.
local Achievements = {}

Achievements.HATCH = table.freeze({ 10, 100, 1000 })
Achievements.REBIRTH = table.freeze({ 1, 5, 25 })
Achievements.TEXT = table.freeze({
	heading = "Achievements",
	count = "%d/%d unlocked",
	unlocked = "Achievement unlocked!",
	badge = "Badge earned!",
	locked = "Not yet",
	hatch = table.freeze({ "Flock Starter", "Critter Keeper", "Sky Menagerie" }),
	hatchText = "Hatch %d sky critters",
	rebirth = table.freeze({ "Second Wind", "Fivefold Gale", "Storm Reborn" }),
	rebirthFirst = "Rebirth for the first time",
	rebirthText = "Rebirth %d times",
	zoneText = "Unlock %s",
})

export type Def = { id: string, kind: string, title: string, text: string }
export type Entry = { def: Def, at: number? }

-- Every achievement in log order: badges, then the hatch and rebirth ladders, then zones. Built
-- once per config (the server checks it every second); read-only.
local built: { [any]: { Def } } = setmetatable({}, { __mode = "k" }) :: any
function Achievements.list(config: any): { Def }
	if built[config] then
		return built[config]
	end
	local T, defs = Achievements.TEXT, {}
	built[config] = defs
	local function add(id: string, kind: string, title: string, text: string)
		table.insert(defs, { id = id, kind = kind, title = title, text = text })
	end
	for _, badge in config.badges or {} do
		add(`badge:{badge.id}`, "badge", badge.name, badge.description)
	end
	for i, n in Achievements.HATCH do
		add(`hatch:{n}`, "egg", T.hatch[i], string.format(T.hatchText, n))
	end
	for i, n in Achievements.REBIRTH do
		local text = if n == 1 then T.rebirthFirst else string.format(T.rebirthText, n)
		add(`rebirth:{n}`, "rebirth", T.rebirth[i], text)
	end
	for _, zone in config.zones or {} do
		if (zone.cost or 0) > 0 then
			add(`zone:{zone.id}`, "zone", zone.name, string.format(T.zoneText, zone.name))
		end
	end
	return defs
end

-- Whether a save meets `def`; `open(zoneId)` is the server's Rules.isUnlocked.
function Achievements.met(def: Def, data: any, open: (string) -> boolean): boolean
	local kind, key = string.match(def.id, "^(%a+):(.+)$")
	if kind == "badge" then
		return data.badges ~= nil and data.badges[key] == true
	elseif kind == "hatch" then
		return (data.hatched or 0) >= (tonumber(key) or math.huge)
	elseif kind == "rebirth" then
		return (data.rebirths or 0) >= (tonumber(key) or math.huge)
	end
	return kind == "zone" and open(key :: string)
end

-- SERVER: stamp each newly met achievement in `data.achievements` (id -> unix time) and return
-- them, in log order, to toast. A save that never had the map is seeded silently: an old
-- player's past feats fill the log without a burst of toasts on their first join.
function Achievements.record(
	config: any,
	data: any,
	now: number,
	open: (string) -> boolean
): { string }
	local seed = data.achievements == nil
	local earned, new = data.achievements or {}, {}
	data.achievements = earned
	for _, def in Achievements.list(config) do
		if earned[def.id] == nil and Achievements.met(def, data, open) then
			earned[def.id] = now
			if not seed then
				table.insert(new, def.id)
			end
		end
	end
	return new
end

-- The log page: earned ones newest first, then the rest in list order (at = nil).
function Achievements.log(config: any, earned: { [string]: number }): ({ Entry }, number)
	local got, rest, order = {}, {}, {}
	for i, def in Achievements.list(config) do
		local at = earned[def.id]
		order[def.id] = i
		table.insert(if at then got else rest, { def = def, at = at })
	end
	table.sort(got, function(a, b) -- a seed stamps many at once: those keep list order
		if a.at ~= b.at then
			return (a.at :: number) > (b.at :: number)
		end
		return order[a.def.id] < order[b.def.id]
	end)
	local count = #got
	table.move(rest, 1, #rest, count + 1, got)
	return got, count
end

-- SERVER: one tracker per server. check() runs from the 1 Hz player loop and says what to sync:
-- the whole map (a dozen stamps) on a player's first check and whenever a feat is new, else
-- nil, so a quiet second sends nothing.
function Achievements.tracker(config: any, open: (data: any, zoneId: string) -> boolean)
	local synced: { [any]: boolean } = {}
	local tracker = {}
	function tracker.check(player: any, data: any, now: number): ({ [string]: number }?, { string })
		local new = Achievements.record(config, data, now, function(zoneId)
			return open(data, zoneId)
		end)
		if synced[player] and #new == 0 then
			return nil, new
		end
		synced[player] = true
		return data.achievements, new
	end
	function tracker.forget(player: any) -- PlayerRemoving
		synced[player] = nil
	end
	return tracker
end

return table.freeze(Achievements)
