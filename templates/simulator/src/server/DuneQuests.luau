--!strict
-- The Desert Chosen's questline in the dune place (#1017): EventQuests on the dune view and the
-- save's shared slate. ClaimEventQuest pays a finished step once, every reward part, `income`
-- minutes of own Breeze included; EventQuestSync sends the card's rows.
local DuneQuests = {}

export type Deps = {
	config: any, -- the dune view
	rules: any,
	eventQuests: any, -- the EventQuests module
	economy: any,
	remote: (name: string, schema: { any }, handler: (any, any, ...any) -> ()) -> (),
	event: (name: string) -> any,
	income: (player: any, data: any) -> number, -- own Breeze per second
	now: () -> number, -- os.time
}

function DuneQuests.start(deps: Deps): any
	local config, quests = deps.config, deps.eventQuests
	local sync = deps.event("EventQuestSync")
	local self = {}

	-- Server-confirmed progress of `kind`; the card resyncs only when a step moved.
	function self.progress(player: any, data: any, kind: string, amount: number)
		if quests.progress(config, data, kind, amount) > 0 then
			sync:FireClient(player, quests.state(config, data))
		end
	end

	local function grant(player: any, data: any, currency: string, amount: number)
		if amount > 0 then
			deps.economy:apply(
				player,
				data,
				{ currency = currency, amount = amount, reason = "Event" }
			)
		end
	end
	-- A step's reward, every part of it, once (EventQuests.claim decides once).
	function self.pay(player: any, data: any, reward: any)
		if reward.currency then
			grant(player, data, reward.currency, reward.amount or 0)
		end
		if reward.income then
			local breeze = math.floor(deps.income(player, data) * 60 * reward.income)
			grant(player, data, config.train.currency, breeze)
		end
		if reward.hatch then
			local _, hatchKey = deps.rules.eventKeys(config.event) -- a Dune hatch, not a Heroic one
			data[hatchKey] = (data[hatchKey] or 0) + reward.hatch
		end
		for key, field in { title = "Title", hat = "Hat" } do -- saved, and mirrored for the avatar
			if reward[key] then
				data[`event{field}`] = reward[key]
				player:SetAttribute(`Event{field}`, reward[key])
			end
		end
		if reward.boost then
			data.questBoosts = data.questBoosts or {}
			data.questBoosts.breeze = deps.now() + (reward.boost.minutes or 0) * 60
		end
	end

	deps.remote("ClaimEventQuest", { "string(1,40)" }, function(player, data, id)
		local reward = quests.claim(config, data, id)
		if reward then
			self.pay(player, data, reward)
			sync:FireClient(player, quests.state(config, data))
		end
	end)

	function self.joined(player: any, data: any)
		sync:FireClient(player, quests.state(config, data))
	end
	return self
end

return DuneQuests
