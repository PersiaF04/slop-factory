--!strict
-- The Minigames panel's list (#1562): every minigame this game's Config runs, in one order,
-- each with its name, a one-line pitch, where it is and whether it is open now or opens in
-- m:ss. Pure: the clocks are the shared Rules ones on the server's time, and the hurricane's
-- start is the server's HurricaneAt attribute, passed in. `go` is how GoMinigame travels:
-- "pad" moves the character inside this place, "place" teleports to another place.
local Rules = require("./Rules")
local EventChips = require("./EventChips")

local MinigameList = {}

-- Player-facing strings, one table so they can be translated (#156). `rows` holds each id's
-- name, pitch and where, in panel order; dune and afk are other places (`go = "place"`).
MinigameList.TEXT = table.freeze({
	open = "Open now",
	next = "Opens in %s",
	soon = "Soon",
	rows = {
		{ "dive", "Kite Dive", "Dive the rings, flare late, land the pad", "Storm Peak jump pad" },
		{ "rings", "Sky Rings", "Fly all five rings before the trail fades", "Over the train pad" },
		{ "tangle", "Tangle Duels", "Cross kites, tap dead centre to win", "Fly near any kite" },
		{ "rush", "Breeze Rush", "Earn the most Breeze, wear the crown", "Everywhere" },
		{ "race", Rules.RACE_TEXT.title, "Three lanes, one finish line", "Arcade race pad" },
		{ "pinata", Rules.PINATA_TEXT.name, "Smash it together, catch the orbs", "Hub plaza" },
		{ "gust", "Gust Catch", "Grab the falling stars", "Hub plaza" },
		{ "obby", "Sky Obby", "Climb to the chest at the top", "Every zone" },
		{ "defence", "Critter Defence", "Your critters hold back the waves", "Minigame pad" },
		{ "raid", "Sovereign Raid", "Break the Iron Sovereign's shields", "The raid deck" },
		{ "hurricane", "Mega Hurricane", "The whole sky lifts, storm eggs rain", "Everywhere" },
		{ "dune", "Dune-Cloud", "A desert sky of spice and wurms", "Sand-Portal" },
		{ "afk", "AFK Cloud", "Earn while you rest", "AFK island" },
	},
})

export type Entry = {
	id: string,
	name: string,
	pitch: string,
	where: string,
	open: boolean,
	left: number?, -- seconds until it opens (or closes, while open); nil: always open or unknown
	chip: string,
	go: string, -- "pad" or "place"
}
export type State = { placeId: number?, hurricaneAt: number? }

-- Each id's clock: nil when the Config has no such minigame, else (open, seconds left?).
local function clock(config: any, id: string, now: number, state: State): (boolean?, number?)
	local mini = Rules.minigames(config)
	if id == "dive" or id == "rings" or id == "tangle" then
		local spec = config[id]
		if not spec then
			return nil
		elseif id ~= "rings" then
			return true
		end
		local into = now % spec.every
		return into < spec.open, if into < spec.open then spec.open - into else spec.every - into
	elseif id == "rush" then
		return Rules.rush(config, now)
	elseif id == "race" or id == "pinata" or id == "gust" then
		if not mini[id] then
			return nil
		end
		return ({ race = Rules.race, pinata = Rules.pinata, gust = Rules.gustCatch })[id](
			config,
			now
		)
	elseif id == "obby" or id == "defence" then
		return if mini[id] then true else nil
	elseif id == "raid" then
		local raid = (config.event or {}).raid
		local live, wait = Rules.event(config, now, state.placeId)
		if not raid or (not live and wait <= 0) then
			return nil -- no raid, or its event is over
		elseif not live then
			return false, wait
		end
		local phase, left = Rules.raid(config, now)
		return phase == "on", if phase == "off" then left + (raid.warn or 0) else left
	elseif id == "hurricane" then
		local storm = Rules.hurricane(config)
		local at: number = state.hurricaneAt or 0
		if not storm then
			return nil
		elseif not state.hurricaneAt or Rules.hurricanePhase(config, at, now) == "over" then
			return false
		end
		return now >= at, if now >= at then at + storm.lasts - now else at - now
	elseif id == "dune" then
		local view = Rules.eventPlaceId(config, "dune") and Rules.eventView(config, "dune")
		local live, wait = Rules.event(view or {}, now, state.placeId) -- no view: false, 0
		return if live then true elseif wait > 0 then false else nil, if live then nil else wait
	end
	return if (config.publish or {}).afkPlaceId then true else nil
end

-- The minigames this Config runs, in TEXT.rows order.
function MinigameList.list(config: any, now: number, state: State?): { Entry }
	local out = {}
	for _, row in MinigameList.TEXT.rows do
		local id = row[1]
		local open, left = clock(config, id, now, state or {})
		if open ~= nil then
			local chip = if open
				then MinigameList.TEXT.open
				elseif left then string.format(MinigameList.TEXT.next, EventChips.clock(left))
				else MinigameList.TEXT.soon
			table.insert(out, {
				id = id,
				name = if type(config[id]) == "table" and config[id].name
					then config[id].name
					else row[2],
				pitch = row[3],
				where = row[4],
				open = open == true,
				left = left,
				chip = chip,
				go = if id == "dune" or id == "afk" then "place" else "pad",
			})
		end
	end
	return out
end

-- The entry for `id` if this Config lists it now (GoMinigame's check), else nil.
function MinigameList.find(config: any, id: any, now: number, state: State?): Entry?
	for _, entry in MinigameList.list(config, now, state) do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

return table.freeze(MinigameList)
