--!strict
-- WorldFx (#1569): the server's ambient world emitters (the waterfalls' spray, the map's own
-- streaks, smoke and sparkles, tagged WorldFx.TAG) are juice, but they are built on the server,
-- so the client's Motion gate never reached them. Here they follow it: off and cleared under
-- reduced motion, Effects: Lite and on a low frame rate, back on when it lifts. Emitters that
-- stream in later take the current state. A tagged light, post-effect or cloud layer follows
-- the same gate — Lite switches its Enabled too (no Clear: only emitters hold a backlog).
-- Checked twice a second; no instances are made and nothing is sent.
local WorldFx = {}

WorldFx.TAG = "WorldFx" -- server modules tag their always-on emitters with this
WorldFx.EVERY = 0.5 -- seconds between checks of the gate

-- `tags` is CollectionService, `step` RunService.PreRender (injected so the spec can drive it).
function WorldFx.mount(motion: any, Device: any, tags: any, step: any): () -> boolean
	local on, fps, since = true, 60, 0
	local function apply(emitter: Instance)
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = on
			if not on then
				emitter:Clear() -- gone now, not a lifetime later
			end
		elseif emitter:IsA("Light") or emitter:IsA("PostEffect") or emitter:IsA("Clouds") then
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
		if next ~= on then
			on = next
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
