--!strict
-- Critter Defence's client mount (#1611 Part 4b): enables the arena's DefenceJoin prompt
-- wherever it streams in and fires DefenceJoin on trigger, feeds DefenceSync to the edge
-- HUD, and sends DefenceNextWave on the GO early call. Placement and upgrading land in
-- Part 4c. Everything drawn is the server's; the client only sends intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefenceSession = require("./DefenceSession")
local Juice = require("./Juice")

local DefenceView = {}

function DefenceView.mount(env: any, remotes: Instance, workspaceRoot: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Defence, Rules =
		require(Sim.Theme), require(Sim.Slots), require(Sim.Defence), require(Sim.Rules)
	local Config = require(Sim.Config)
	local Icons = require(Sim.Icons)
	local IconArt = require(script.Parent.ui.IconArt)
	local Upgrade = require(script.Parent.ui.DefenceUpgrade)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local DeviceLayout = require(Framework.device.Layout)
	local Tour = require(Sim.Tour)
	local Maps = require(Sim.DefenceMaps)
	local me = game:GetService("Players").LocalPlayer
	local session = DefenceSession.new(me)
	local join: RemoteEvent = remotes:WaitForChild("DefenceJoin") :: RemoteEvent
	local nextWave: RemoteEvent = remotes:WaitForChild("DefenceNextWave") :: RemoteEvent
	local sync: RemoteEvent = remotes:WaitForChild("DefenceSync") :: RemoteEvent
	-- The pace remotes land with a server lane; the HUD's chips stay hidden until they do.
	local speedRemote = remotes:FindFirstChild("DefenceSpeed") :: RemoteEvent?
	local skipRemote = remotes:FindFirstChild("DefenceSkip") :: RemoteEvent?
	local hud = require(script.Parent.ui.DefenceHud).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slots = {
			wave = Slots.defenceWave,
			go = Slots.defenceGo,
			next = Slots.defenceNext,
			pace = Slots.defencePace,
			boss = Slots.defenceBoss,
			banner = Slots.defenceBanner,
		},
		clock = os.clock,
		after = task.delay, -- the wave banner's hold
		tweens = env.tweens,
		rules = require(Sim.ComboMeter), -- the countdown ring's two-half math
		buildFor = Defence.BUILD_BREAK,
		bonus = Defence.NEXT_WAVE_BONUS,
		preview = Defence.spawnList,
		tutorial = Defence.TUTORIAL.waves, -- a guided run's scripted waves (state.step set)
		isBoss = Defence.isBoss,
		enemies = Defence.ENEMIES,
		-- A drone's mini icon: the paper-cut piece art for its typeId (Icons.DRONE).
		icon = function(typeId: string): any
			return IconArt.new(
				{ rbx = env.rbx, motion = env.motion, theme = Theme },
				Icons.drone(typeId)
			).frame
		end,
		juice = Juice.new({ motion = env.motion, camera = env.camera, clock = os.clock }),
		speed = speedRemote and function()
			speedRemote:FireServer()
		end,
		skip = skipRemote and function()
			skipRemote:FireServer()
		end,
		layer = env.layers.get("Game"),
		topbar = env.layers.get("Topbar"),
		-- The strip chips' device scale, read per render (a rotate mid-run bumps it):
		-- tablet 1.7 over a 500 px short side, the layout standard's exception (#1902 R7).
		scale = function()
			local cam = workspace.CurrentCamera
			local v = if cam then cam.ViewportSize else Vector2.new(720, 720)
			if Device.read().touch and math.min(v.X, v.Y) > 500 then
				return 1.7
			end
			return math.max(1, DeviceLayout.scale(v))
		end,
		art = Icons.ART,
		statIcon = function(art: any): any
			return IconArt.new({ rbx = env.rbx, motion = env.motion, theme = Theme }, art).frame
		end,
		text = Defence.TEXT,
		fmt = Rules.abbreviate,
		me = me,
		send = function()
			nextWave:FireServer()
		end,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		joined = function()
			return session.inRun()
		end,
	})
	-- Quit (playtest, 12-30): the chip and its confirm; the server ends the run and walks
	-- the player back to the hub, the next sync closes the rest of the HUD.
	local quitRemote: RemoteEvent = remotes:WaitForChild("DefenceQuit") :: RemoteEvent
	local quit = require(script.Parent.ui.DefenceQuit).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slots = { button = Slots.defenceQuit, confirm = Slots.defenceQuitAsk },
		layer = env.layers.get("Game"),
		text = Defence.TEXT.quit,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		quit = function()
			quitRemote:FireServer()
			session.reset()
		end,
	})
	-- The tutorial overlay (redesign brief, 12-28): DefenceSync's `step` picks a line and
	-- an arrow at the real control — a build pad (world, projected), the tray, or the GO.
	local arena: Instance? = nil
	local function arenaModel(): Model? -- the island, wherever the world lane built it
		arena = arena or workspaceRoot:FindFirstChild("DefenceArena") :: Model?
		return arena :: Model?
	end
	-- The tutorial's "put a critter here" aim: a REAL placeable cell — one canPlace
	-- clears — near the main route's first bend, where a first tower earns the wave.
	-- The ring landed on bare grass between pads before (#1893): the old pad parts
	-- don't sit on the map's grid. Board studs ride the arena's own frame; ground
	-- height is the deck top plus the ledge lift where the cell stands.
	local aimCell = Maps.nearCell(Maps.MAPS.meadow, 120, -110, 48) -- the first bend
	local function padPos(): Vector3?
		local model = arenaModel()
		if not model or not aimCell then
			return nil
		end
		-- The guard above rules nil out; luau-lsp keeps {number}?/Model? otherwise.
		local cell = aimCell :: { number }
		local cf, size = (model :: Model):GetBoundingBox()
		return cf.Position
			+ Vector3.new(
				cell[1],
				size.Y / 2 + Maps.heightAt(Maps.MAPS.meadow, cell[1], cell[2]),
				cell[2]
			)
	end
	local tutor = require(script.Parent.ui.DefenceTutor).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slot = Slots.defenceTutor,
		layer = env.layers.get("Game"),
		text = Defence.TEXT.tutorial,
		place = Tour.place,
		aim = {
			go = hud.aim.go,
			wave = hud.aim.wave,
			tray = function() -- Part 4c's tower tray, once that lane lands it
				return env.layers.get("Game"):FindFirstChild("DefenceTray", true)
			end,
			pad = padPos,
		},
		project = function(pos: Vector3): (number, number, boolean)
			local cam = workspace.CurrentCamera
			if not cam then
				return 0, 0, false
			end
			local p, on = cam:WorldToViewportPoint(pos)
			return p.X, p.Y, on
		end,
		onFrame = function(fn: () -> ())
			return game:GetService("RunService").RenderStepped:Connect(fn)
		end,
		idle = env.idle, -- the paper point's bob (gated idle motion)
	})
	-- The drones lane (#1611): pooled client models draw the server's march off the same push,
	-- and the feel layer reads its diffs for flashes, volleys, pops, sounds and shake.
	local drones = require(script.Parent.DefenceDrones).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		layout = require(Sim.DefenceLayout),
		models = ReplicatedStorage:FindFirstChild("DroneMeshes"), -- the Blender critters, if shipped
		clips = require(Sim.CritterClips),
		rigs = function(typeId: string): any? -- an animated critter ships a Rig module (#1756 AN2)
			local meshes = ReplicatedStorage:FindFirstChild("DroneMeshes")
			local m = meshes and meshes:FindFirstChild(typeId)
			local r = m and m:FindFirstChild("Rig")
			return if r and r:IsA("ModuleScript") then (require :: any)(r) else nil
		end,
		origin = function() -- the layout is plateau-local: march on the island where it was built
			local a = workspaceRoot:FindFirstChild("DefenceArena", true) :: PVInstance?
			return a and a:GetPivot()
		end,
	})
	local Sfx = require(Framework.Sfx)
	local soundService = game:GetService("SoundService")
	local fx = require(script.Parent.DefenceFx).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		fx = env.fx,
		layout = require(Sim.DefenceLayout),
		towerSpec = Defence.TOWERS,
		isBoss = Defence.isBoss,
		camera = env.camera,
		origin = function()
			local a = workspaceRoot:FindFirstChild("DefenceArena", true) :: PVInstance?
			return a and a:GetPivot()
		end,
		sfx = function(cue: string)
			return Sfx.id(function(name)
				return soundService:GetAttribute(name)
			end, cue)
		end,
		adornee = drones.body,
		towerAdornee = function(uid: string)
			local a = arenaModel()
			return a and a:FindFirstChild(`DefenceTower_{uid}`)
		end,
	})
	-- The upgrade sheet (#1812): a `DefenceTower_<uid>` tap opens the bottom sheet for that
	-- stand; every DefenceSync re-renders it while the tower row lives (a sell slides away).
	local upRemote = remotes:WaitForChild("DefenceUpgrade") :: RemoteEvent
	local forkRemote = remotes:WaitForChild("DefenceFork") :: RemoteEvent
	local modeRemote = remotes:WaitForChild("DefenceMode") :: RemoteEvent
	local sellRemote = remotes:WaitForChild("DefenceSell") :: RemoteEvent
	local invRemote = remotes:WaitForChild("InventorySync") :: RemoteEvent
	local openUid: string?, openSeq: number? = nil, nil
	local inventory: any, lastState: any = {}, nil
	local sheet = Upgrade.mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		Fit = Fit,
		layer = env.layers.get("Game"),
		slot = Slots.defenceUpgrade,
		defence = Defence,
		forks = require(Sim.DefenceForks),
		name = function(id: string): string
			return Rules.petName(Config, id)
		end,
		icon = function(speciesId: string): any -- the medallion's paper-cut critter art
			return IconArt.new(
				{ rbx = env.rbx, motion = env.motion, theme = Theme },
				Icons.tower(speciesId)
			).frame
		end,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		-- The deps get the species id; the open stand's seq is what the server keys by.
		upgrade = function()
			if openSeq then
				upRemote:FireServer(openSeq)
			end
		end,
		fork = function(_id: string, forkId: string)
			if openSeq then
				forkRemote:FireServer(openSeq, forkId)
			end
		end,
		mode = function()
			if openSeq then
				modeRemote:FireServer(openSeq)
			end
		end,
		sell = function()
			if openSeq then
				sellRemote:FireServer(openSeq)
			end
		end,
	})
	local function renderSheet(state: any)
		local tower
		for _, t in (state and state.towers) or {} do
			if t.uid == openUid then
				tower = t
			end
		end
		if not tower then
			openUid, openSeq = nil, nil
			sheet.render(nil)
			return
		end
		openSeq = tower.seq
		local item = inventory[openUid]
		local pet = item and Rules.pet(Config, item.id)
		local bonus = (item and item.power) or (pet and pet.bonus) or 0
		sheet.render(
			Upgrade.stateOf(
				tower,
				(state.breeze or {})[me] or 0,
				bonus,
				me:GetAttribute("DefenceWarden") or 1
			)
		)
	end
	local function openTower(uid: string)
		if not session.inRun() then
			return
		end
		for _, t in (lastState and lastState.towers) or {} do
			if t.uid == uid then
				if t.owner == me then -- others' stands still show; only mine open for edits
					openUid, openSeq = uid, t.seq
					renderSheet(lastState)
				end
				return
			end
		end
	end
	invRemote.OnClientEvent:Connect(function(items: any)
		inventory = items or {}
	end)
	-- The prompt ships Enabled=false (Part 3); enable ours wherever it streams in.
	local function promptOn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == "DefenceJoin" then
			inst.Enabled = true
		end
	end
	for _, inst in workspaceRoot:GetDescendants() do
		promptOn(inst)
	end
	workspaceRoot.DescendantAdded:Connect(promptOn)
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		if prompt.Name == "DefenceJoin" then
			join:FireServer()
			session.hit()
		end
	end)
	-- A Go from the Minigames card joins server-side (GoMinigame -> joinRun) and marks the
	-- session: that mark opens the HUD as the pad's prompt does (#2173).
	local mark = require(Sim.MinigameSession).ATTR
	me:GetAttributeChangedSignal(mark):Connect(function()
		session.entered(me:GetAttribute(mark))
	end)
	local function inArena(): boolean -- off the board (or its y band) ends the strip
		local model = arenaModel()
		local rootPart = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not model or not rootPart then
			return true -- arena or character not streamed yet: don't flicker
		end
		local cf, size = (model :: Model):GetBoundingBox()
		return Defence.onIsland(cf.Position, size, (rootPart :: BasePart).Position)
	end
	sync.OnClientEvent:Connect(function(wire)
		local state = require(Sim.DefenceKeys).decode(wire, me)
		lastState = state
		session.near(inArena())
		hud.render(state) -- draws this frame, including the held/lost line on done
		drones.render(state)
		fx.render(state)
		session.see(state) -- then ends membership the snapshot reports over
		quit.render(session.inRun())
		tutor.render(state and state.step) -- the tutorial line + arrow for this frame
		renderSheet(state)
	end)
	me.CharacterAdded:Connect(function()
		session.reset()
		openUid, openSeq, lastState = nil, nil, nil
		hud.render(nil)
		tutor.render(nil)
		sheet.render(nil)
		quit.render(false)
	end)
	require(script.Parent.DefencePlacement).mount(env, remotes, workspaceRoot, openTower) -- the pad/tray flow
	require(script.Parent.DefencePrompts).mount(me, workspaceRoot, arenaModel) -- off-board prompts yield
	return hud
end

return DefenceView
