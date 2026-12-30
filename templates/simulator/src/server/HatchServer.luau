-- Egg hatching's server wiring (#793, #93, #1140): each zone's egg rolls its own pool with
-- its own pity run, RandomPolicy gates the paid roll, Rules.hatch applies the swap and
-- RarePulls announces a rare pull on RewardToast. Moved out of init.server.luau, which
-- sits at Luau's 200-local-register ceiling (#1756).
local HatchServer = {}

-- ctx: Config, rules, collectibles (Collectibles), randomPolicy (RandomPolicy), odds
-- (Odds), rng (the shared Random), remotes, economy, inventory, inventorySync,
-- rewardToast, held (a pet in an open trade is never let go), luck, boostLeft,
-- progress (questProgress), onboarding, analytics, moments.
function HatchServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local rng = ctx.rng

	local fumble = Instance.new("RemoteEvent")
	fumble.Name = "EggFumble"
	fumble.Parent = ctx.remotes
	local lastFumble: { [Player]: number } = {}

	-- Per-zone eggs (#793): each egg rolls its own pets, with its own pity pool (none when
	-- the egg has nothing rarer than its commonest pets to promise).
	local eggs = {}
	for _, egg in Rules.eggs(Config) do
		local pity = Rules.pityPool(Config, egg.id)
		eggs[egg.id] = {
			egg = egg,
			pool = ctx.collectibles.new(Rules.eggPool(Config, egg.id)),
			pity = if #pity.rarities > 0 then ctx.collectibles.new(pity) else nil,
		}
	end

	-- `stormLuck` (#888): a free storm-egg hatch with that much extra luck.
	local function buy(
		player: Player,
		data: any,
		restricted: boolean,
		choice: string?,
		eggId: string,
		stormLuck: number?
	): boolean
		local hatcher = eggs[eggId]
		if not hatcher or not Rules.isUnlocked(Config, data, eggId) then
			return false -- an egg sells only in a zone the player owns
		end
		local boost = ctx.luck(player) -- lookups may yield: finish them before spending
		boost += if ctx.boostLeft(data, "luck") > 0 then 1 else 0 -- a claimed quest boost (#849)
		boost += if Rules.boostLeft(data, "luck", os.time()) > 0 then 1 else 0 -- 2× Luck 15m
		boost += stormLuck or 0
		local rolled: any = nil -- the egg roll's pet; nil for a chosen pet bought outright
		local id, cost = ctx.randomPolicy.purchase(
			restricted,
			hatcher.pool,
			-- A chosen pet's direct price stays on the egg's full cost; only a roll is ever cheap.
			if stormLuck then 0 else Rules.rollCost(Config, hatcher.egg, data, choice),
			choice,
			function()
				local pity = hatcher.pity
				local due = Rules.pityLeft(data, Config, eggId) == 1
				local pool = if pity and due then pity else hatcher.pool
				rolled = ctx.odds.roll(pool, boost, function()
					return rng:NextNumber()
				end)
				return rolled.id
			end
		)
		local hatched, why
		local zonesBefore = Rules.indexZones(Config, data) -- Critter Index funnel (#1177)
		if id then
			hatched, why = Rules.hatch(
				Config,
				ctx.economy,
				ctx.inventory,
				player,
				data,
				function()
					return id
				end,
				cost,
				function(uid)
					return ctx.held(player, uid)
				end
			)
		end
		ctx.inventorySync:FireClient(player, data.inventory)
		if not hatched and Rules.fumbles(why, lastFumble[player], os.clock()) then
			lastFumble[player] = os.clock()
			fumble:FireClient(player) -- funny fail: the egg wobbles and bonks, nothing is spent
		elseif hatched then
			if rolled then -- a chosen pet bought outright is not a roll: pity counts rolls
				Rules.afterRoll(Config, data, rolled.rarity, eggId)
				-- Each roll tags "<egg>:<count>", and the Goals board stamps that egg.
				player:SetAttribute("HatchedEgg", `{eggId}:{data.hatched or 0}`)
			end
			-- Social proof: every client's banner hears about a pull rarer than the commonest.
			require(script.RarePulls).announce({
				remote = ctx.rewardToast,
				rarities = Config.collection.rarities,
				analytics = ctx.analytics,
			}, player, Rules.hatchToast(Config, player.DisplayName, id))
			ctx.moments.mark("hatch", id, player)
			ctx.progress(player, data, "hatch", 1)
			ctx.onboarding.did(player, "HatchEgg")
			local zones = Rules.indexZones(Config, data)
			if zones > zonesBefore then -- this hatch filled a zone page of the Critter Index
				ctx.analytics.custom(player, "IndexZoneComplete", zones)
			end
		end
		return hatched ~= nil
	end

	local api = {}
	api.buy = buy
	api.eggs = eggs -- the HatchEgg remote's enum lists these ids
	function api.leave(player: Player)
		lastFumble[player] = nil
	end
	return api
end

return HatchServer
