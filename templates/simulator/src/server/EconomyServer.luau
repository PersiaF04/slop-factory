-- The economy plumbing (#849, #846, #888, #976, #981): the economy.apply override that
-- doubles earned event currency (Double Static) and feeds the questline's earnEvent steps,
-- the LiveOps daily streak and live multipliers, one Train tap's full-multiplier gain, and
-- the flat Cosmic Static payout. Moved out of init.server.luau, which sits at Luau's
-- 200-local-register ceiling (#1756).
local EconomyServer = {}

-- ctx: Config, rules, saves, economy, analytics, inventory, remotes, eventQuests
-- (ReplicatedStorage.Simulator.EventQuests), LiveOps (Framework.LiveOps), liveEvents
-- (Framework.LiveEvents), multipliersKit (Framework.Multipliers), store, dataStoreService,
-- social, perkOf, passBonus, questFlag (QuestServer's flag), rushPerkBoost, zoneOf (the
-- live per-player zone table), storm (zero-arg getter for the lazily-built storm api).
-- Returns { gainOf, boostLeft, live, payStatic }.
function EconomyServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local saves, economy, analytics = ctx.saves, ctx.economy, ctx.analytics

	-- Static earned through the economy also feeds the questline's earnEvent steps —
	-- earned currency only: questline, daily and journey payouts don't re-count as earnings.
	local EARN_EVENT_PAYOUT = { Event = true, Quest = true, Journey = true, IAP = true }
	local applyEconomy = economy.apply
	economy.apply = function(self, player, data, grant)
		local currency = Config.event and Config.event.currency
		-- Double Static (`eventCurrency`): every earned event-currency grant, never a purchase.
		if
			grant
			and typeof(player) == "Instance"
			and grant.currency == currency
			and (grant.amount or 0) > 0
			and grant.reason ~= "IAP"
		then
			grant = table.clone(grant)
			grant.amount = Rules.eventEarn(grant.amount, ctx.perkOf(player :: any, "eventCurrency"))
		end
		if
			grant
			and grant.currency == currency
			and (grant.amount or 0) > 0
			and not EARN_EVENT_PAYOUT[grant.reason]
		then
			if ctx.eventQuests.progress(Config, data, "earnEvent", grant.amount) > 0 then
				ctx.questFlag(player, "event")
			end
		end
		return applyEconomy(self, player, data, grant)
	end

	-- Live ops: the egg-sized daily streak pays on a ClaimStreak tap (StreakSync out) and
	-- LiveConfig events join Gust Hour and the weekend in the `event` source.
	local multipliers: { [string]: { number } } = {}

	-- A claimed boost's seconds left; the spec names what it speeds up ("breeze" train gain,
	-- "luck" hatch odds), worth the template's standard event +1 while it lasts.
	local function boostLeft(data: any, name: string): number
		local at = data.questBoosts and data.questBoosts[name]
		return if at then math.max(0, at - os.time()) else 0
	end

	local live = ctx.LiveOps.start({
		config = Config.liveops,
		saves = saves,
		economy = economy,
		multipliers = multipliers,
		store = ctx.store(function()
			return ctx.dataStoreService:GetDataStore(ctx.LiveOps.STORE)
		end),
		analytics = analytics,
		-- The streak gift (#888): day 7 adds the gift-only Mythic kite critter, once a save;
		-- a full inventory unmarks it, so the next claim tries again.
		claimed = function(player, data, streak)
			local pet = Rules.grantStreakGift(Config, ctx.inventory, data, streak)
			if pet then -- the remotes are made further down, so look them up by name
				(ctx.remotes:FindFirstChild("InventorySync") :: any):FireClient(
					player,
					data.inventory
				)
				require("./RarePulls").announce({
					remote = ctx.remotes:FindFirstChild("RewardToast"),
					rarities = Config.collection.rarities,
					analytics = analytics,
				}, player, Rules.hatchToast(Config, player.DisplayName, pet))
			end
		end,
	}, ctx.remotes)

	-- One Train tap's gain for this player now, with every multiplier source.
	local function gainOf(player: Player, data: any, combo: number?): number
		local stack = Rules.stack(
			Config,
			data,
			Rules.petBonuses(Config, ctx.inventory, data),
			ctx.passBonus(player)
		)
		stack.combo = { Rules.comboBonus(combo) }
		stack.event = Rules.eventBonuses(ctx.liveEvents, os.time()) -- Gust Hour x2, weekends +50%
		local liveBonuses: { number } = multipliers.event or {}
		table.move(liveBonuses, 1, #liveBonuses, #stack.event + 1, stack.event)
		if Rules.rushPerk(data, os.time()) then
			table.insert(stack.event, ctx.rushPerkBoost) -- the Breeze Rush winner's aura (#846)
		end
		if boostLeft(data, "breeze") > 0 then
			table.insert(stack.event, 1) -- a claimed quest boost (#849)
		end
		if Rules.boostLeft(data, "breeze", os.time()) > 0 then
			table.insert(stack.event, 1) -- the 2× Breeze 15m product
		end
		stack.friend = { ctx.social.bonus(player) }
		local storm = ctx.storm()
		if storm and storm.bonus() > 0 then
			table.insert(stack.event, storm.bonus()) -- x5 Breeze while a MEGA HURRICANE runs (#888)
		end
		return Rules.trainGain(
			Config,
			ctx.zoneOf[player] or Config.zones[1].id,
			ctx.multipliersKit.total(stack)
		)
	end

	-- Cosmic Static (#981): flat, never Breeze-scaled, and only while the event runs; the
	-- economy wrapper above adds Double Static and feeds the questline's earnEvent steps.
	local function payStatic(player: Player, data: any, kind: string, times: number)
		local amount = Rules.eventStatic(Config, kind, os.time(), game.PlaceId) * times
		if amount > 0 then
			local currency = (Config :: any).event.currency
			economy:apply(
				player,
				data,
				{ currency = currency, amount = amount, reason = "Gameplay" }
			)
		end
	end

	return { gainOf = gainOf, boostLeft = boostLeft, live = live, payStatic = payStatic }
end

return EconomyServer
