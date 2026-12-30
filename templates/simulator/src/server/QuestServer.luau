-- Quest slates' server wiring (#849 daily/weekly quests, #852 Sky Journey, #981 Tempest
-- questline): owns the three sync remotes — QuestSync, JourneySync, EventQuestSync — the
-- dirty flags the once-a-second tick flushes, the join pushes and the progress fan-out.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local QuestServer = {}

-- ctx: Config, remotes (the Remotes folder), the Quests/SkyJourney/EventQuests modules,
-- now (os.time). Returns the api init calls into.
function QuestServer.start(ctx: any)
	local Config, Quests = ctx.Config, ctx.quests
	local SkyJourney, EventQuests = ctx.journey, ctx.eventQuests
	local function sync(name: string): RemoteEvent
		local event = Instance.new("RemoteEvent")
		event.Name, event.Parent = name, ctx.remotes
		return event
	end
	local syncs = {
		quests = sync("QuestSync"),
		journey = sync("JourneySync"),
		event = sync("EventQuestSync"),
	}
	local dirty: { [string]: { [Player]: boolean } } = { quests = {}, journey = {}, event = {} }
	local ORDER = { "journey", "quests", "event" } -- the tick's fire order, as before
	local api = {}

	-- The slate payload a sync pushes; the event slate is EventQuests' view of the save.
	local function payload(name: string, data: any): any
		return if name == "event" then EventQuests.state(Config, data) else data[name]
	end

	-- Confirmed progress fans out to every slate that counts the kind; a changed slate is
	-- pushed on the next flush (was questProgress in init.server).
	function api.progress(player: Player, data: any, kind: string, amount: number)
		if data.quests then -- nil until refresh, or when the spec has no quests block
			Quests.progress(data, kind, amount)
			dirty.quests[player] = true
		end
		if Config.journey and SkyJourney.earn(Config.journey, data, kind, amount) > 0 then
			dirty.journey[player] = true
		end
		if EventQuests.progress(Config, data, kind, amount) > 0 then
			dirty.event[player] = true
		end
	end

	-- Mark a slate changed outside progress (Double Static's earnEvent; a quest claim).
	function api.flag(player: Player, name: string)
		dirty[name][player] = true
	end

	-- Push one slate now: a claim's answer. `name` is "quests", "journey" or "event".
	function api.push(player: Player, data: any, name: string)
		syncs[name]:FireClient(player, payload(name, data))
	end

	-- The once-a-second tick: send each slate that changed, then clear its flag.
	function api.flush(player: Player, data: any)
		for _, name in ORDER do
			if dirty[name][player] then
				dirty[name][player] = nil
				api.push(player, data, name)
			end
		end
	end

	-- On join: refresh the period's picks, then push all three saved slates.
	function api.join(player: Player, data: any)
		if Config.quests then
			Quests.refresh(data, Config.quests, player.UserId, ctx.now())
			api.push(player, data, "quests")
		end
		if Config.journey then -- an older save has no journey yet: node 1, no points
			syncs.journey:FireClient(player, data.journey or { points = 0, claimed = 0 })
		end
		if Config.event then
			api.push(player, data, "event")
		end
	end

	function api.leave(player: Player)
		for _, flags in dirty do
			flags[player] = nil
		end
	end

	return api
end

return QuestServer
