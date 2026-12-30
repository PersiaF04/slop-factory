-- Spawn perks (#888, spec `spawn`): the glowing 2x Breeze orb on the spawn pad and the 2x Luck
-- potion stand beside it. The orb pays on touch (its cooldown is per player, so it always
-- glows); the potion pours through a ProximityPrompt, since a refill spends Gems. Every rule
-- is Rules.takeOrb / Rules.drinkPotion; `deps.taken(player, kind)` lets the server react.
local SpawnPerks = {}

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	data: (player: any) -> any?,
	economy: any,
	player: (hit: any) -> any?, -- the Player a touching part belongs to
	now: () -> number,
	taken: (player: any, kind: string) -> (),
}

SpawnPerks.OFFSET = { orb = { 0, 6, -8 }, potion = { 8, 0, -8 } } -- studs from the spawn pad

-- Builds the orb and the stand around `spawn` (a CFrame) under `parent`; returns both parts.
function SpawnPerks.build(config: any, rules: any, rbx: any, parent: any, spawn: any): any
	local perks, v = rules.spawnPerks(config), rbx.Vector3.new
	local folder = rbx.Instance.new("Model")
	folder.Name, folder.Parent = "SpawnPerks", parent
	local function part(name: string, size: any, offset: { number }, colour: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size = name, true, size
		p.CFrame = spawn * rbx.CFrame.new(offset[1], offset[2], offset[3])
		p.Color, p.Material = colour, rbx.Enum.Material.Neon
		p.Parent = folder
		return p
	end
	local orb =
		part("BreezeOrb", v(4, 4, 4), SpawnPerks.OFFSET.orb, rbx.Color3.fromRGB(120, 220, 255))
	orb.Shape, orb.CanCollide = rbx.Enum.PartType.Ball, false
	local light = rbx.Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Parent = 16, 3, orb.Color, orb
	light:AddTag("WorldFx") -- Lite drops the orb's glow client-side
	local o = SpawnPerks.OFFSET.potion
	local stand = part(
		"PotionStand",
		v(4, 3, 4),
		{ o[1], o[2] + 1.5, o[3] },
		rbx.Color3.fromRGB(150, 110, 70)
	)
	stand.Material = rbx.Enum.Material.Wood
	local bottle = part(
		"LuckPotion",
		v(1.5, 2.5, 1.5),
		{ o[1], o[2] + 4.25, o[3] },
		rbx.Color3.fromRGB(120, 255, 140)
	)
	bottle.CanCollide = false
	local prompt = rbx.Instance.new("ProximityPrompt")
	local refill = perks.potion.refill -- one prompt serves everyone, so it names both prices
	prompt.ObjectText =
		string.format(rules.SPAWN_TEXT.price, perks.potion.name, refill.amount, refill.currency)
	prompt.ActionText = rules.SPAWN_TEXT.drink
	prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 12
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
	prompt.Parent = stand
	return { model = folder, orb = orb, stand = stand, prompt = prompt }
end

-- Wires the built pieces: a touched orb grants its boost, a triggered prompt pours a potion.
function SpawnPerks.wire(config: any, rules: any, built: any, deps: Deps)
	built.orb.Touched:Connect(function(hit)
		local player = deps.player(hit)
		local data = player and deps.data(player)
		if data and rules.takeOrb(config, data, deps.now()) then
			deps.taken(player, "orb")
		end
	end)
	built.prompt.Triggered:Connect(function(player)
		local data = deps.data(player)
		if data and rules.drinkPotion(config, deps.economy, player, data, deps.now()) then
			deps.taken(player, "potion")
		end
	end)
end

return SpawnPerks
