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
local STEP_EVERY = 0.2 -- s between proximity polls: a tray answering inside 0.2 s reads instant

-- The state machine: d = { tray, fx, send(uid, padId), ghost(pad, card, ok) or
-- ghost(nil) }. pad rows carry { id, x, z } plateau-local; the mount turns them world.
function DefencePlacement.new(d: any, pads: { any })
	local c: any = { pad = nil, anchor = nil, cards = {}, towers = {}, items = {} }
	local function bail()
		c.pad, c.anchor = nil, nil
		d.ghost(nil)
		d.tray.hide()
		if d.gate then
			d.gate(false)
		end
	end
	local function paint()
		if c.pad then
			local card = c.cards[d.tray.index]
			d.ghost(c.pad, card, DefencePlacement.free(c.pad.id, c.towers))
		end
	end
	-- open(pad, x, z): the tray closes when the player walks LEAVE_STUDS from the
	-- anchor — where they STOOD when it opened, not the pad. A pad tapped from the
	-- overview is far away; the old pad-distance check bailed it the next step.
	local function open(pad: any, x: number?, z: number?)
		c.pad = pad
		c.anchor = x and { x = x, z = z } or nil -- a tap's anchor is the first step after
		c.cards = DefencePlacement.cards(c.items, d.fx)
		d.tray.show(c.cards)
		paint()
		if d.gate then
			d.gate(true)
		end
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
		-- The guided run arms the lit pad's tray itself on its place and buy steps —
		-- "Put a critter here" can't ask a phone player to reach a pad first (#1893).
		local step = state and state.step
		if (step == "place" or step == "buy") and not c.pad and d.tutorialPad then
			c.tap(d.tutorialPad)
		end
		paint()
	end
	-- Called every step with the character's plateau-local x, z: opens on a pad, closes
	-- far away, stays open in between so the player can read the tray.
	function c.step(x: number, z: number)
		if c.pad then
			if not c.anchor then
				c.anchor = { x = x, z = z } -- a tap-opened tray anchors where the player is
			end
			local a = c.anchor
			if (x - a.x) ^ 2 + (z - a.z) ^ 2 > LEAVE_STUDS * LEAVE_STUDS then
				bail()
			end
		else
			local pad = DefencePlacement.near(pads, x, z, OPEN_STUDS)
			if pad then
				open(pad, x, z)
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

-- Pixels a touch must travel before it counts as a drag — under it, a tap only picks.
DefencePlacement.DRAG_STUDS = 24

function DefencePlacement.dragged(dx: number, dy: number): boolean
	return dx * dx + dy * dy >= DefencePlacement.DRAG_STUDS ^ 2
end

