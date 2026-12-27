-- Zone sky (#1168): blends the Atmosphere and this client's ZoneGrade toward the nearest island's
-- look (shared/ZoneSky), a step each frame. While Workspace.PatchworkSky exists the event owns the
-- look: nothing is written, the grade is off, and no late tween can land over the storm.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ZoneSky = require(ReplicatedStorage.Simulator.ZoneSky)

local grade = Instance.new("ColorCorrectionEffect")
grade.Name, grade.Parent = "ZoneGrade", Lighting
local look, settling, since, wasStorm = nil, 0, math.huge, false

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

RunService.Heartbeat:Connect(function(dt)
	local storm = workspace:FindFirstChild("PatchworkSky") ~= nil
	grade.Enabled = not storm
	if storm ~= wasStorm then
		wasStorm, settling = storm, ZoneSky.EASE * 2 -- blend back in when the storm lifts
	end
	since += dt
	if since >= ZoneSky.CHECK then
		since = 0
		local map, camera = workspace:FindFirstChild("KiteRushMap"), workspace.CurrentCamera
		local zones = map and map:FindFirstChild("Zones")
		if zones and camera then
			local islands = {}
			for _, island in zones:GetChildren() do
				local zone = ZoneSky.zone(island.Name)
				if zone and island:IsA("Model") then
					local p = island.WorldPivot.Position
					table.insert(islands, { zone = zone, x = p.X, y = p.Y, z = p.Z })
				end
			end
			local nearest = ZoneSky.nearest(islands, camera.CFrame.Position)
			if nearest ~= look then
				look, settling = nearest, ZoneSky.EASE * 2
			end
		end
	end
	if storm or not look or settling <= 0 then
		return
	end
	settling -= dt
	local f = 1 - math.exp(-dt * 3 / ZoneSky.EASE)
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color, air.Decay =
			air.Color:Lerp(rgb(look.air), f), air.Decay:Lerp(rgb(look.horizon), f)
		air.Density += (look.density - air.Density) * f
		air.Haze += (look.haze - air.Haze) * f
	end
	grade.TintColor = grade.TintColor:Lerp(rgb(look.tint), f)
	grade.Saturation += (look.saturation - grade.Saturation) * f
end)
