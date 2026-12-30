-- Quest, journey and event-quest claims (#849, #852, #981): ClaimQuest pays a finished pick
-- exactly once, ClaimJourney pays the next reached node in order, ClaimEventQuest lands a
-- Tempest step's spec reward; each pushes its slate over the QuestServer syncs. Moved out
-- of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
-- Shared rules live in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local QuestBoard = if game
	then require(game:GetService("ReplicatedStorage").Simulator.QuestBoard)
	else require("../shared/QuestBoard")

local ClaimsServer = {}

-- ctx: Config, remote (the guarded intent helper), economy, analytics, slates (the
-- QuestServer api: flag/push), quests (the Quests module), journey (SkyJourney),
-- eventQuests (EventQuests).
function ClaimsServer.start(ctx: any)
	local Config = ctx.Config
	local remote, economy, analytics = ctx.remote, ctx.economy, ctx.analytics
	local slates = ctx.slates
	local Quests, SkyJourney, EventQuests = ctx.quests, ctx.journey, ctx.eventQuests

	-- Pays a quest or journey reward: a currency amount, or a boost's minutes from now.
	local function payReward(player: Player, data: any, reward: any, reason: string)
		if reward.currency then
			economy:apply(
				player,
				data,
				{ currency = reward.currency, amount = reward.amount or 0, reason = reason }
			)
		elseif reward.boost then
			data.questBoosts = data.questBoosts or {}
			data.questBoosts[reward.boost] = os.time() + (reward.minutes or 0) * 60
		end
	end

	-- A finished pick pays its reward exactly once; unfinished or unknown ids pay nothing.
	remote("ClaimQuest", { "string(1,40)" }, function(player, data, id)
		local reward = data.quests and Quests.claim(data, id)
		if not reward then
			return
		end
		payReward(player, data, reward, "Quest")
		slates.flag(player, "quests")
		-- The quest board's funnel (#1180): how deep into each period's quests players claim.
		local span, count = QuestBoard.claimedIn(data.quests, id)
		if span == "daily" then
			analytics.custom(player, "DailyQuestClaimed", count)
		elseif span == "weekly" then
			analytics.custom(player, "WeeklyQuestClaimed", count)
		end
	end)

	-- The next Sky Journey node pays once it is reached; nodes are claimed in order.
	if Config.journey then
		remote("ClaimJourney", {}, function(player, data)
			local node, reward = SkyJourney.claim(Config.journey, data)
			if node then
				payReward(player, data, reward, "Journey")
				slates.push(player, data, "journey")
			end
		end)
	end

	-- A Tempest step's spec reward lands once: currency, a banked Heroic hatch
	-- (data.eventHatches, spent by the event egg's hatch remote), a saved title/hat
	-- mirrored to attributes, or a {mult, minutes} boost on the claimed-boost breeze
	-- stack (+mult-1 while it lasts).
	local function payEventReward(player: Player, data: any, reward: any)
		if reward.currency then
			economy:apply(
				player,
				data,
				{ currency = reward.currency, amount = reward.amount or 0, reason = "Event" }
			)
		end
		if reward.hatch then
			data.eventHatches = (data.eventHatches or 0) + reward.hatch
		end
		if reward.title then
			data.eventTitle = reward.title
			player:SetAttribute("EventTitle", reward.title)
		end
		if reward.hat then
			data.eventHat = reward.hat
			player:SetAttribute("EventHat", reward.hat)
		end
		if reward.boost then
			data.questBoosts = data.questBoosts or {}
			data.questBoosts.breeze = os.time() + (reward.boost.minutes or 0) * 60
		end
	end

	if Config.event then
		remote("ClaimEventQuest", { "string(1,40)" }, function(player, data, id)
			local reward = EventQuests.claim(Config, data, id)
			if reward then
				payEventReward(player, data, reward)
				slates.push(player, data, "event")
			end
		end)
	end
end

return ClaimsServer
