-- Kite Workshop (#852): a Perfect Pull or a finished Sky Rings run may drop a part,
-- CraftKite names one part id per slot (a shiny one's with its mark) in Workshop.SLOTS
-- order, FlyKite flies one crafted kite — its bonus joins the gain stack as the `kite`
-- source; WorkshopSync mirrors the save's parts/kites copy on join and after each change.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
-- Shared rules live in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local Workshop = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Workshop)
	else require("../shared/Workshop")

local WorkshopServer = {}

-- ctx: Config, remote (the guarded intent helper), remotes (the sync folder).
-- Returns { dropPart, sync }: dropPart is called by gust pulls and ring runs, sync on join.
function WorkshopServer.start(ctx: any)
	local Config, remote = ctx.Config, ctx.remote

	-- Server -> client copy of the Kite Workshop's parts and crafted kites (#852).
	local workshopSync = Instance.new("RemoteEvent")
	workshopSync.Name, workshopSync.Parent = "WorkshopSync", ctx.remotes

	local partWeights = {} -- a Workshop part drops as often as its rarity hatches
	for _, rarity in Config.collection.rarities do
		partWeights[rarity.name] = rarity.weight
	end

	local api = {}

	-- A Perfect Pull or a finished Sky Rings run may drop a Workshop part
	-- (spec workshop.dropChance).
	function api.dropPart(player: Player, data: any)
		local part = Config.workshop
			and Workshop.drop(Config.workshop, partWeights, math.random(), math.random())
		if part then -- a rare one may come shiny, counted apart as its id plus Workshop.SHINY
			local shiny = Workshop.isShiny(Config.workshop, part, math.random())
			local id = if shiny then part.id .. Workshop.SHINY else part.id
			data.parts[id] = (data.parts[id] or 0) + 1
			workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
		end
	end

	-- CraftKite names one part id per slot (a shiny one's with its mark), in Workshop.SLOTS
	-- order; Workshop.craft checks ownership and spends the parts, then the save's copy is
	-- sent back.
	if Config.workshop then
		local ids, shiny = {}, (Config.workshop :: any).shiny -- optional: the template default has none
		for _, part in Config.workshop.parts do
			table.insert(ids, part.id)
			if shiny and table.find(shiny.rarities, part.rarity) then
				table.insert(ids, part.id .. Workshop.SHINY)
			end
		end
		local part = `enum({table.concat(ids, "|")})`
		remote("CraftKite", { part, part, part, part }, function(player, data, ...)
			local pick = {}
			for index, slot in Workshop.SLOTS do
				pick[slot] = select(index, ...)
			end
			if Workshop.craft(Config.workshop, data, pick) then
				workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
			end
		end)
		-- FlyKite flies one crafted kite; its bonus joins the gain stack as the `kite` source.
		remote("FlyKite", { "integer(1,1000)" }, function(player, data, index)
			if Workshop.fly(data, index) then
				workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
			end
		end)
	end

	function api.sync(player: Player, data: any)
		if Config.workshop then
			workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
		end
	end

	return api
end

return WorkshopServer
