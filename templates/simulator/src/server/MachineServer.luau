-- The fuse machine and enchant altar (#888): FuseCritter takes `count` same-critter uids,
-- rolls a form and pays Shards over FuseSync; EnchantCritter stamps one enchant per critter,
-- charged in those shards, over EnchantSync. Pets held in an open trade can't be consumed.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local MachineServer = {}

-- ctx: Config, rules, remote (the guarded intent helper), remotes (the sync folder),
-- economy, inventory, inventorySync, rng, escrowed (TradeServer's held-in-trade check).
function MachineServer.start(ctx: any)
	local Config, Rules, remote = ctx.Config, ctx.rules, ctx.remote
	local economy, inventory = ctx.economy, ctx.inventory

	-- Fuse machine (#888): Rules check, the server moves the save; the panel animates off
	-- FuseSync. `fuse` is optional in the spec, so read it untyped (the CI sample Config
	-- lacks it).
	local fuseSpec = (Config :: any).fuse
	if fuseSpec then
		local fuseSync = Instance.new("RemoteEvent")
		fuseSync.Name, fuseSync.Parent = "FuseSync", ctx.remotes
		local uids = table.create(fuseSpec.count, "string(0,16)")
		remote("FuseCritter", uids, function(player, data, ...)
			local ok, form = Rules.fuseCritter(
				Config,
				economy,
				inventory,
				player,
				data,
				{ ... },
				function()
					return ctx.rng:NextNumber()
				end,
				function(uid)
					return ctx.escrowed(player, uid) -- an offered pet can't be consumed
				end
			)
			if ok then
				ctx.inventorySync:FireClient(player, data.inventory)
				fuseSync:FireClient(player, { form = form, shards = fuseSpec.shards or 0 })
			end
		end)
	end

	-- Enchant altar (#888): one enchant per critter, charged in the fuse's Shards.
	local enchantSpec = (Config :: any).enchant
	if enchantSpec then
		local enchantSync = Instance.new("RemoteEvent")
		enchantSync.Name, enchantSync.Parent = "EnchantSync", ctx.remotes
		local enchantIds = {}
		for _, enchant in enchantSpec.enchants do
			table.insert(enchantIds, enchant.id)
		end
		remote(
			"EnchantCritter",
			{ "string(0,16)", `enum({table.concat(enchantIds, "|")})` },
			function(player, data, uid, enchantId)
				if
					Rules.enchantCritter(Config, economy, player, data, uid, enchantId, function(u)
						return ctx.escrowed(player, u) -- an offered pet can't be stamped
					end)
				then
					ctx.inventorySync:FireClient(player, data.inventory)
					enchantSync:FireClient(player, { enchant = enchantId })
				end
			end
		)
	end
end

return MachineServer
