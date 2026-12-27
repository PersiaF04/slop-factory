--!strict
-- MeadowSway (#1217, part of #1175): the grass tufts and flowers near you lean down the wind
-- as gust fronts roll across them (shared/Meadow). The stalks are not queryable, so each one
-- goes into a hash of 30-stud cells as it streams in and comes out as it streams out. Twice a
-- second the cells around the camera's focus give up their nearest stalks, up to
-- Meadow.budget: none on a low-end phone. The update runs 30 times a second as one
-- BulkMoveTo. Each stalk bends about its foot from the rest pose it had when it was picked. A stalk that drops out of the pick, or every stalk when
-- motion is gated (reduced motion, Effects: Lite), goes back to rest. If the server moves a
-- stalk (the Patchwork Sky's tilt), that pose becomes its new rest. Drawn locally, never sent;
-- no instances are made.
local RunService = game:GetService("RunService")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local Meadow = require(Simulator.Meadow)

local MeadowSway = {}

-- Up crossed with the wind: turning about this tips a stalk's top down the wind.
local AXIS = Vector3.new(Meadow.WIND.z, 0, -Meadow.WIND.x)

function MeadowSway.mount(motion: any, Device: any)
	local cells: { [number]: { [BasePart]: true } } = {}
	local cellOf: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local rest: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
	local wrote: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
	local picked: { BasePart } = {}
	local sincePick, sinceStep, clock, wasStill = math.huge, 0, 0, false

	local function index(part: Instance)
		if part:IsA("BasePart") and Meadow.NAMES[part.Name] and not cellOf[part] then
			local key = Meadow.cell(part.Position.X, part.Position.Z)
			cells[key] = cells[key] or setmetatable({}, { __mode = "k" }) :: any -- dies with it
			cells[key][part], cellOf[part] = true, key
		end
	end
	local function unindex(part: Instance)
		local key = cellOf[part]
		if key then
			cells[key][part :: BasePart], cellOf[part] = nil, nil
		end
	end
	local function meadow(model: Instance)
		if model:IsA("Model") and model.Name == Meadow.PARENT then
			model.ChildAdded:Connect(index) -- goes with the model when it streams out
			model.ChildRemoved:Connect(unindex)
			for _, part in model:GetChildren() do
				index(part)
			end
		end
	end
	workspace.DescendantAdded:Connect(meadow)
	for _, model in workspace:GetDescendants() do
		meadow(model)
	end

	local function settle(part: BasePart)
		if part.Parent and rest[part] and part.CFrame == wrote[part] then
			part.CFrame = rest[part] -- back to rest, unless the server has moved it since
		end
		rest[part], wrote[part] = nil, nil
	end

	local function pick(cap: number)
		local camera = workspace.CurrentCamera
		local candidates, reach = {}, Meadow.TUNING.radius
		if camera and cap > 0 then
			local eye = camera.Focus.Position
			local span = math.ceil(reach / Meadow.TUNING.cell)
			for dx = -span, span do
				for dz = -span, span do
					local size = Meadow.TUNING.cell
					local key = Meadow.cell(eye.X + dx * size, eye.Z + dz * size)
					local cell: { [BasePart]: true } = cells[key] or {}
					for part in cell do
						local d = (part.Position - eye).Magnitude
						if d < reach then
							table.insert(candidates, { part = part, distance = d })
						end
					end
				end
			end
			table.sort(candidates, function(a, b)
				return a.distance < b.distance
			end)
		end
		local keep = {}
		for i = 1, math.min(cap, #candidates) do
			keep[candidates[i].part] = true
		end
		for _, part in picked do
			if not keep[part] then
				settle(part)
			end
		end
		picked = {}
		for part in keep do
			local mark = wrote[part]
			if not mark or part.CFrame ~= mark then
				rest[part] = part.CFrame -- newly picked, or the server moved it
			end
			table.insert(picked, part)
		end
	end

	RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		sincePick += dt
		sinceStep += dt
		local still = not motion.enabled()
		if sincePick >= Meadow.TUNING.pick or still ~= wasStill then
			wasStill = still
			sincePick = 0
			local fps = workspace:GetRealPhysicsFPS()
			pick(if still then 0 else Meadow.budget(Device.read(fps)))
		end
		if sinceStep < 1 / Meadow.TUNING.hz or #picked == 0 then
			return
		end
		sinceStep = 0
		local parts, cframes = {}, {}
		for _, part in picked do
			local base = rest[part]
			if base and part.Parent then
				local p = base.Position
				local foot = p - base.UpVector * Meadow.drop(part.Name, part.Size.Y)
				local turn = CFrame.fromAxisAngle(AXIS, Meadow.bend(p.X, p.Z, clock))
				local pose = CFrame.new(foot) * turn * CFrame.new(-foot) * base
				table.insert(parts, part)
				table.insert(cframes, pose)
			end
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		for _, part in parts do
			wrote[part] = part.CFrame -- as the engine stored it
		end
	end)
end

return MeadowSway
