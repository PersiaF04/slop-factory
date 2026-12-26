--!strict
-- Server behaviours for tag-driven art maps (#777): a `WindLauncher` part flings the
-- player along a computed arc to its `WindTarget`. Everything injects so tests run
-- without physics; `mount` wires the real Touched signals.
local Arc = require("./Arc")
local Cleanup = require("../Cleanup")

local Behaviours = {}

Behaviours.COOLDOWN = 2 -- seconds between one player's launches
Behaviours.LAND_PAD = 1.5 -- extra seconds a fling stays "in flight" past the arc time
Behaviours.LAND_RADIUS = 8 -- studs from the target that still count as landing

-- The WindTarget matching a launcher's `target` attribute ("out:N" or "home:Z"): an
-- `id` match is exact; a `home` target matches the target's `home` attribute or id.
function Behaviours.resolveTarget(targets: { any }, target: string?): any?
	if type(target) ~= "string" or target == "" then
		return nil
	end
	local want = target :: string
	local home = string.match(want, "^home:(.+)$")
	for _, part in targets do
		local id = part:GetAttribute("id")
		if id == want or (home ~= nil and (part:GetAttribute("home") == home or id == home)) then
			return part
		end
	end
	return nil
end

type Options = {
	tags: any, -- getTagged(tag) -> { Instance }
	players: any,
	rbx: any?, -- Instance factory, for NoCollisionConstraint links
	data: ((player: any) -> { [string]: any }?)?, -- saves.get
	economy: any?,
	badges: any?,
	chestDelta: ((chest: any) -> { [string]: number })?,
	toast: ((player: any, text: string) -> ())?,
	unlocked: ((player: any, zone: number) -> boolean)?,
	now: (() -> number)?,
	delay: ((seconds: number, fn: () -> ()) -> ())?,
}

function Behaviours.start(options: Options)
	local now = options.now or os.clock
	local delay: (number, () -> ()) -> () = options.delay or (task.delay :: any)
	local cooldowns: { [any]: number } = {}
	local flying: { [any]: Arc.Point } = {}

	local function humanoidRoot(player: any): any?
		local character = player and player.Character
		return character and character:FindFirstChild("HumanoidRootPart")
	end

	local self = {}

	-- Fling `player` from `launcher` toward its WindTarget: velocity only, never a
	-- teleport — nothing for a client to spoof. False on cooldown or a missing target.
	function self.launch(player: any, launcher: any, targets: { any }?): boolean
		if (cooldowns[player] or 0) > now() then
			return false
		end
		local target = Behaviours.resolveTarget(
			targets or options.tags.getTagged("WindTarget"),
			launcher:GetAttribute("target")
		)
		local root = target and humanoidRoot(player)
		if not target or not root then
			return false
		end
		local seconds = Arc.flightSeconds(root.Position, target.Position)
		root.AssemblyLinearVelocity = Arc.launchVelocity(root.Position, target.Position, seconds)
		cooldowns[player] = now() + Behaviours.COOLDOWN
		flying[player] = target.Position
		delay(seconds + Behaviours.LAND_PAD, function()
			return self.validate(player)
		end)
		return true
	end

	-- Landing validation, run once the flight window closes: a character that arrives
	-- within the radius is stopped dead (no slide off the target); one that is not is
	-- left to physics — the fling itself was the only intervention.
	function self.validate(player: any): boolean
		local flight = flying[player]
		flying[player] = nil
		local root: any = flight and humanoidRoot(player)
		if not root then
			return false
		end
		if Arc.lands(root.Position, flight, Behaviours.LAND_RADIUS) then
			root.AssemblyLinearVelocity = { X = 0, Y = 0, Z = 0 }
			return true
		end
		return false
	end

	-- A SecretChest pays once per save (`chestDelta` applied through `economy`, told by
	-- `toast`); opening every chest on the map awards "explorer" when `badges` is wired.
	function self.open(player: any, chest: any): boolean
		local data: any, id = options.data and options.data(player), chest:GetAttribute("id")
		if not data or id == nil or (data.chests or {})[id] then
			return false
		end
		data.chests = data.chests or {}
		data.chests[id] = true
		if options.chestDelta and options.economy then
			options.economy:apply(player, data, options.chestDelta(chest))
		end
		if options.toast then
			options.toast(player, `Secret chest {id}!`)
		end
		local seen = 0
		for _ in data.chests do
			seen += 1
		end
		if options.badges and seen >= #options.tags.getTagged("SecretChest") then
			options.badges.award(player, data, "explorer")
		end
		return true
	end

	-- Reaching a Lookout awards its badge once; Badges.award dedupes on the save.
	function self.reach(player: any)
		local data = options.data and options.data(player)
		if data and options.badges then
			options.badges.award(player, data, "lookout")
		end
	end

	local opened: { [any]: { [any]: boolean } } = {}

	-- ZoneGate pass-through: each gate whose zone `unlocked(player, zone)` accepts gets a
	-- NoCollisionConstraint per character part and `Open<UserId>` for the client fade.
	function self.pass(player: any): { number }
		local zones = {}
		local unlocked: any = options.unlocked
		local character = unlocked and player.Character
		if not unlocked or not character then
			return zones
		end
		for _, gate in options.tags.getTagged("ZoneGate") do
			local zone = tonumber(gate:GetAttribute("zone"))
			opened[player] = opened[player] or {}
			if zone and not opened[player][gate] and unlocked(player, zone) then
				opened[player][gate] = true
				for _, piece in character:GetDescendants() do
					if piece:IsA("BasePart") then
						local link = options.rbx.Instance.new("NoCollisionConstraint")
						link.Part0, link.Part1, link.Parent = gate, piece, piece
					end
				end
				gate:SetAttribute(`Open{player.UserId}`, true)
				table.insert(zones, zone)
			end
		end
		return zones
	end

	local bag = Cleanup.new()

	-- Wire every tagged part's Touched; unmount drops the connections. The map is fully
	-- loaded server-side before mount runs, so a one-shot scan is enough.
	function self.mount()
		local function onTouch(tag: string, fn: (player: any, part: any) -> ())
			for _, part in options.tags.getTagged(tag) do
				bag:connect(part.Touched, function(hit)
					local player = hit
						and hit.Parent
						and options.players:GetPlayerFromCharacter(hit.Parent)
					if player then
						fn(player, part)
					end
				end)
			end
		end
		onTouch("WindLauncher", self.launch)
		onTouch("SecretChest", self.open)
		onTouch("Lookout", self.reach)
		onTouch("ZoneGate", self.pass)
		return self
	end
	function self.unmount()
		bag:clean()
	end
	return self
end

return Behaviours
