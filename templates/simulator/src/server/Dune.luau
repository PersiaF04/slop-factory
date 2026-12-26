--!strict
-- The dune place (#1017): when publish.eventPlaceIds.dune names this server, init.server runs
-- Dune.start instead of the main world, as the AFK place runs Afk.start: The Endless Dune-Cloud,
-- the shared save, flat Cinnamon Spice for training in the wind-storms, the way home. `config`
-- is the dune view (Rules.eventView). Deps are injected so specs run it under Lune.
local DuneWorld = require("./DuneWorld")

local Dune = {}

export type Deps = {
	config: any,
	rules: any,
	rbx: any,
	workspace: any,
	lighting: any,
	players: any, -- the Players service
	saves: any,
	economy: any,
	eventKites: any, -- the EventKites module, for the owned-kites attribute
	remote: (name: string, schema: { any }, handler: (Player, any, ...any) -> ()) -> (),
	teleport: (placeId: number, player: Player) -> (),
	clock: () -> number,
	earned: ((player: Player, data: any, amount: number) -> ())?, -- earned Spice, for quests
}

function Dune.start(deps: Deps): any
	local config, rbx = deps.config, deps.rbx
	local event = config.event
	local world = DuneWorld.build(rbx, deps.workspace, deps.lighting)
	local lastTrain: { [Player]: number } = {}

	-- Earned Spice: one economy grant, then the earnEvent hook (quests count earnings only).
	local function pay(player: Player, data: any, amount: number, reason: string): boolean
		local grant = { currency = event.currency, amount = amount, reason = reason }
		if amount <= 0 or not deps.economy:apply(player, data, grant) then
			return false
		end
		if deps.earned then
			deps.earned(player, data, amount)
		end
		return true
	end

	local function onPlayerAdded(player: Player)
		local data = deps.saves.load(player)
		if not data then
			return
		end
		local stats = rbx.Instance.new("Folder")
		stats.Name = "leaderstats"
		for _, currency in config.currencies do
			local value = rbx.Instance.new("IntValue")
			value.Name, value.Value = currency, deps.economy:balance(data, currency)
			value.Parent = stats
		end
		stats.Parent = player
		-- The kite client flies by these, as in the main game.
		player:SetAttribute("Upgrade", data.upgrade)
		player:SetAttribute("Rebirths", data.rebirths)
		player:SetAttribute("EventKite", data.eventKite)
		player:SetAttribute("EventKites", deps.eventKites.owned(config, data))
		player:SetAttribute("EventTitle", data.eventTitle)
		player:SetAttribute("EventHat", data.eventHat)
	end
	deps.players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in deps.players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	deps.players.PlayerRemoving:Connect(function(player)
		lastTrain[player] = nil
		deps.saves.release(player)
	end)

	-- Training in the wind-storms: flat `earn.perTap` Spice a tap, at most one per train cooldown.
	deps.remote("DuneTrain", {}, function(player, data)
		local now = deps.clock()
		if now - (lastTrain[player] or -math.huge) >= config.train.cooldown then
			lastTrain[player] = now
			pay(player, data, (event.earn or {}).perTap or 1, "Gameplay")
		end
	end)
	-- Back to the start place, as the AFK island's way home.
	deps.remote("DuneBack", {}, function(player, _data)
		if config.publish then
			deps.teleport(config.publish.livePlaceId, player)
		end
	end)

	return { world = world, pay = pay }
end

return Dune
