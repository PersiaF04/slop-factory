--!strict
-- IslandCutscenes (#1215): when the island camera cutscenes play (client/Cutscenes plays #1216's
-- boss and event beats). A first join plays the fly-over of the sky
-- islands once the loading screen has gone. Each zone unlock afterwards (never zones already
-- open on join) plays the clouds-part glide to that island with its name card. Both play once
-- per save: the server stamps `Cutscene_<id>` and is told CutsceneSeen when one ends, watched or
-- skipped. Islands come from the server's `CutsceneAt_<zone id>` workspace attributes; a
-- cutscene whose island has not been published yet is skipped and not marked seen.
-- Unlocks that land mid-cutscene queue; while another scene holds the camera they wait and try
-- again. Event driven: no per-frame work outside the player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Simulator.Config)
local CutscenePath = require(ReplicatedStorage.Simulator.CutscenePath)

local Mount = {}

Mount.SETTLE = 5 -- seconds after join before a Zone_ change counts as a new unlock
Mount.LOADING = 20 -- seconds at most to wait for the loading screen (its cap is 12)
Mount.RETRY = table.freeze({ wait = 3, tries = 10 }) -- while another scene has the camera
Mount.STREAM = 1 -- seconds a leg's stream request may wait; the scene never blocks on it
Mount.SWEEP = 6 -- studs: the eye's clearance sphere on its look-to-eye cast

