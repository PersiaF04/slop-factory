--!strict
-- WorldFx (#1569): the server's ambient world emitters (the waterfalls' spray, the map's own
-- streaks, smoke and sparkles, tagged WorldFx.TAG) are juice, but they are built on the server,
-- so the client's Motion gate never reached them. Here they follow it: off and cleared under
-- reduced motion, Effects: Lite and on a low frame rate, back on when it lifts. Emitters that
-- stream in later take the current state. A tagged light, post-effect or cloud layer follows
-- the same gate — Lite switches its Enabled too (no Clear: only emitters hold a backlog).
-- Checked twice a second; no instances are made and nothing is sent.
-- When on, Full's budget (#1569, Effects.budget by graphics level) scales each emitter's
-- authored Rate and keeps only the nearest `lights` tagged lights on.
local WorldFx = {}

WorldFx.TAG = "WorldFx" -- server modules tag their always-on emitters with this
WorldFx.EVERY = 0.5 -- seconds between checks of the gate

export type Spend = { budget: () -> { rate: number, lights: number }, eye: () -> Vector3? }

-- The live budget and camera, for the clients (Roblox only; the spec injects its own).
function WorldFx.live(): Spend
	local Effects = require(game:GetService("ReplicatedStorage").Simulator.Effects) :: any
	local quality = UserSettings():GetService("UserGameSettings")
	return {
		budget = function()
			return Effects.budget(quality.SavedQualityLevel.Name)
		end,
		eye = function()
			local camera = workspace.CurrentCamera
			return if camera then camera.CFrame.Position else nil
		end,
	}
end

local FREE = table.freeze({ rate = 1, lights = math.huge }) -- no budget handed in

local function at(light: Instance): Vector3?
	local p = light.Parent
	if p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return if p and p:IsA("BasePart") then p.Position else nil
end

-- `tags` is CollectionService, `step` RunService.PreRender (injected so the spec can drive it).
function WorldFx.mount(motion: any, Device: any, tags: any, step: any, spend: Spend?): () -> boolean
	local on, fps, since = true, 60, 0
	local rate, cap = 1, math.huge
	local base: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local lit: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function apply(emitter: Instance)
		if emitter:IsA("ParticleEmitter") then
			base[emitter] = base[emitter] or emitter.Rate
			emitter.Rate = base[emitter] * rate
			emitter.Enabled = on
			if not on then
				emitter:Clear() -- gone now, not a lifetime later
			end
		elseif emitter:IsA("Light") then
			emitter.Enabled = on and lit[emitter] ~= false -- unranked yet: on until the check
		elseif emitter:IsA("PostEffect") or emitter:IsA("Clouds") then
			(emitter :: any).Enabled = on -- the union's Enabled writes don't narrow
		end
		-- The map's legacy emitters (#1569) have no Clear; off is enough. One check per class,
		-- since luau-lsp won't write Enabled through their union.
		if emitter:IsA("Sparkles") then
			emitter.Enabled = on
		end
		if emitter:IsA("Smoke") then
			emitter.Enabled = on
		end
		if emitter:IsA("Fire") then
			emitter.Enabled = on
		end
	end
	tags:GetInstanceAddedSignal(WorldFx.TAG):Connect(apply)
	step:Connect(function(dt: number)
		fps, since = Device.smoothFps(fps, dt), since + dt
		if since < WorldFx.EVERY then
			return
		end
		since = 0
		local next = motion.enabled() and not Device.read(fps).lowEnd
		local budget = if spend then spend.budget() else FREE
		local changed = next ~= on or budget.rate ~= rate
		on, rate, cap = next, budget.rate, budget.lights
		local eye = spend and spend.eye()
		local ranked = {}
		for _, light in if eye then tags:GetTagged(WorldFx.TAG) else {} do
			local pos = light:IsA("Light") and at(light)
			if pos then
				table.insert(ranked, { light = light, d = (pos - eye).Magnitude })
			end
		end
		table.sort(ranked, function(a, b)
			return a.d < b.d
		end)
		for i, r in ranked do
			local keep = i <= cap
			if lit[r.light] ~= keep then
				lit[r.light] = keep
				r.light.Enabled = on and keep -- only the lights whose rank crossed the cap
			end
		end
		if changed then
			for _, emitter in tags:GetTagged(WorldFx.TAG) do
				apply(emitter)
			end
		end
	end)
	return function()
		return on
	end
end

return WorldFx
