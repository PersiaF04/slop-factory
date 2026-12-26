-- Patchwork Sky (#981): the event's world plan is seeded, bounded, walkable and undoable.
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local CONFIG = {
	publish = { devPlaceId = 7, livePlaceId = 8 },
	event = { id = "tempest", currency = "Static", starts = 1000, ends = 2000, devAlways = true },
}
local NODES = {
	{ name = "Arcade", at = { x = 500, y = 100, z = 500 }, fixed = true },
	{ name = "1_Hub", at = { x = 0, y = 100, z = 300 } },
	{ name = "2_Cliffs", at = { x = 833, y = 150, z = -231 } },
	{ name = "3_Peak", at = { x = 2168, y = 235, z = 72 } },
}

return function(t)
	t.test("no event, no window or no islands: nothing changes", function()
		t.expect(Patchwork.plan({}, Rules, 1500, 8, NODES) == nil, "no event block")
		t.expect(Patchwork.plan(CONFIG, Rules, 500, 8, NODES) == nil, "before the window")
		t.expect(Patchwork.plan(CONFIG, Rules, 1500, 8, {}) == nil, "no hand-built islands")
		t.expect(Patchwork.plan(CONFIG, Rules, 99999, 7, NODES) ~= nil, "always on in Dev")
	end)

	t.test("the plan is deterministic and stays inside its bounds", function()
		local a = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		local b = Patchwork.plan(CONFIG, Rules, 1600, 8, NODES)
		t.expect(a.islands.Arcade == nil, "a fixed node never moves")
		for name, move in a.islands do
			local other = b.islands[name]
			t.expect(move.lift == other.lift and move.tilt.x == other.tilt.x, `{name} is seeded`)
			t.expect(math.abs(move.lift) <= 20, `{name} lift {move.lift}`)
			t.expect(math.abs(move.tilt.x) <= 10 and math.abs(move.tilt.z) <= 10, `{name} tilt`)
		end
		t.expect(a.islands["1_Hub"].lift ~= a.islands["2_Cliffs"].lift, "each its own lift")
	end)

	t.test("seams zigzag between neighbours and meet each island's moved anchor", function()
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		t.expect(#plan.seams == 3, "one seam per neighbouring pair")
		local seam = plan.seams[2]
		local hub, cliffs = plan.islands["1_Hub"], plan.islands["2_Cliffs"]
		t.expect(#seam == Patchwork.SEGMENTS + 1, "a corner per plank end")
		t.expect(seam[1].x == 0 and seam[1].y == 100 + hub.lift, "starts on the hub")
		t.expect(seam[#seam].y == 150 + cliffs.lift, "ends on the cliffs")
		t.expect(plan.seams[1][1].y == 100, "the arcade end stays put")
		t.expect(#plan.chunks == 5 and plan.chunks[1].at == seam[3], "chunks on the hub's seam")
		t.expect(plan.fortress.y == 260 and plan.fortress.z == 300, "the keep floats over the hub")
		for k = 2, #seam do
			local dy = seam[k].y - seam[k - 1].y
			t.expect(math.abs(dy) < 10, "every plank is a gentle slope")
		end
	end)

	t.test("the watcher transforms once, then restores exactly when the event ends", function()
		local parts = { { CFrame = 1 }, { CFrame = 2 } }
		local built = 0
		local watch = Patchwork.watch(CONFIG, Rules, 8, {
			nodes = function()
				return NODES
			end,
			apply = function(_plan)
				built += 1
				local undo = Patchwork.save(parts, { "CFrame" })
				parts[1].CFrame, parts[2].CFrame = 10, 20
				return undo
			end,
		})
		watch.tick(500)
		t.expect(built == 0 and not watch.on(), "waits for the window")
		watch.tick(1500)
		watch.tick(1530)
		t.expect(built == 1 and watch.on() and parts[1].CFrame == 10, "transforms once")
		watch.tick(2000)
		t.expect(not watch.on() and parts[1].CFrame == 1 and parts[2].CFrame == 2, "restored")
	end)

	t.test("apply tilts each island about its anchor, stitches it, and undoes exactly", function()
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		local models, parts, before = {}, {}, {}
		for _, node in NODES do
			if not node.fixed then
				local model = roblox.Instance.new("Model")
				local part = roblox.Instance.new("Part")
				part.CFrame = roblox.CFrame.new(node.at.x + 30, node.at.y, node.at.z)
				part.Parent, models[node.name] = model, model
				table.insert(parts, part)
				table.insert(before, part.CFrame)
			end
		end
		local world, lighting = roblox.Instance.new("Folder"), roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		local undo = Patchwork.apply(plan, models, roblox, lighting, world)
		local hub, moved = plan.islands["1_Hub"], parts[1].CFrame
		t.expect(moved ~= before[1], "the hub's part moved")
		local reach = (moved.Position - roblox.Vector3.new(0, 100 + hub.lift, 300)).Magnitude
		t.expect(math.abs(reach - 30) < 1e-3, "it turned about the hub's anchor")
		local planks = world.PatchworkSky:GetChildren()
		local seams = {}
		for _, plank in planks do
			if plank.Name == "Seam" then
				table.insert(seams, plank)
			end
		end
		t.expect(#seams == #plan.seams * Patchwork.SEGMENTS, `{#seams} seam planks`)
		t.expect(seams[1].Anchored and seams[1].CanCollide, "seams are walkable")
		local fortress = world.PatchworkSky.SovereignFortress
		t.expect(fortress:HasTag("SovereignFortress") and fortress:FindFirstChild("Saucepan"))
		t.expect(fortress.Deck.Material == roblox.Enum.Material.DiamondPlate, "riveted plate")
		t.expect(
			fortress.WorldPivot.Position == roblox.Vector3.new(0, 264, 300),
			"raid on the deck"
		)
		local kinds, materials = {}, {}
		for _, chunk in world.PatchworkSky:GetChildren() do
			if chunk:HasTag("PatchworkChunk") then
				t.expect(chunk:FindFirstChild("Beacon") ~= nil, "every chunk has a Beacon")
				kinds[chunk:GetAttribute("kind")] = true
				materials[chunk:FindFirstChild("Patch").Material.Name] = true
			end
		end
		t.expect(kinds.Checker and kinds.Lava and kinds.Ice and kinds.Candy and kinds.Quilt)
		t.expect(materials.CrackedLava and materials.Ice and materials.Fabric, "mismatched")
		undo()
		for i, part in parts do
			t.expect(part.CFrame == before[i], `part {i} back exactly`)
		end
		t.expect(world:FindFirstChild("PatchworkSky") == nil, "the stitches are gone")
		t.expect(lighting.ClockTime == 14 and #lighting:GetChildren() == 0, "the day is back")
	end)

	t.test("the storm swaps the sky's own Atmosphere and grade, then restores them", function()
		local plan = { islands = {}, seams = {}, chunks = {}, fortress = Patchwork.FORTRESS }
		local lighting, air = roblox.Instance.new("Lighting"), roblox.Instance.new("Atmosphere")
		lighting.ClockTime, lighting.Brightness, air.Density, air.Haze, air.Glare =
			14, 3, 0.25, 1, 0
		air.Color, air.Decay, air.Parent =
			roblox.Color3.new(1, 1, 1), roblox.Color3.new(0, 0, 1), lighting
		local undo = Patchwork.apply(plan, {}, roblox, lighting, roblox.Instance.new("Folder"))
		t.expect(lighting.ClockTime == 19.5 and air.Haze == 3, "dusk with a heavy haze")
		t.expect(air.Decay == roblox.Color3.fromRGB(80, 210, 120), "a green horizon")
		t.expect(lighting:FindFirstChild("PatchworkGrade") ~= nil, "graded")
		undo()
		t.expect(lighting.Brightness == 3 and air.Density == 0.25 and air.Haze == 1, "restored")
		t.expect(air.Decay == roblox.Color3.new(0, 0, 1) and air.Parent == lighting, "its own air")
		t.expect(lighting:FindFirstChild("PatchworkGrade") == nil, "the grade is gone")
	end)
end