local function point(id: string): CutscenePath.V3?
	local at = workspace:GetAttribute(`CutsceneAt_{id}`)
	if typeof(at) ~= "Vector3" then
		return nil
	end
	-- the island's bounding box, stamped beside CutsceneAt_: parked eyes frame it from
	-- outside, never from inside (#1569)
	local c, s =
		workspace:GetAttribute(`CutsceneCentre_{id}`), workspace:GetAttribute(`CutsceneSize_{id}`)
	local top = workspace:GetAttribute(`CutsceneTop_{id}`)
	local out: CutscenePath.V3 = { x = at.X, y = at.Y, z = at.Z }
	if typeof(c) == "Vector3" and typeof(s) == "Vector3" then
		out.box = {
			centre = { x = c.X, y = c.Y, z = c.Z },
			size = { x = s.X, y = s.Y, z = s.Z },
			top = if typeof(top) == "number" then top else c.Y + s.Y / 2,
		}
	end
	return out
end

function Mount.mount(env: any)
	local me = Players.LocalPlayer
	local player = require(script.Parent.ui.CutscenePlayer).new(env)
	local queue: { () -> CutscenePath.Path? } = {}
	local asked: { [string]: boolean } = {} -- reported this session, before the stamp comes back

	-- Streaming (#1569): the islands sit outside the 512-stud target radius, so each leg's
	-- look point is requested while the legs before it play; a late request never holds
	-- the scene (each wait is capped and the pass runs off the scene's thread). After a
	-- point's request the leg's eye line is spherecast — a parked eye can sit inside a
	-- tree crown or a thin slab a zero-width ray slips past, so it pulls short of
	-- whatever the sweep hits.
	local stream = env.stream
		or function(at: CutscenePath.V3)
			pcall(function()
				me:RequestStreamAroundAsync(Vector3.new(at.x, at.y, at.z), Mount.STREAM)
			end)
		end
	local cast = env.cast
		or function(look: CutscenePath.V3, eye: CutscenePath.V3): number?
			local a, b = Vector3.new(look.x, look.y, look.z), Vector3.new(eye.x, eye.y, eye.z)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { me.Character }
			local hit = workspace:Spherecast(a, Mount.SWEEP, b - a, params)
			return hit and hit.Distance
		end
	-- Every stamped zone box, for the outside() guard: a parked eye that still lands in
	-- one (a re-park can pull it back in) gets pushed out along its approach line.
	local function boxes(): { CutscenePath.Box }
		local out = {}
		for _, zone in Config.zones do
			local c, s =
				workspace:GetAttribute(`CutsceneCentre_{zone.id}`),
				workspace:GetAttribute(`CutsceneSize_{zone.id}`)
			if typeof(c) == "Vector3" and typeof(s) == "Vector3" then
				table.insert(out, {
					centre = { x = c.X, y = c.Y, z = c.Z },
					size = { x = s.X, y = s.Y, z = s.Z },
					top = c.Y + s.Y / 2,
				})
			end
		end
		return out
	end
	local function prefetch(path: CutscenePath.Path)
		task.spawn(function()
			local keys, bounds = path.keys, boxes()
			for _, at in CutscenePath.lookPoints(path) do
				stream(at)
				for i, key in keys do
					if key.look == at then
						key.eye = CutscenePath.park(key.look, key.eye, cast(key.look, key.eye))
						if i > 1 then -- key 1 is the live camera: it keeps its real view
							key.eye = CutscenePath.outside(key.eye, key.look, bounds)
						end
					end
				end
			end
			-- the flight spline passes through the keys: refit it to the parked eyes.
			-- Off the render thread -- a late stream request never stalls a frame.
			CutscenePath.refly(path)
		end)
	end

	-- The plaza HUD flashes between the loading screen closing and the intro's first
	-- frame: hide it until the play() below takes the layers over itself.
	local hud = env.layers and env.layers.get("HUD")
	local hudOff = false
	local function setHud(on: boolean)
		if not hud then
			return
		end
		if hud:IsA("LayerCollector") then
			hud.Enabled = on
		else
			hud.Visible = on
		end
		hudOff = not on
	end

	-- Where the camera already is: its eye, looking at your character (your kite flies above it).
	local function home(): CutscenePath.Shot?
		local camera, root =
			workspace.CurrentCamera,
			me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not camera or not root then
			return nil
		end
		local e, l = camera.CFrame.Position, (root :: BasePart).Position
		return { eye = { x = e.X, y = e.Y, z = e.Z }, look = { x = l.X, y = l.Y, z = l.Z } }
	end
	local function pending(id: string): boolean
		return not asked[id] and me:GetAttribute(`Cutscene_{id}`) ~= true
	end

	local pump: () -> () = function() end -- set below: plays the queue's next cutscene
	local function report(id: string, skipped: boolean)
		asked[id] = true
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local seen = remotes and remotes:FindFirstChild("CutsceneSeen")
		if seen then -- an intent: the server checks the id and saves it once
			(seen :: RemoteEvent):FireServer(id, skipped)
		end
		pump()
	end
	local tries = 0
	pump = function()
		while #queue > 0 and not player.busy() do
			local path = queue[1]()
			if not path or not pending(path.id) then
				table.remove(queue, 1) -- no island yet, or already seen: drop it
				if hudOff then
					setHud(true) -- no cutscene after all: the HUD comes back
				end
			else
				if hudOff then
					setHud(true) -- play() snapshots the layers as on, then re-hides them
				end
				prefetch(path)
				if player.play(path, function(skipped)
					report(path.id, skipped)
				end) then
					table.remove(queue, 1)
					tries = 0
					return
				elseif tries < Mount.RETRY.tries then -- another scene has the camera
					tries += 1
					task.delay(Mount.RETRY.wait, pump)
					return
				else
					table.remove(queue, 1)
					tries = 0
					if hudOff then
						setHud(true) -- the scene never took over: the HUD comes back
					end
				end
			end
		end
	end

	local function intro(): CutscenePath.Path?
		local shot, hub = home(), point(Config.zones[1].id)
		if not shot or not hub then
			return nil
		end
		-- the next island's caption carries its Breeze goal ("reach 37% to 100%"), the
		-- same progress the journey bar shows
		local stats = me:FindFirstChild("leaderstats")
		local stat = stats and (stats:FindFirstChild(Config.train.currency) :: any)
		local balance = if stat then stat.Value else 0
		local islands = {}
		for _, zone in Config.zones do
			local at = point(zone.id)
			if at and me:GetAttribute(`Zone_{zone.id}`) ~= true then -- still to unlock
				table.insert(islands, {
					at = at,
					name = zone.name,
					pct = if zone.cost > 0
						then math.floor(math.clamp(balance / zone.cost, 0, 1) * 100)
						else nil,
					currency = Config.train.currency,
				})
			end
		end
		return CutscenePath.intro(hub :: CutscenePath.V3, islands, shot :: CutscenePath.Shot)
	end
	local function unlocked(zone: any): () -> CutscenePath.Path?
		return function()
			local shot, at = home(), point(zone.id)
			if not shot or not at then
				return nil
			end
			return CutscenePath.zone(
				zone.id,
				zone.name,
				at :: CutscenePath.V3,
				shot :: CutscenePath.Shot
			)
		end
	end

	local opened: { [string]: boolean } = {}
	for _, zone in Config.zones do
		opened[zone.id] = me:GetAttribute(`Zone_{zone.id}`) == true
	end
	local settled = false
	task.delay(Mount.SETTLE, function()
		settled = true
	end)
	me.AttributeChanged:Connect(function(name)
		local id = name:match("^Zone_(.+)$")
		if not id or me:GetAttribute(name) ~= true or opened[id] then
			return
		end
		opened[id] = true
		for i, zone in Config.zones do
			if zone.id == id and i > 1 and settled then
				table.insert(queue, unlocked(zone))
				pump()
			end
		end
	end)

	task.spawn(function()
		local waited = 0
		local gui = me:WaitForChild("PlayerGui")
		while
			(me:GetAttribute("CutscenesReady") ~= true or gui:FindFirstChild("LoadingScreen"))
			and waited < Mount.LOADING
		do
			waited += task.wait(0.5)
		end
		if pending("intro") and me:GetAttribute("CutscenesReady") == true then
			setHud(false)
			local character = me.Character or me.CharacterAdded:Wait()
			character:WaitForChild("HumanoidRootPart", 10)
			table.insert(queue, 1, intro)
			pump()
		end
	end)
end

return Mount
