--!strict
-- Patchwork seams (#1311): the dressing on each of the fused world's bridges, so every seam
-- reads as a stitch where one world was sewn to the next. Iron plates bolted across the deck,
-- glowing thread running a zigzag stitch down both edges, torn chunks of ground hanging off
-- the rims, and debris drifting in the gap below. Seeded from the event (every server builds
-- the same seams); none of it is solid, so the deck is the only thing underfoot. The client
-- Animator bobs the debris (Bob) and breathes the thread (Pulse).
local Seams = {}

Seams.PLATE = 24 -- studs between the iron plates bolted across a deck
Seams.STITCH = 12 -- studs per zigzag stitch along each edge
Seams.MOST = 16 -- stitches per edge at most: a long bridge stretches them, the count holds
Seams.TORN = 3 -- torn chunks under each rim
Seams.DEBRIS = 4 -- drifting chunks in each gap
Seams.IRON, Seams.BOLT = { 92, 96, 108 }, { 200, 204, 214 }
Seams.ROCK = { { 120, 108, 102 }, { 96, 84, 80 }, { 140, 128, 112 } }
Seams.THREAD = { { 120, 255, 140 }, { 190, 90, 255 } } -- the Patchwork's two neon threads

-- Dresses one bridge (`from`/`to` its rims, `width` its deck) into `into`. `unit(key)` is the
-- event's seeded number in [0, 1). Returns the parts it made.
function Seams.dress(bridge: any, width: number, unit: (string) -> number, rbx: any, into: any)
	local v, cf, M = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum.Material
	local a = v(bridge.from.x, bridge.from.y, bridge.from.z)
	local b = v(bridge.to.x, bridge.to.y, bridge.to.z)
	local look, length = (b - a).Unit, (b - a).Magnitude
	local side = look:Cross(rbx.Vector3.yAxis).Unit
	local deck = rbx.CFrame.fromMatrix(a, side, side:Cross(look), -look) -- at the `from` rim
	local made = {}
	local function piece(name: string, size: any, at: any, c: { number }, m: any): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanQuery = name, true, false, false
		part.CastShadow, part.Size, part.CFrame, part.Material = false, size, at, m
		part.Color, part.Parent = rbx.Color3.fromRGB(c[1], c[2], c[3]), into
		table.insert(made, part)
		return part
	end
	-- iron plates across the deck, each held by a bolt at both ends
	for d = Seams.PLATE / 2, length - 4, Seams.PLATE do
		local at = deck * cf(0, 0.1, -d)
		piece("Plate", v(width + 0.4, 0.4, 2.4), at, Seams.IRON, M.CorrodedMetal)
		for _, x in { -1, 1 } do
			local bolt =
				piece("Bolt", v(1, 1, 1), at * cf(x * width / 2, 0.3, 0), Seams.BOLT, M.Metal)
			bolt.Shape = rbx.Enum.PartType.Ball
		end
	end
	-- a zigzag of glowing thread down each edge, from the deck's lip to a hand's width out
	local stitches = math.clamp(math.floor(length / Seams.STITCH), 2, Seams.MOST)
	for _, x in { -1, 1 } do
		for k = 1, stitches do
			local inner, outer = x * width / 2, x * (width / 2 + 3)
			local p = deck
				* v(if k % 2 == 1 then inner else outer, 0.6, -length * (k - 1) / stitches)
			local q = deck * v(if k % 2 == 1 then outer else inner, 0.6, -length * k / stitches)
			local thread = piece(
				"Thread",
				v(0.35, 0.35, (q - p).Magnitude + 0.35),
				rbx.CFrame.fromMatrix((p + q) / 2, side, side:Cross((q - p).Unit), -(q - p).Unit),
				Seams.THREAD[k % 2 + 1],
				M.Neon
			)
			thread:AddTag("Pulse")
			thread:SetAttribute("low", 0)
			thread:SetAttribute("high", 0.35)
		end
	end
	-- torn ground hanging under each rim, jagged and tipped out over the gap
	for e, rim in { deck, deck * cf(0, 0, -length) * rbx.CFrame.Angles(0, math.pi, 0) } do
		for k = 1, Seams.TORN do
			local r = unit(`torn/{e}/{k}`)
			local size = v(6 + r * 8, 8 + r * 10, 4 + r * 4)
			local at = rim
				* cf((k - (Seams.TORN + 1) / 2) * width / 2, -size.Y / 2 - 1, -2)
				* rbx.CFrame.Angles(math.rad(12 + r * 18), r * 2, math.rad((r - 0.5) * 30))
			piece("Torn", size, at, Seams.ROCK[(k + e) % #Seams.ROCK + 1], M.Slate)
		end
	end
	-- debris adrift in the gap: below the deck, off to either side
	for k = 1, Seams.DEBRIS do
		local r, s = unit(`debris/{k}`), unit(`debris/{k}/side`)
		local along = length * (0.2 + 0.6 * (k - 0.5) / Seams.DEBRIS)
		local out = (if k % 2 == 0 then 1 else -1) * (width / 2 + 10 + s * 30)
		local at = deck * cf(out, -12 - r * 28, -along) * rbx.CFrame.Angles(r * 6, s * 6, r * 3)
		local chunk =
			piece("Debris", v(4 + r * 8, 3 + s * 6, 4 + s * 8), at, Seams.ROCK[k % 3 + 1], M.Slate)
		chunk:AddTag("Bob")
		chunk:SetAttribute("amplitude", 1.5 + r * 2.5)
		chunk:SetAttribute("phase", s * 6.28)
	end
	return made
end

return Seams
