--!strict
-- The dune place (#1017): when publish.eventPlaceIds.dune names this server, init.server runs
-- Dune.start instead of the main world, as the AFK place runs Afk.start: The Endless Dune-Cloud,
-- the shared save, flat Cinnamon Spice for training in the wind-storms, the way home. `config`
-- is the dune view (Rules.eventView). Deps are injected so specs run it under Lune.
local DuneLoot = require("./DuneLoot")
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
	event: (name: string) -> any, -- a server -> client RemoteEvent under Remotes
	teleport: (placeId: number, player: Player) -> (),
	clock: () -> number,
	earned: ((player: Player, data: any, amount: number) -> ())?, -- earned Spice, for quests
	progress: ((player: Player, data: any, kind: string, amount: number) -> ())?, -- quest kinds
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
	-- Thermals and mesa chests: DuneSync tells the HUD what paid ("thermal"/"chest", amount).
	local sync = deps.event("DuneSync")
	local loot = DuneLoot.new({
		config = config,
		rules = deps.rules,
		thermals = DuneWorld.THERMALS,
		radius = DuneWorld.THERMAL_RADIUS,
		pay = pay,
		progress = deps.progress or function() end,
		notify = function(player, kind, amount)
			sync:FireClient(player, kind, amount)
		end,
	})
	for i, chest in world.chests do
		local prompt = rbx.Instance.new("ProximityPrompt")
		prompt.ObjectText, prompt.ActionText = deps.rules.DUNE_TEXT.mesa, deps.rules.DUNE_TEXT.open
		prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 12
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
		prompt.Triggered:Connect(function(player)
			local data = deps.saves.get(player)
			if data then
				loot.open(player, data, i)
			end
		end)
		prompt.Parent = chest
	end
	-- One poll of every player (init.server runs it each DuneLoot.POLL s; specs by hand).
	local function poll()
		for _, player in deps.players:GetPlayers() do
			local data, character = deps.saves.get(player), player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if data and root and humanoid then
				local airborne = humanoid.FloorMaterial == rbx.Enum.Material.Air
				loot.ride(player, data, root.Position, airborne, deps.clock())
			end
		end
	end

	deps.players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in deps.players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	deps.players.PlayerRemoving:Connect(function(player)
		lastTrain[player] = nil
		loot.forget(player)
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

	return { world = world, pay = pay, loot = loot, poll = poll }
end

return Dune
