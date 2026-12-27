-- Patchwork seams (#1311): every bridge across the fused world is dressed as a stitched seam.
local roblox = require("@lune/roblox")
local Seams = require("../templates/simulator/src/server/PatchworkSeams")

local BRIDGE = {
	a = "1_Hub",
	b = "2_Cliffs",
	from = { x = 10, y = 90, z = 300 },
	to = { x = 190, y = 96, z = 140 },
}
local WIDTH = 14

local function dress(salt: string): ({ any }, any)
	local into = roblox.Instance.new("Folder")
	local made = Seams.dress(BRIDGE, WIDTH, function(key: string): number
		local h = 0 -- a stand-in seeded unit: the same key, the same number
		for i = 1, #key do
			h = (h * 31 + string.byte(key, i) + #salt) % 9973
		end
		return h / 9973
	end, roblox, into)
	return made, into
end

-- The bridge's own frame: x across, y up, -z from the `from` rim toward the `to` rim.
local A = roblox.Vector3.new(BRIDGE.from.x, BRIDGE.from.y, BRIDGE.from.z)
local B = roblox.Vector3.new(BRIDGE.to.x, BRIDGE.to.y, BRIDGE.to.z)
local LOOK = (B - A).Unit
local SIDE = LOOK:Cross(roblox.Vector3.yAxis).Unit
local DECK = roblox.CFrame.fromMatrix(A, SIDE, SIDE:Cross(LOOK), -LOOK)
local LENGTH = (B - A).Magnitude

return function(t)
	t.test("a seam is plated, stitched, torn and adrift, and never solid", function()
		local made, into = dress("a")
		local count = {}
		for _, part in made do
			count[part.Name] = (count[part.Name] or 0) + 1
			t.expect(part.Parent == into and part.Anchored, `{part.Name} is placed`)
			t.expect(not part.CanCollide and not part.CanQuery, `{part.Name} is never underfoot`)
			t.expect(not part.CastShadow, `{part.Name} casts no shadow: cheap on a phone`)
		end
		local plates = math.floor((LENGTH - 4 - Seams.PLATE / 2) / Seams.PLATE) + 1
		t.expect(count.Plate == plates and count.Bolt == 2 * plates, `{count.Plate} plates`)
		local stitches = math.clamp(math.floor(LENGTH / Seams.STITCH), 2, Seams.MOST)
		t.expect(count.Thread == 2 * stitches, `a zigzag of {stitches} down each edge`)
		t.expect(count.Torn == 2 * Seams.TORN and count.Debris == Seams.DEBRIS, "torn and adrift")
	end)

	t.test("the thread zigzags down both edges, off the deck, and glows", function()
		local made = dress("a")
		for _, part in made do
			if part.Name == "Thread" then
				t.expect(part.Material.Name == "Neon" and part:HasTag("Pulse"), "a breathing glow")
				for _, z in { -0.5, 0.5 } do -- both ends of the thread
					local p = DECK:PointToObjectSpace(
						(part.CFrame * roblox.CFrame.new(0, 0, z * (part.Size.Z - 0.35))).Position
					)
					local x = math.abs(p.X)
					t.expect(
						x >= WIDTH / 2 - 1e-3 and x <= WIDTH / 2 + 3 + 1e-3,
						`on the edge: {x}`
					)
					t.expect(p.Z <= 1e-3 and p.Z >= -LENGTH - 1e-3, "from rim to rim")
				end
			end
		end
	end)

	t.test("torn ground hangs under the rims, and debris drifts clear below the deck", function()
		local made = dress("a")
		for _, part in made do
			local p = DECK:PointToObjectSpace(part.CFrame.Position)
			if part.Name == "Torn" then
				local rim = math.min(math.abs(p.Z), math.abs(p.Z + LENGTH))
				t.expect(p.Y < -3 and rim < 6, `under a rim: {p}`)
			elseif part.Name == "Debris" then
				t.expect(part:HasTag("Bob") and part:GetAttribute("amplitude") >= 1.5, "it bobs")
				t.expect(p.Y <= -12 + 1e-3 and math.abs(p.X) >= WIDTH / 2 + 10 - 1e-3, `clear: {p}`)
				t.expect(p.Z < 0 and p.Z > -LENGTH, "in the gap")
			end
		end
	end)

	t.test("the seed decides every seam: the same seed, the same seam", function()
		local a, b, c = dress("a"), dress("a"), dress("bb")
		local same, differs = true, false
		for i, part in a do
			same = same and part.CFrame == b[i].CFrame and part.Size == b[i].Size
			differs = differs or part.Size ~= c[i].Size
		end
		t.expect(same, "rebuilt the same")
		t.expect(differs, "another seed, other torn edges and debris")
	end)
end
