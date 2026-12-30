-- MEGA HURRICANE (#888): the storm clock publishes HurricaneAt/HurricaneEnds; a storm lifts
-- everyone, adds its boost in gainOf and floats storm eggs over the spawn pad. A storm egg
-- is a free hatch of the player's best open egg at extra luck; a Robux product can start
-- the storm, so it is a paid random item: a restricted player gets Breeze instead.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local Hurricane = require("./Hurricane")

local HurricaneServer = {}

-- ctx: Config, rules, rbx, root (world.root), over (the spawn pad's CFrame), players,
-- workspace, saves, economy, gainOf, rush, policy, progress (questProgress), buy
-- (HatchServer's buy), rng. Returns the storm api, or nil when the spec has no hurricane.
function HurricaneServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local hurricane: any = Rules.hurricane(Config)
	if not hurricane then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Hurricane", ctx.root
	local floating, held = {}, {}
	local eggDeps = {
		restricted = function(player)
			return ctx.policy.restricted(player)
		end,
		breeze = function(player, data)
			local gain = ctx.gainOf(player, data) * Rules.STORM_EGG_TRAINS
			local grant = { currency = Config.train.currency, amount = gain, reason = "Gameplay" }
			if not ctx.economy:apply(player, data, grant) then
				return false
			end
			ctx.rush.earned(player, gain, os.time())
			ctx.progress(player, data, "earn", gain)
			return true
		end,
		hatch = function(player, data)
			local egg = Rules.eggFor(Config, Rules.bestZone(Config, data), function(zoneId)
				return Rules.isUnlocked(Config, data, zoneId)
			end)
			return ctx.buy(player, data, false, nil, egg.id, hurricane.luck)
		end,
		near = function(player, egg) -- the server's own check, never the touch alone
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return root ~= nil and (root.Position - egg.Position).Magnitude <= 12
		end,
	}
	local storm = Hurricane.new(Config, Rules, {
		roll = function()
			return ctx.rng:NextNumber()
		end,
		publish = function(at, ends)
			ctx.workspace:SetAttribute("HurricaneAt", at)
			ctx.workspace:SetAttribute("HurricaneEnds", ends)
		end,
		start = function()
			for _, player in ctx.players:GetPlayers() do
				local character = player.Character
				if character and character:FindFirstChild("HumanoidRootPart") then
					character:PivotTo(character:GetPivot() + Vector3.new(0, hurricane.lift, 0))
				end
			end
			floating, held =
				Hurricane.eggs(ctx.rbx, folder, ctx.over, hurricane.eggs, hurricane.lift), {}
			for _, egg in floating do
				egg.Touched:Connect(function(hit)
					local player = hit
						and hit.Parent
						and ctx.players:GetPlayerFromCharacter(hit.Parent)
					local data = player and ctx.saves.get(player)
					if data then
						Hurricane.collect(egg, player, data, eggDeps, held)
					end
				end)
			end
		end,
		finish = function()
			folder:ClearAllChildren()
			floating = {}
		end,
	}, os.time())
	task.spawn(function()
		while true do
			storm.tick(os.time())
			if storm.on then -- the eggs sink toward the pad over the storm
				Hurricane.drift(
					ctx.rbx,
					floating,
					ctx.over,
					hurricane.lift,
					hurricane.lasts,
					os.time() - storm.at()
				)
			end
			task.wait(1)
		end
	end)
	return storm
end

return HurricaneServer
