--!strict
-- The Critter Defence placement helpers (#1611 redesign, placement-UX lane): the pure
-- pieces of the pad/tray flow — turning the inventory into tray cards, the pad
-- occupancy check the server runs too, and nearest-pad picking. The state machine and
-- the Roblox mount land stacked.
local DefencePlacement = {}

-- items → tray cards: equipped critters whose species is one of the four towers.
function DefencePlacement.cards(items: any, fx: any): { any }
	local out = {}
	for uid, item in items or {} do
		local pet = item.equipped and fx.pet(item.id)
		if pet and fx.towers[item.id] then
			table.insert(out, {
				uid = uid,
				id = item.id,
				name = pet.name,
				level = fx.level(item),
				cost = fx.cost(item.id, item.power or pet.bonus or 0),
			})
		end
	end
	table.sort(out, function(a, b)
		return a.cost < b.cost
	end)
	return out
end

-- A pad is free while no tower row owns it — the server's same check on DefencePlace.
-- DefenceSync tower rows carry `pad` (see DefenceRun's payload), not `padId`.
function DefencePlacement.free(padId: number, towers: any): boolean
	for _, t in towers or {} do
		if t.pad == padId then
			return false
		end
	end
	return true
end

-- The nearest pad within `reach` studs of a plateau-local point, or nil.
function DefencePlacement.near(pads: { any }, x: number, z: number, reach: number): any
	local best, bd = nil, reach
	for _, p in pads do
		local d2 = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if d2 <= bd * bd then
			best, bd = p, math.sqrt(d2)
		end
	end
	return best
end

local OPEN_STUDS = 10 -- a pad's 7-stud square plus a step of wiggle
local LEAVE_STUDS = 24 -- walking this far out closes the tray

-- The state machine: d = { tray, fx, send(uid, padId), ghost(pad, card, ok) or
-- ghost(nil) }. pad rows carry { id, x, z } plateau-local; the mount turns them world.
function DefencePlacement.new(d: any, pads: { any })
	local c: any = { pad = nil, cards = {}, towers = {}, items = {} }
	local function bail()
		c.pad = nil
		d.ghost(nil)
		d.tray.hide()
	end
	local function paint()
		if c.pad then
			local card = c.cards[d.tray.index]
			d.ghost(c.pad, card, DefencePlacement.free(c.pad.id, c.towers))
		end
	end
	local function open(pad: any)
		c.pad = pad
		c.cards = DefencePlacement.cards(c.items, d.fx)
		d.tray.show(c.cards)
		paint()
	end
	d.tray.onPick = function()
		paint()
	end
	function d.tray.confirm()
		if c.pad and DefencePlacement.free(c.pad.id, c.towers) then
			local uid = d.tray.selected()
			if uid then
				d.send(uid, c.pad.id)
			end
		end
		bail()
	end
	d.tray.cancel = bail
	function c.setItems(items: any)
		c.items = items or {}
		if c.pad then
			open(c.pad)
		end
	end
	function c.setState(state: any)
		c.towers = state and state.towers or {}
		paint()
	end
	-- Called every step with the character's plateau-local x, z: opens on a pad, closes
	-- far away, stays open in between so the player can read the tray.
	function c.step(x: number, z: number)
		if c.pad then
			if (x - c.pad.x) ^ 2 + (z - c.pad.z) ^ 2 > LEAVE_STUDS * LEAVE_STUDS then
				bail()
			end
		else
			local pad = DefencePlacement.near(pads, x, z, OPEN_STUDS)
			if pad then
				open(pad)
			end
		end
	end
	-- A tap on a pad part from the overview opens the same tray.
	function c.tap(padId: number)
		for _, p in pads do
			if p.id == padId then
				open(p)
			end
		end
	end
	c.bail = bail
	return c
end

-- The pad id a world part reports, or nil for any other part. The arena builds
-- BuildPad<N> slabs (DefenceWorld, with a PadId attribute the mount reads first);
-- the layout contract names them DefencePad<N>, so accept both. The lone
-- "DefencePad" join slab has no digits and never matches.
function DefencePlacement.padId(name: string): number?
	return tonumber(
		string.match(name, "^BuildPad(%d+)$") or string.match(name, "^DefencePad(%d+)$")
	)
end

-- The Roblox mount: inventory + run sync, pads off the arena pivot, ghost critter and
-- range ring parts, character step polling and pad taps from the overview camera.
function DefencePlacement.mount(env: any, remotes: Instance, workspaceRoot: Instance)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Config = require(Sim.Theme), require(Sim.Slots), require(Sim.Config)
	local Defence, Layout, Plates, Rules =
		require(Sim.Defence),
		require(Sim.DefenceLayout),
		require(Sim.CritterPlates),
		require(Sim.Rules)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local rbx, me = env.rbx, game:GetService("Players").LocalPlayer
	local tray = require(script.Parent.ui.DefenceTray).mount({
		rbx = rbx,
		Theme = Theme,
		tokens = Theme.base,
		phone = Device.read().smallScreen,
		touch = Device.read().touch,
		Fit = Fit,
		slot = Slots.defenceTray,
		layer = env.layers.get("HUD"),
		text = Defence.TEXT.tray,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
	})
	local place: RemoteEvent = remotes:WaitForChild("DefencePlace") :: RemoteEvent
	local arena = function()
		return workspaceRoot:FindFirstChild("DefenceArena", true) :: PVInstance?
	end
	-- A pad's plateau-local x, z in world studs: the arena pivot carries the island.
	local function worldPos(pad: any): any
		local a = arena()
		return a and a:GetPivot() * Vector3.new(pad.x, 0, pad.z)
	end
	local ghostModel: any, ring: any = nil, nil
	local function ghost(pad: any, card: any, ok: boolean?)
		if ring then
			ring:Destroy()
			ring = nil
		end
		if ghostModel then
			ghostModel:Destroy()
			ghostModel = nil
		end
		if not (pad and card) then
			return
		end
		local pos = worldPos(pad)
		if not pos then
			return
		end
		local meshes = ReplicatedStorage:FindFirstChild("PetMeshes")
		local src = meshes and meshes:FindFirstChild(card.id)
		if src then
			ghostModel = src:Clone()
			for _, g in ghostModel:GetDescendants() do
				if g:IsA("BasePart") then
					g.Transparency, g.CanCollide = 0.5, false
				end
			end
			ghostModel:PivotTo(CFrame.new(pos + Vector3.new(0, 2, 0)))
			ghostModel.Parent = workspaceRoot
		end
		local range = Defence.TOWERS[card.id].range
		ring = Instance.new("Part")
		ring.Name, ring.Anchored, ring.CanCollide, ring.Transparency =
			"DefenceRange", true, false, 0.7
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.2, range * 2, range * 2)
		ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		ring.Color = if ok then Color3.fromRGB(120, 220, 120) else Color3.fromRGB(230, 90, 90)
		ring.Parent = workspaceRoot
	end
	local c = DefencePlacement.new({
		tray = tray,
		fx = {
			pet = function(id: string)
				return Rules.pet(Config, id)
			end,
			level = Plates.level,
			cost = Defence.placementCost,
			towers = Defence.TOWERS,
		},
		send = function(uid: string, padId: number)
			place:FireServer(uid, padId)
		end,
		ghost = ghost,
	}, Layout.PADS)
	local inv: RemoteEvent = remotes:WaitForChild("InventorySync") :: RemoteEvent
	local run: RemoteEvent = remotes:WaitForChild("DefenceSync") :: RemoteEvent
	inv.OnClientEvent:Connect(c.setItems)
	run.OnClientEvent:Connect(c.setState)
	game:GetService("RunService").Heartbeat:Connect(function()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local a = root and arena()
		if a then
			local localPos = a:GetPivot():PointToObjectSpace(root.Position)
			c.step(localPos.X, localPos.Z)
		end
	end)
	local uis, camera = game:GetService("UserInputService"), workspace.CurrentCamera
	uis.TouchTapInWorld:Connect(function(pos: Vector2, processed: boolean)
		if processed or not camera then
			return
		end
		local a = arena()
		local unit = camera:ScreenPointToRay(pos.X, pos.Y)
		local hit = a
			and (workspaceRoot :: Workspace):Raycast(
				unit.Origin,
				unit.Direction * 500,
				RaycastParams.new()
			)
		local inst = hit and hit.Instance
		local attr = inst and inst:GetAttribute("PadId")
		local id = if type(attr) == "number"
			then attr
			else inst and DefencePlacement.padId(inst.Name)
		if id then
			c.tap(id)
		end
	end)
	return c
end

return DefencePlacement
