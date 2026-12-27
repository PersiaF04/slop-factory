--!strict
-- Kite Dive's ring trail on the client (#1167): a level hoop of neon beads per ring, so the fall
-- goes down through it, where Skydive.path puts it from the dive's seed (the same path the
-- server judges). The next ring glows in the accent, the rest in paper, and a ring the server
-- counted goes. Drawing only: the client never claims a ring. Deps are injected for specs.
local DiveRings = {}

export type Deps = {
	rbx: any, -- Instance, Vector3, Color3, Enum
	spec: any, -- the dive spec (rings.radius)
	tokens: any, -- shared Theme.base
	world: any, -- where the hoops go (workspace)
}

DiveRings.BEADS = 14 -- beads in a hoop

function DiveRings.new(deps: Deps)
	local rbx, self = deps.rbx, {}
	local hoops: { any }, passed: { [number]: boolean } = {}, {}

	local function paint()
		local first = true
		for i, hoop in hoops do
			hoop.Parent = if passed[i] then nil else deps.world
			local ahead = first and not passed[i]
			first = first and not ahead
			local colour =
				rbx.Color3.fromHex(if ahead then deps.tokens.accent else deps.tokens.paper)
			for _, bead in hoop:GetChildren() do
				bead.Color = colour
			end
		end
	end

	-- A new trail: one hoop per centre in `path`.
	function self.show(path: { any })
		self.clear()
		local r = deps.spec.rings.radius
		for i, at in path do
			local hoop = rbx.Instance.new("Model")
			hoop.Name = `DiveRing{i}`
			for b = 1, DiveRings.BEADS do
				local a, bead = b / DiveRings.BEADS * 2 * math.pi, rbx.Instance.new("Part")
				bead.Shape, bead.Anchored, bead.CanCollide = rbx.Enum.PartType.Ball, true, false
				bead.CanQuery, bead.CanTouch, bead.CastShadow = false, false, false
				bead.Material, bead.Size = rbx.Enum.Material.Neon, rbx.Vector3.one * 1.6
				bead.Position =
					rbx.Vector3.new(at.x + math.cos(a) * r, at.y, at.z + math.sin(a) * r)
				bead.Parent = hoop
			end
			hoops[i] = hoop
		end
		paint()
	end

	-- DiveSync "ring": the server counted ring `i`.
	function self.pass(i: number)
		passed[i] = true
		paint()
	end

	function self.clear()
		for _, hoop in hoops do
			hoop:Destroy()
		end
		hoops, passed = {}, {}
	end
	return self
end

return DiveRings
