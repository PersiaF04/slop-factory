--!strict
-- The Swirling Sand-Portal (#1017): while the dune event runs (always in Dev) a sandstone ring
-- around a glowing spice swirl stands by the arcade bridge. Walking in, or its prompt, hops to
-- the event place once publish.eventPlaceIds.dune names it; until then it opens "soon", as the
-- AFK pad offers no hop without afkPlaceId. Deps are injected so specs run it.
local SandPortal = {}

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/Enum
	on: () -> boolean, -- Rules.event for the dune view, now
	placeId: number?, -- Rules.eventPlaceId(Config, "dune"); nil until the place exists
	teleport: (placeId: number, player: any) -> (),
	playerOf: (hit: any) -> any?, -- the player a touching part belongs to
}

local SAND, SWIRL = { 222, 176, 104 }, { 255, 140, 40 }
SandPortal.COOLDOWN = 5 -- seconds between one player's hop tries
SandPortal.SIDE, SandPortal.BACK = 14, 8 -- studs beside the bridge's line, and back from the rim

-- Where the portal stands on a round plaza of `radius` around `centre`: toward the bridge
-- (`heading`) but `BACK` studs inside the rim, and `SIDE` studs off the bridge's line, so its whole
-- ring stands over the floor and nobody crossing the bridge walks through it by accident.
function SandPortal.spot(centre: any, heading: any, radius: number): any
	local flat = math.sqrt(heading.X ^ 2 + heading.Z ^ 2)
	local hx, hz = heading.X / flat, heading.Z / flat
	local out = radius - SandPortal.BACK - SandPortal.SIDE
	return {
		X = centre.X + hx * out - hz * SandPortal.SIDE,
		Z = centre.Z + hz * out + hx * SandPortal.SIDE,
	}
end

function SandPortal.start(deps: Deps, at: any, into: any, text: any, clock: () -> number)
	local rbx = deps.rbx
	local v, cf = rbx.Vector3.new, rbx.CFrame.new
	local model = rbx.Instance.new("Model")
	model.Name = "SandPortal"
	local function part(name: string, size: any, where: any, rgb: { number }, material: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.Size, p.CFrame = name, true, false, size, where
		p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), material
		p.Parent = model
		return p
	end
	for i = 0, 11 do -- twelve sandstone blocks stand in a ring around the swirl
		local a = i * math.pi / 6
		local where = at * cf(math.cos(a) * 7, 8 + math.sin(a) * 7, 0) * rbx.CFrame.Angles(0, 0, a)
		part("Rim", v(3, 3.4, 2), where, SAND, rbx.Enum.Material.Sandstone)
	end
	local swirlAt = at * cf(0, 8, 0) * rbx.CFrame.Angles(0, math.pi / 2, 0)
	local swirl = part("Swirl", v(1, 12, 12), swirlAt, SWIRL, rbx.Enum.Material.Neon)
	swirl.Shape, swirl.Transparency = rbx.Enum.PartType.Cylinder, 0.25

	local tried: { [any]: number } = {}
	local function hop(player: any)
		local now = clock()
		if
			deps.placeId
			and deps.on()
			and now - (tried[player] or -math.huge) >= SandPortal.COOLDOWN
		then
			tried[player] = now
			deps.teleport(deps.placeId, player)
		end
	end
	local prompt = rbx.Instance.new("ProximityPrompt")
	prompt.ObjectText = text.portal
	prompt.ActionText = if deps.placeId then text.go else text.soon
	prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 14
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
	prompt.Triggered:Connect(hop)
	prompt.Parent = swirl
	swirl.Touched:Connect(function(hit)
		local player = deps.playerOf(hit)
		if player then
			hop(player)
		end
	end)

	local self = { model = model, prompt = prompt, hop = hop }
	-- Shown only while the event runs; init.server calls this every few seconds.
	function self.refresh()
		model.Parent = if deps.on() then into else nil
	end
	self.refresh()
	return self
end

return SandPortal
