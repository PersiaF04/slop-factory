-- Redeem codes and the group card (#843, #1211): the RedeemCode RemoteFunction — attempts
-- are rate-limited even when they fail, Rules.redeem decides, the server grants — the
-- CodesFunnel steps and the optional ClaimGroupReward mount. Moved out of
-- init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
-- CodeDesk lives in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local CodeDesk = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CodeDesk)
	else require("../shared/CodeDesk")
local GroupReward = require("./GroupReward")

local CodeServer = {}

-- ctx: Config, rules, rateLimit (RateLimit), limiters (forgotten on leave), text (Text), remote (the guarded intent
-- helper), remotes, saves, economy, inventory, inventorySync, analytics.
function CodeServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local saves, economy, analytics = ctx.saves, ctx.economy, ctx.analytics

	local redeemCode = Instance.new("RemoteFunction")
	redeemCode.Name, redeemCode.Parent = "RedeemCode", ctx.remotes
	local codeLimit = ctx.rateLimit.new(Rules.CODE_ATTEMPTS, 1 / Rules.CODE_WINDOW)
	table.insert(ctx.limiters, codeLimit)
	local codeText = ctx.text.new()
	redeemCode.OnServerInvoke = function(player, input)
		local data = saves.get(player)
		if not data or not codeLimit:allow(player.UserId) then
			return { ok = false, kind = "slow", message = "Slow down — try again soon." }
		end
		-- A RemoteFunction's argument has no Remote.schema; bound it before Rules.redeem and the
		-- chat filter see it (CodeDesk.MAX_LEN is a typed code's longest form).
		if type(input) ~= "string" or #input > CodeDesk.MAX_LEN then
			return { ok = false, kind = "unknown", message = "That code doesn't work here." }
		end
		local result = Rules.redeem(Config, data, input, os.time())
		local reward = result.reward
		if result.ok and reward.currency then
			economy:apply(
				player,
				data,
				{ currency = reward.currency, amount = reward.amount, reason = "Code" }
			)
			local balance = economy:balance(data, reward.currency)
			analytics.economy(player, "Source", reward.currency, reward.amount, balance, "Code")
		elseif result.ok then
			ctx.inventory:add(data, reward.pet)
			ctx.inventorySync:FireClient(player, data.inventory)
		end
		local shown = nil
		if result.ok then
			analytics.custom(player, "CodeRedeemed", 1)
			-- The reply echoes the typed code back to its typist, so it is filtered for them.
			local text, filtered = codeText.forUser(tostring(input), player.UserId, player.UserId)
			if filtered and text ~= "" then
				result.message, shown = `{text} accepted!`, text
			end
		else
			analytics.custom(player, "CodeRejected", 1)
		end
		-- `kind` and the filtered `code` are what the Codes panel reads (CodeDesk.verdict).
		return {
			ok = result.ok,
			message = result.message,
			kind = result.kind,
			code = shown,
			reward = reward,
		}
	end
	-- The Codes panel's funnel (#1211): opened, and the group card's join prompt.
	ctx.remote("CodesFunnel", { "enum(open|join)" }, function(player, _, step)
		if step == "join" then
			analytics.custom(player, "GroupJoinPrompted", 1)
		else
			analytics.custom(player, "CodesOpened", 1)
		end
	end)

	-- The group card (#1211): ClaimGroupReward pays members once, when a group is set.
	local groupReward: any = nil
	local spec = Config.social and (Config.social :: any).groupReward
	local owner = if game.CreatorType == Enum.CreatorType.Group then "Group" else "User"
	local groupId = CodeDesk.groupId(spec, owner, game.CreatorId)
	if groupId then
		groupReward = GroupReward.mount({
			spec = spec,
			groupId = groupId,
			desk = CodeDesk,
			remotes = ctx.remotes,
			Instance = Instance,
			groups = game:GetService("GroupService"),
			data = saves.get,
			economy = economy,
			analytics = analytics,
			RateLimit = ctx.rateLimit,
			wait = task.wait,
		})
		table.insert(ctx.limiters, groupReward.limiter)
	end

	return {
		join = function(player: Player, data: any)
			if groupReward then
				groupReward.join(player, data)
			end
		end,
	}
end

return CodeServer
