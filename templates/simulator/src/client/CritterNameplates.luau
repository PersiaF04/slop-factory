--!strict
-- CritterNameplates (#1192, part of #1175): paper nameplates over the critters following every
-- player, and the hover bob on your own. The plates are a fixed pool sized by
-- CritterPlates.cap (3 on a low-end phone), built once. Ten times a second the critters in
-- range are picked (yours first, then the nearest): a picked critter keeps its plate, and the
-- rest hand theirs back. So a plate's Adornee is swapped, and no plate is ever made or
-- destroyed while the game runs.
--
-- The server owns the follow and stamps `Level`, `Slot` and the `Plate` attachment (World.pets).
-- Your critters are simulated on your client, so the bob, the happy hops on an equip change and
-- the squash when you land (CritterHops, #1217) move your slot attachments locally and physics
-- replicates the result. It runs only while you have critters out, and is still under reduced
-- motion or Effects: Lite.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local Framework = game:GetService("ReplicatedStorage"):WaitForChild("Framework")
local Config = require(Simulator.Config)
local CritterHops = require(Simulator.CritterHops)
local CritterPlate = require(script.Parent.ui.CritterPlate)
local CritterPlates = require(Simulator.CritterPlates)
local EventEgg = require(Simulator.EventEgg)
local RewardFx = require(Framework.RewardFx)
local Theme = require(Simulator.Theme)

local Mount = {}

local PERIOD, RECAP = 0.1, 2 -- seconds between picks, and between device re-reads
local RBX = table.freeze({
	Instance = Instance,
	UDim = UDim,
	UDim2 = UDim2,
	Vector2 = Vector2,
	Vector3 = Vector3,
	Color3 = Color3,
	Enum = Enum,
	Font = Font,
})

function Mount.mount(motion: any, Device: any)
	local me = Players.LocalPlayer
	local byId = EventEgg.collection(Config).byId -- spec critters and event critters alike
	local device = Device.read()
	local free, worn = {}, {} :: { [Instance]: any }
	local order: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local seen = 0
	for i = 1, CritterPlates.CAP.default do -- the most any device shows: built once
		free[i] = CritterPlate.new({
			rbx = RBX,
			theme = Theme,
			phone = device.smallScreen,
			levelText = CritterPlates.TEXT.level,
			far = CritterPlates.TUNING.far,
		} :: any)
	end

	local function dress(plate: any, pet: Instance, mount: Attachment)
		local critter = byId[pet.Name]
		local rarity = if critter then critter.rarity else ""
		plate.show({
			name = if critter then critter.name else pet.Name,
			word = rarity,
			hex = RewardFx.rarityColour(Config.collection.rarities, rarity),
			level = (pet:GetAttribute("Level") :: number?) or 1,
		})
		plate.gui.Adornee, plate.gui.Parent = mount, me:FindFirstChildOfClass("PlayerGui")
		motion.scale(plate.gui.Tag, "pulse") -- a paper pop as it lands; a snap when gated
	end

	local cap, sinceCap, mounts = CritterPlates.cap(device), 0, {} :: { [Instance]: Attachment }
	local function refresh()
		sinceCap += PERIOD
		if sinceCap >= RECAP then
			sinceCap, cap = 0, CritterPlates.cap(Device.read(workspace:GetRealPhysicsFPS()))
		end
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else nil
		local candidates, distance = {}, {}
		for _, p in if eye then Players:GetPlayers() else {} do
			local pets = p.Character and p.Character:FindFirstChild("Pets")
			for _, pet in if pets then pets:GetChildren() else {} do
				local mount = pet:FindFirstChild("Plate", true)
				if mount and mount:IsA("Attachment") and eye then
					if not order[pet] then
						seen += 1
						order[pet] = seen
					end
					local d = (mount.WorldPosition - eye).Magnitude
					distance[pet], mounts[pet] = d, mount
					table.insert(
						candidates,
						{ key = pet, distance = d, mine = p == me, order = order[pet] }
					)
				end
			end
		end
		local keep = {}
		for _, pet in CritterPlates.pick(candidates, cap) do
			keep[pet] = true
		end
		for pet, plate in worn do
			if not keep[pet] or plate.gui.Adornee ~= mounts[pet] then
				plate.gui.Adornee, plate.gui.Parent, worn[pet] = nil, nil, nil
				table.insert(free, plate)
			end
		end
		for pet in keep do
			local plate = worn[pet] or table.remove(free)
			if plate and not worn[pet] then
				worn[pet] = plate
				dress(plate, pet, mounts[pet])
			end
			if plate then
				plate.fade(CritterPlates.fade(distance[pet]))
			end
		end
		table.clear(mounts)
	end
	task.spawn(function()
		while true do
			task.wait(PERIOD)
			refresh()
		end
	end)

	-- The hover bob, hops and landing squash on your own critters' slots, only while you have
	-- some out. `fall` is the fastest drop of the current fall, read when you land.
	local bobbing: RBXScriptConnection? = nil
	local hopAt, landAt, impact, fall = -math.huge, -math.huge, 0, 0
	local function slots(): { Attachment }
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local list = {}
		for _, a in if root then root:GetChildren() else {} do
			if a:IsA("Attachment") and a:GetAttribute("Rest") then
				table.insert(list, a)
			end
		end
		return list
	end
	local function watch()
		local list = slots()
		if bobbing then
			bobbing:Disconnect()
			bobbing = nil
		end
		if #list == 0 then
			return
		end
		hopAt = os.clock() -- a new set of slots: an equip change or a respawn
		local root = list[1].Parent :: BasePart
		bobbing = RunService.Heartbeat:Connect(function()
			local t, still = os.clock(), not motion.enabled()
			fall = math.max(fall, -root.AssemblyLinearVelocity.Y)
			local dip, nod = CritterHops.land(t - landAt, impact, still)
			for _, a in list do
				local rest, slot =
					a:GetAttribute("Rest") :: Vector3, tonumber(a.Name:match("%d+")) or 1
				local y = CritterPlates.bob(t, slot, still)
					+ CritterHops.hop(t - hopAt, slot, still)
				a.CFrame = CFrame.new(rest + Vector3.yAxis * (y + dip)) * CFrame.Angles(nod, 0, 0)
			end
		end)
	end
	local function track(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if root then
			local function changed(child: Instance) -- World.pets rebuilds slots on every equip
				if child:IsA("Attachment") and child:GetAttribute("Rest") then
					watch()
				end
			end
			root.ChildAdded:Connect(changed)
			root.ChildRemoved:Connect(changed)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then -- goes with the character, like the root's signals
				humanoid.StateChanged:Connect(function(_, state)
					if state == Enum.HumanoidStateType.Landed then
						landAt, impact, fall = os.clock(), CritterHops.impact(fall), 0
					elseif state ~= Enum.HumanoidStateType.Freefall then
						fall = 0 -- a climb or a swim isn't a fall
					end
				end)
			end
			watch()
		end
	end
	me.CharacterAdded:Connect(track)
	me.CharacterRemoving:Connect(function()
		if bobbing then
			bobbing:Disconnect()
			bobbing = nil
		end
	end)
	if me.Character then
		task.spawn(track, me.Character)
	end
end

return Mount
