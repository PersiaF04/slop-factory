--!strict
-- Heroic Critter Egg (#981) on the server: while the event runs, a code-built egg sells one
-- hatch for `egg.cost` or three for `egg.triple` of the event currency. Only earned currency
-- buys it, never Robux. Rolls use EventEgg's pity (data.eventPity), and each critter stores its
-- power (its multiplier x the best owned) on its inventory item. Deps are injected so specs run
-- under Lune; the odds are Config.event.egg, which clients read for the odds panel.
local CritterEgg = {}

CritterEgg.TEXT = { one = "Hatch for %s %s", three = "Hatch 3 for %s %s" }

export type Deps = {
	economy: any,
	inventory: any,
	on: () -> boolean, -- Rules.event for this place, now
	random: () -> number, -- server RNG in [0, 1)
	held: (player: any, uid: string) -> boolean, -- a pet in an open trade
	hatched: (player: any, data: any, id: string) -> (), -- toasts and quests, per critter
	sync: (player: any, data: any) -> (), -- the inventory copy, once per buy
	restricted: ((player: any) -> boolean)?, -- paid random items barred (the currency sells)
}

function CritterEgg.new(config: any, Rules: any, EventEgg: any, deps: Deps)
	local egg, currency = EventEgg.spec(config), config.event.currency
	local pityKey, hatchKey = Rules.eventKeys(config.event) -- this event's own counters
	local self = {}

	-- One hatch, or three (each charged its share of `triple`) when the player can afford the
	-- whole buy. A single hatch spends a banked questline hatch (data.eventHatches) before any
	-- currency. Returns the hatched critter ids; none outside the event.
	function self.hatch(player: any, data: any, triple: boolean): { string }
		local banked = not triple and (data[hatchKey] or 0) > 0
		local count, total = if triple then 3 else 1, if triple then egg.triple else egg.cost
		if banked then
			total = 0
		end
		local got = {}
		local barred = deps.restricted and deps.restricted(player)
		if barred or not deps.on() or not deps.economy:canAfford(data, currency, total) then
			return got
		end
		local share = total // count
		for index = 1, count do
			local critter, pity = EventEgg.hatch(egg, data[pityKey] or 0, deps.random)
			local power = EventEgg.power(critter, EventEgg.best(config, data))
			local price = if index == count then total - share * (count - 1) else share
			local uid = Rules.hatch(
				config,
				deps.economy,
				deps.inventory,
				player,
				data,
				function()
					return critter.id
				end,
				price,
				function(id)
					return deps.held(player, id)
				end,
				currency
			)
			if not uid then
				break
			end
			data[pityKey], data.inventory[uid].power = pity, power
			if banked then
				data[hatchKey] -= 1
			end
			table.insert(got, critter.id)
			deps.hatched(player, data, critter.id)
		end
		deps.sync(player, data)
		return got
	end

	-- The station: a pedestal and a striped egg with a hatch prompt and a hatch-3 prompt.
	local function build(at: CFrame, getData: (Player) -> any): Model
		local model = Instance.new("Model")
		model.Name = "HeroicCritterEgg"
		local function block(name: string, size: Vector3, offset: CFrame, colour: Color3): Part
			local piece = Instance.new("Part")
			piece.Name, piece.Size, piece.CFrame = name, size, at * offset
			piece.Anchored, piece.Color, piece.Parent = true, colour, model
			return piece
		end
		local base = block(
			"Pedestal",
			Vector3.new(1.5, 8, 8),
			CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(70, 50, 110)
		)
		base.Shape = Enum.PartType.Cylinder
		local shell =
			block("Egg", Vector3.new(5, 6.5, 5), CFrame.new(0, 4, 0), Color3.fromRGB(40, 90, 200))
		Instance.new("SpecialMesh", shell).MeshType = Enum.MeshType.Sphere
		local band = block(
			"Band",
			Vector3.new(0.8, 5.2, 5.2),
			CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(255, 200, 40)
		)
		band.Shape, band.Material = Enum.PartType.Cylinder, Enum.Material.Neon
		for index, triple in { false, true } do
			local prompt = Instance.new("ProximityPrompt")
			local price = Rules.abbreviate(if triple then egg.triple else egg.cost)
			prompt.ObjectText = egg.name
			prompt.ActionText = string.format(
				if triple then CritterEgg.TEXT.three else CritterEgg.TEXT.one,
				price,
				currency
			)
			prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 14
			if triple then
				prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.R, Enum.KeyCode.ButtonY
			end
			prompt.Parent = if index == 1 then shell else base
			prompt.Triggered:Connect(function(player)
				local data = getData(player)
				if data then
					self.hatch(player, data, triple)
				end
			end)
		end
		model.Parent = workspace
		return model
	end

	-- Every 2 s: the station stands on the first PatchworkChunk (the Patchwork Sky lane's),
	-- else at `beside()` (next to the hub's HatchStation), only while the event runs; players
	-- get an EventPity attribute (hatches left until the pity one) for the HUD.
	function self.run(players: Players, getData: (Player) -> any, beside: () -> CFrame?)
		local CollectionService = game:GetService("CollectionService")
		task.spawn(function()
			local station: Model?, on: BasePart? = nil, nil
			while true do
				local first = CollectionService:GetTagged("PatchworkChunk")[1]
				local chunk = if first and first:IsDescendantOf(workspace)
					then CritterEgg.spot(first)
					else nil
				local moved = (on and not on:IsDescendantOf(workspace)) or (chunk and not on)
				if station and (not deps.on() or moved) then
					station:Destroy()
					station = nil
				end
				local at = if chunk
					then chunk.CFrame * CFrame.new(0, chunk.Size.Y / 2 + 0.75, 0)
					else beside()
				if deps.on() and not station and at then
					station, on = build(at, getData), chunk
				end
				for _, player in players:GetPlayers() do
					local data = getData(player)
					player:SetAttribute(
						"EventPity",
						data and EventEgg.pityLeft(egg, data[pityKey] or 0)
					)
				end
				task.wait(2)
			end
		end)
	end

	return self
end

-- The part a PatchworkChunk Model's station stands on: its first Patch, a corner of the 3x3
-- quilt, clear of the Beacon in the middle. A tagged BasePart is its own spot.
function CritterEgg.spot(chunk: Instance): BasePart?
	local patch = if chunk:IsA("BasePart") then chunk else chunk:FindFirstChild("Patch")
	return if patch and patch:IsA("BasePart") then patch else nil
end

return CritterEgg
