--!strict
-- Event kites (#981): bought with the event currency while the event runs, kept after it.
-- Owned kites live in data.eventKites ({ [id] = true }, made on the first buy) and the one
-- flown in data.eventKite. Everything keys on the spec's `id`, so a display rename of a kite
-- never touches a save. The flown kite's `bonus` (x1.5 = 1.5) is its own multiplier group.
local EventKites = {}

-- The spec's event kites, in order; empty when the game has no event kites.
function EventKites.list(config: any): { any }
	return config.event and config.event.kites or {}
end

-- Every event's kites (#1017): this event's, then those of the spec's other `events`. A kite
-- bought in any event keeps flying and paying its bonus everywhere after it.
function EventKites.all(config: any): { any }
	local list = table.clone(EventKites.list(config))
	for _, event in config.events or {} do
		if event ~= config.event then
			table.move(event.kites or {}, 1, #(event.kites or {}), #list + 1, list)
		end
	end
	return list
end

function EventKites.find(config: any, id: any): any?
	for _, kite in EventKites.all(config) do
		if kite.id == id then
			return kite
		end
	end
	return nil
end

function EventKites.owns(data: any, id: string): boolean
	return data.eventKites ~= nil and data.eventKites[id] == true
end

-- Owned ids in spec order, comma-joined: the EventKites attribute the shop's rows read.
function EventKites.owned(config: any, data: any): string
	local ids = {}
	for _, kite in EventKites.all(config) do
		if EventKites.owns(data, kite.id) then
			table.insert(ids, kite.id)
		end
	end
	return table.concat(ids, ",")
end

-- Which Shop rows show (`owned` as the EventKites attribute's ids): every kite of this event
-- while it runs; otherwise only owned ones, so an owner can still switch or land theirs. Owned
-- kites of the spec's other events (#1017: a Thopter-Wing bought in the dune place) show too.
function EventKites.shown(config: any, owned: { string }, on: boolean): { [string]: boolean }
	local shown, here = {}, {}
	for _, kite in EventKites.list(config) do
		here[kite.id] = true
	end
	for _, kite in EventKites.all(config) do
		if (on and here[kite.id]) or table.find(owned, kite.id) then
			shown[kite.id] = true
		end
	end
	return shown
end

-- One buy: false outside the event, for an unknown or owned kite, or when short of the
-- event currency (nothing is spent then).
function EventKites.buy(config: any, economy: any, owner: any, data: any, id: any, on: boolean)
	local kite = nil -- only this event's own kites are for sale here
	for _, listed in EventKites.list(config) do
		kite = if listed.id == id then listed else kite
	end
	if not on or not kite or EventKites.owns(data, kite.id) then
		return false
	end
	local price = { currency = config.event.currency, amount = -kite.cost, reason = "Shop" }
	if not economy:apply(owner, data, price) then
		return false
	end
	data.eventKites = data.eventKites or {}
	data.eventKites[kite.id] = true
	return true
end

-- Fly an owned event kite, or none with nil. False (and no change) for one not owned.
function EventKites.equip(config: any, data: any, id: any): boolean
	if id ~= nil and not (EventKites.find(config, id) and EventKites.owns(data, id)) then
		return false
	end
	data.eventKite = id
	return true
end

-- The flown kite's bonus as a multiplier-group entry (x1.5 -> 0.5); 0 with none flown.
function EventKites.bonus(config: any, data: any): number
	local kite = data.eventKite
		and EventKites.owns(data, data.eventKite)
		and EventKites.find(config, data.eventKite)
	return if kite then math.max(0, kite.bonus - 1) else 0
end

return EventKites
