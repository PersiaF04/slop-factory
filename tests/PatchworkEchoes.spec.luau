-- Patchwork echoes (#1311): the dune, the moon and the AFK cloud are sewn into the fused ring.
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local SkyQuilt = require("../templates/simulator/src/shared/SkyQuilt")
local Echoes = require("../templates/simulator/src/server/PatchworkEchoes")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local CONFIG = {
	publish = { devPlaceId = 7, livePlaceId = 8 },
	event = { id = "tempest", currency = "Static", starts = 1000, ends = 2000, devAlways = true },
}
local NODES = {
	{ name = "1_Hub", at = { x = 0, y = 100, z = 300 } },
	{ name = "2_Cliffs", at = { x = 833, y = 150, z = -231 } },
}

return function(t)
	t.test("each echo is a walkable disc with its own world's look and a landmark", function()
		local into, kinds = roblox.Instance.new("Folder"), {}
		for _, look in Echoes.KINDS do
			local model = Echoes.build(look, { x = 10, y = 100, z = -20 }, roblox, into)
			kinds[look.kind] = true
			t.expect(model.Parent == into and model:HasTag("PatchworkEcho"), `{look.kind} raised`)
			t.expect(model.ModelStreamingMode.Name == "Persistent", "seen across the whole quilt")
			local disc, landmark = model:FindFirstChild("Disc"), model:FindFirstChild("Landmark")
			local top = disc.CFrame.Position.Y + Echoes.THICK / 2
			t.expect(math.abs(top - 100) < 1e-3 and disc.CanCollide, `{look.kind}: its top is at`)
			t.expect(disc.Shape.Name == "Cylinder" and disc.Size.Y == look.radius * 2, "round")
			t.expect(math.abs(disc.CFrame.RightVector.Y) > 0.99, "its round face up")
			local tallest = 0
			for _, part in model:GetChildren() do
				local p = part.CFrame.Position
				local out = math.sqrt((p.X - 10) ^ 2 + (p.Z + 20) ^ 2)
				t.expect(out <= look.radius, `{look.kind} {part.Name} stands on its disc`)
				if part ~= disc then
					tallest = math.max(tallest, p.Y + part.Size.Y / 2)
				end
			end
			local peak = landmark.CFrame.Position.Y + landmark.Size.Y / 2
			t.expect(peak >= tallest - 1e-3 and peak > 130, `{look.kind}'s landmark stands tallest`)
		end
		t.expect(kinds.Dune and kinds.Moon and kinds.Cloud, "sand, moon rock and cloud")
		local ground = Echoes.ground({ x = 0, z = 0 }, 90, 100)
		t.expect(ground(89, 0) == 100 and ground(91, 0) == nil, "the disc is its ground")
	end)

	t.test("the plan rings the echoes in, GAP clear, and apply raises and undoes them", function()
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		t.expect(#plan.echoes == #Echoes.KINDS, "every other world")
		for i, echo in plan.echoes do
			t.expect(
				math.abs(echo.at.y - 100) <= SkyQuilt.LIFT,
				`{echo.look.kind} on the hub's level`
			)
			for k, other in plan.echoes do
				local d = math.sqrt((echo.at.x - other.at.x) ^ 2 + (echo.at.z - other.at.z) ^ 2)
				local room = echo.look.radius + other.look.radius + SkyQuilt.GAP
				t.expect(k == i or d >= room, `{echo.look.kind} clear of {other.look.kind}`)
			end
			local hub = math.sqrt(echo.at.x ^ 2 + (echo.at.z - 300) ^ 2)
			t.expect(hub >= echo.look.radius + SkyQuilt.GAP, `{echo.look.kind} clear of the hub`)
		end
		local world, lighting = roblox.Instance.new("Folder"), roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		local undo = Patchwork.apply(plan, { ["2_Cliffs"] = {} }, roblox, lighting, world)
		local raised = 0
		for _, model in world.PatchworkSky:GetChildren() do
			raised += if model:HasTag("PatchworkEcho") then 1 else 0
		end
		t.expect(raised == #Echoes.KINDS, `{raised} echoes raised`)
		undo()
		t.expect(world:FindFirstChild("PatchworkSky") == nil, "and gone with the storm")
	end)
end
