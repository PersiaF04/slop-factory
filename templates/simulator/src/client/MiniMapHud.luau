--!strict
-- MiniMapHud (#1200): mounts the HUD minimap: the compass strip on a touch screen, else the
-- paper map card (desktop and console). Five times a second (MiniMap.REFRESH, never per frame)
-- it snapshots where you are and look, the zone pads the server published (MapZone_<id>), the
-- thermals and chests found so far, which chests the server says are ready, and the objective:
-- the first paid zone not open yet. Chests and thermals are noted once as they stream in; a
-- chest keeps its spot when streamed out (they never move). It fires MiniMapShown once, for
-- the funnel; nothing it shows is trusted by the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Simulator = ReplicatedStorage:WaitForChild("Simulator")
local Config = require(Simulator.Config)
local MiniMap = require(Simulator.MiniMap)
local Rules = require(Simulator.Rules)
local Theme = require(Simulator.Theme)
local Device = require(ReplicatedStorage.Framework.device.Device)
local Fit = require(ReplicatedStorage.Framework.device.Fit)

local MiniMapHud = {}

MiniMapHud.LIFTS = table.freeze({ Thermal = true, Updraft = true }) -- the dune's and the Sky Lift's

-- `slot` places the strip on every device: the dune place's own HUD passes its own. The
-- simulator HUD has no minimap slot now (Persia, 12-26), so a slot is required.
function MiniMapHud.mount(env: any, hud: Instance, remotes: Instance, slot: any)
	assert(slot, "MiniMapHud.mount: pass the strip's slot")
	local me, read = Players.LocalPlayer, Device.read()
	local strip = true
	local deps = { rbx = env.rbx, theme = Theme, motion = env.motion, text = MiniMap.TEXT }
	deps.phone = read.smallScreen
	local view: any = if strip
		then require(script.Parent.ui.CompassStrip).new(deps)
		else require(script.Parent.ui.MiniMapCard).new(deps)
	Fit.apply(view.frame, slot).Parent = hud
	local shown = remotes:FindFirstChild("MiniMapShown")
	if shown and shown:IsA("RemoteEvent") then
		shown:FireServer(if strip then "strip" else "card")
	end

	local lifts: { [BasePart]: boolean } = {}
	local chests: { [string]: { x: number, z: number, key: string, mesa: boolean } } = {}
	local function found(d: Instance)
		if not d:IsA("BasePart") then
			return
		elseif MiniMapHud.LIFTS[d.Name] then
			lifts[d] = true
		elseif d.Name == Rules.OBBY.chest or d:GetAttribute("Mesa") ~= nil then
			local mesa = d:GetAttribute("Mesa")
			local key = tostring(mesa or d:GetAttribute("Zone"))
			local at = d.Position
			chests[`{mesa ~= nil}/{key}`] = { x = at.X, z = at.Z, key = key, mesa = mesa ~= nil }
		end
	end
	local added = workspace.DescendantAdded:Connect(found)
	for _, d in workspace:GetDescendants() do
		found(d)
	end

	local function snapshot(): any?
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local camera = workspace.CurrentCamera
		if not (root and root:IsA("BasePart") and camera) then
			return nil
		end
		local here, look = root.Position, camera.CFrame.LookVector
		local w: any = { x = here.X, z = here.Z, look = { x = look.X, z = look.Z } }
		w.zones, w.thermals, w.chests = {}, {}, {}
		local pads: { [string]: any } = {}
		for _, zone in Config.zones do
			local pad = workspace:GetAttribute(`MapZone_{zone.id}`)
			if typeof(pad) == "Vector3" then
				pads[zone.id] =
					{ id = zone.id, name = zone.name, x = pad.X, half = pad.Y, z = pad.Z }
				table.insert(w.zones, pads[zone.id])
			end
		end
		for part in lifts do
			if part.Parent then
				table.insert(w.thermals, { x = part.Position.X, z = part.Position.Z })
			else
				lifts[part] = nil -- gone with its event, or streamed out until it comes back
			end
		end
		local ready = {
			[true] = string.split(me:GetAttribute("MesaReady") or "", ","),
			[false] = string.split(me:GetAttribute("ObbyReady") or "", ","),
		}
		for _, c in chests do
			local ok = table.find(ready[c.mesa], c.key) ~= nil
			table.insert(w.chests, { x = c.x, z = c.z, ready = ok })
		end
		local goal = MiniMap.objective(Config.zones, function(id)
			return me:GetAttribute(`Zone_{id}`) == true
		end)
		w.objective = goal and pads[goal.id]
		return w
	end

	task.spawn(function()
		while view.frame.Parent do
			local w = snapshot()
			if w then
				view.draw(MiniMap.view(w, strip))
			end
			task.wait(MiniMap.REFRESH)
		end
		added:Disconnect() -- the HUD let the map go
	end)
	env.motion.open(view.frame)
	return view
end

return MiniMapHud
