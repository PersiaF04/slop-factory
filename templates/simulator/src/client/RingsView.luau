-- Sky Rings (#852 lane D, spec rings): the open trail's rings, drawn locally above the train pad
-- from the shared clock, seed and anchor (SkyRings.spot, where the server judges them). Flying the
-- kite (a game's `KiteAt` attribute, else the character) through the next ring sends PassRing
-- once; the server checks it and pays the shower. The next ring glows in the accent colour.
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Simulator.Config)
local SkyRings = require(ReplicatedStorage.Simulator.SkyRings)

local RingsView = {}

function RingsView.mount(env: any)
	if not Config.rings then
		return
	end
	local remotes, player, palette = env.remotes, env.player, env.palette
	require(script.Parent.RingsTutor).mount(env, remotes) -- the guided first trail (#1756 G4)
	local spec, beads = Config.rings, 12
	local passRing = remotes:WaitForChild("PassRing") :: RemoteEvent
	local hoops, run, shown = {}, { trail = -1, next = 1 }, nil :: number?
	for i = 1, spec.count do
		local hoop = Instance.new("Model")
		hoop.Name = `SkyRing{i}`
		for _ = 1, beads do
			local bead = Instance.new("Part")
			bead.Shape, bead.Anchored, bead.CanCollide, bead.CanQuery =
				Enum.PartType.Ball, true, false, false
			bead.CastShadow, bead.Material, bead.Size = false, Enum.Material.Neon, Vector3.one * 1.2
			bead.Parent = hoop
		end
		hoops[i] = hoop
	end
	local function paintHoops(n: number)
		for i, hoop in hoops do
			hoop.Parent = if run.trail == n and i < run.next then nil else workspace
			local colour = if i == run.next
				then Color3.fromHex(palette.accent)
				else Color3.new(1, 1, 1)
			for _, bead in hoop:GetChildren() do
				(bead :: BasePart).Color = colour
			end
		end
	end
	game:GetService("RunService").RenderStepped:Connect(function()
		local seed, at = workspace:GetAttribute("RingSeed"), workspace:GetAttribute("RingAnchor")
		local n = SkyRings.trail(spec, workspace:GetServerTimeNow())
		if not (seed and at and n) then
			for _, hoop in hoops do
				hoop.Parent = nil
			end
			shown = nil
			return
		end
		local anchor = { x = at.X, y = at.Y, z = at.Z }
		if shown ~= n then -- a new trail: place its rings once, each facing along the trail
			shown, run.trail, run.next = n, n, 1
			for i, hoop in hoops do
				local spot = SkyRings.spot(spec, anchor, n, i, seed)
				for b, bead in hoop:GetChildren() do
					local a = b / beads * 2 * math.pi
					local part, ring = bead :: BasePart, Vector3.new(0, math.cos(a), math.sin(a))
					part.Position = Vector3.new(spot.x, spot.y, spot.z) + ring * spec.radius
				end
			end
			paintHoops(n)
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local kite = player:GetAttribute("KiteAt") or (root and (root :: BasePart).Position)
		local wide = player:GetAttribute("RingPractice")
		local through = kite and SkyRings.flyBy(spec, run, n, kite, anchor, seed, wide)
		if through then
			passRing:FireServer(through)
			paintHoops(n)
		end
	end)
end

return RingsView