-- Ground-projected range ring dimensions and Theme colour from a tower spec.
function DefencePlacement.ring(spec: { range: number }?, ok: boolean, tokens: any): any?
	local r: number = (spec and spec.range) or 0
	if r <= 0 then
		return nil
	end
	return {
		radius = r,
		diameter = r * 2,
		thickness = 0.2,
		color = if ok then tokens.buy else tokens.close,
	}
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
-- `onTower(uid)` is the upgrade sheet's open hook (#1812), called for DefenceTower_ hits.
function DefencePlacement.mount(
	env: any,
	remotes: Instance,
	workspaceRoot: Instance,
	onTower: ((uid: string) -> ())?
)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Config = require(Sim.Theme), require(Sim.Slots), require(Sim.Config)
	local Defence, Layout, Plates, Rules, Icons =
		require(Sim.Defence),
		require(Sim.DefenceLayout),
		require(Sim.CritterPlates),
		require(Sim.Rules),
		require(Sim.Icons)
	local IconArt = require(script.Parent.ui.IconArt)
	local Upgrade = require(script.Parent.ui.DefenceUpgrade)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local rbx, me = env.rbx, game:GetService("Players").LocalPlayer
	local drag: any = nil -- { i, x, y, moved } — a tile pull, seeded by the tap dep below
	local tray = require(script.Parent.ui.DefenceTray).mount({
		rbx = rbx,
		Theme = Theme,
		tokens = Theme.base,
		phone = Device.read().smallScreen,
		touch = Device.read().touch,
		Fit = Fit,
		slot = Slots.defenceTray,
		layer = env.layers.get("Game"),
		icon = function(speciesId: string): any -- the card's paper-cut critter art
			return IconArt.new(
				{ rbx = rbx, motion = env.motion, theme = Theme },
				Icons.tower(speciesId)
			).frame
		end,
		text = Defence.TEXT.tray,
		equip = env.openCritters, -- the empty row's button: the Critters panel (#1893)
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
			button.InputBegan:Connect(function(io: InputObject)
				if io.UserInputType == Enum.UserInputType.Touch then
					drag = {
						i = tonumber(string.match(button.Name, "%d+")) or 1,
						x = io.Position.X,
						y = io.Position.Y,
					}
				end
			end)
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
	local function ghost(pad: any, card: any, ok: boolean?, at: any?)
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
		local pos = at or worldPos(pad)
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
		local r = DefencePlacement.ring(Defence.TOWERS[card.id], ok == true, Theme.base)
		if r then
			ring = Instance.new("Part")
			ring.Name, ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch =
				"DefenceRange", true, false, false, false
			ring.Transparency, ring.Shape = 0.7, Enum.PartType.Cylinder
			ring.Size = Vector3.new(r.thickness, r.diameter, r.diameter)
			ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
			ring.Color = Color3.fromHex(r.color)
			ring.Parent = workspaceRoot
		end
	end
	local uis = game:GetService("UserInputService")
	-- The Input Action System context (#1611 steer): "Placement", higher Priority with
	-- Sink, so gameplay binds can't eat the picks while the tray's open. The type pack
	-- predates IAS (beta), so the classes build through a widened constructor.
	local function beta(class: string): any
		return Instance.new(class :: any)
	end
	local ctx = beta("InputContext")
	ctx.Name, ctx.Priority, ctx.Sink, ctx.Enabled = "Placement", 2000, true, false
	local function action(name: string, keys: { any }, fn: () -> ())
		local a = beta("InputAction")
		a.Name, a.Type = name, (Enum :: any).InputActionType.Bool
		for _, key in keys do
			local b = beta("InputBinding")
			b.KeyCode = key
			b.Parent = a
		end
		a.Pressed:Connect(fn)
		a.Parent = ctx
	end
	for i, key in { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four } do
		action(`Pick{i}`, { key }, function()
			tray.index_(i)
		end)
	end
	action("CyclePrev", { Enum.KeyCode.ButtonL1 }, function()
		tray.cycle(-1)
	end)
	action("CycleNext", { Enum.KeyCode.ButtonR1 }, function()
		tray.cycle(1)
	end)
	action(
		"PlaceConfirm",
		{ (Enum.KeyCode :: any).MouseLeftButton, Enum.KeyCode.ButtonA },
		function()
			tray.confirm()
		end
	)
	action("PlaceCancel", { Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB }, function()
		tray.cancel()
	end)
	local inputs = ReplicatedStorage:FindFirstChild("Inputs") or Instance.new("Folder")
	inputs.Name, inputs.Parent = "Inputs", ReplicatedStorage
	ctx.Parent = inputs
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
		gate = function(on: boolean)
			ctx.Enabled = on
		end,
		tutorialPad = Defence.TUTORIAL.pad, -- the guided run arms this pad's tray itself
	}, Layout.PADS)
	local inv: RemoteEvent = remotes:WaitForChild("InventorySync") :: RemoteEvent
	local run: RemoteEvent = remotes:WaitForChild("DefenceSync") :: RemoteEvent
	inv.OnClientEvent:Connect(c.setItems)
	run.OnClientEvent:Connect(c.setState)
	local sinceStep = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		sinceStep += dt
		if sinceStep < STEP_EVERY then
			return
		end
		sinceStep = 0
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local a = root and arena()
		if a then
			local localPos = a:GetPivot():PointToObjectSpace(root.Position)
			c.step(localPos.X, localPos.Z)
		end
	end)
	local camera = workspace.CurrentCamera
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
		-- A placed stand is `DefenceTower_<uid>`; the hit goes to the sheet, not a pad.
		local uid = inst and Upgrade.uidOf(inst.Name)
		if uid and onTower then
			onTower(uid)
		elseif id then
			c.tap(id)
		end
	end)
	-- The touch lane's drag: a card pulled out of the tray floats its ghost over the
	-- finger; past the threshold a release confirms, a tap only ever picks.
	uis.InputChanged:Connect(function(io: InputObject)
		if not (drag and c.pad and io.UserInputType == Enum.UserInputType.Touch) then
			return
		end
		if
			io.UserInputState == Enum.UserInputState.Change
			and DefencePlacement.dragged(io.Position.X - drag.x, io.Position.Y - drag.y)
		then
			drag.moved = true
			local card, unit =
				c.cards[drag.i], camera and camera:ScreenPointToRay(io.Position.X, io.Position.Y)
			local at = unit
				and worldPos(c.pad)
				and unit.Origin
					+ unit.Direction * ((worldPos(c.pad).Y - unit.Origin.Y) / unit.Direction.Y)
			if card and at then
				ghost(c.pad, card, DefencePlacement.free(c.pad.id, c.towers), at)
			end
		end
	end)
	uis.InputEnded:Connect(function(io: InputObject)
		if drag and io.UserInputType == Enum.UserInputType.Touch then
			local d = drag
			drag = nil
			if io.UserInputState == Enum.UserInputState.Cancel then
				tray.cancel()
			elseif d.moved then
				tray.index_(d.i)
				tray.confirm()
			end
		end
	end)
	-- Glyphs follow PreferredInput (PadPrompts' convention); a swap mid-flow cancels.
	local function glyphs()
		local card = c.cards[tray.index]
		local hint = if uis.PreferredInput.Name == "Gamepad"
			then uis:GetStringForKeyCode(
				Enum.KeyCode.ButtonA,
				(Enum :: any).KeyCodeStringFormat.Abbreviated
			)
			elseif uis.PreferredInput.Name == "KeyboardAndMouse" then "Click"
			else nil
		if hint and card then
			tray.hint(string.format(Defence.TEXT.tray.hint, hint))
		end
	end
	uis:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if c.pad then
			c.bail()
		end
		glyphs()
	end)
	glyphs()
	return c
end

return DefencePlacement
