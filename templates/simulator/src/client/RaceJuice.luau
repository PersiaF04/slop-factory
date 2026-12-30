--!strict
-- RaceJuice (#1756): the Sky Race's local juice, sized for phone — a short chime
-- and an FxPool-capped spark pop at each gate the server's RaceNext/RaceLap
-- stamps advance past, Lite-gated wind streaks while the RaceSpeed multiplier
-- says a BOOST burst is running, and a confetti pop over the podium as the
-- result lands. All client-only; the server still owns every pass and place.
local RaceJuice = {}

RaceJuice.CHIME = "rbxasset://sounds/electronicpingshort.wav" -- engine-bundled (Feedback's tap)
RaceJuice.SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- GateCard's confetti fleck
RaceJuice.BURST = 8 -- sparks a passed gate pops (FxPool caps a burst at 8)
RaceJuice.CONFETTI = 8 -- flecks over the podium on the result (the same cap)
RaceJuice.WIND_RATE = 50 -- streaks a second while a BOOST burst runs (1.5 s)

-- One progress scalar for a (lap, next) pair, so a pass always reads as a rise —
-- even the lap wrap (12 -> 1, lap + 1) climbs.
function RaceJuice.score(S: any, lap: number, nextCp: number): number
	return (lap - 1) * S.CHECKPOINTS + nextCp
end

-- The gate a pass just went through: the previous `next` when the score rose, the
-- last gate on a lap jump — or nil. The lobby's reset stamp (1, 1) is a fall, so
-- it never chimes; a repeat stamp is no pass either.
function RaceJuice.passed(
	S: any,
	lap: number,
	nextCp: number,
	lastLap: number,
	lastNext: number
): number?
	if RaceJuice.score(S, lap, nextCp) <= RaceJuice.score(S, lastLap, lastNext) then
		return nil
	end
	return if lap > lastLap then S.CHECKPOINTS else lastNext
end

-- True while the server's RaceSpeed multiplier carries a BOOST burst; drafting
-- alone tops out at 1 + DRAFT, under BOOST.speed.
function RaceJuice.boosting(S: any, speed: number): boolean
	return speed >= S.BOOST.speed
end

function RaceJuice.mount(env: any, remotes: any, pad: BasePart)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local SoundService = game:GetService("SoundService")
	local rbx, Sim = env.rbx, ReplicatedStorage.Simulator
	local S = require(Sim.RaceTrack)
	local track = require(Sim.RaceTracks)[1]
	local v = rbx.Vector3.new
	local origin = S.origin(pad, rbx.CFrame) -- the one frame course and flyer share
	local cps: { any } = {}
	for k = 1, S.CHECKPOINTS do
		local c = S.ring(track, k)
		cps[k] = origin * v(c.x, c.y, c.z)
	end
	local player, base = Players.LocalPlayer, require(Sim.Theme).base -- tokens; env.theme is the flat spec theme
	local gold = rbx.ColorSequence.new({
		rbx.ColorSequenceKeypoint.new(0, rbx.Color3.fromHex(base.accent)),
		rbx.ColorSequenceKeypoint.new(1, rbx.Color3.fromHex(base.premium)),
	})
	-- A one-shot spark pop at `at`: FxPool caps it and gates Lite / reduced
	-- motion; the host part cleans itself up (Feedback's task.delay pattern).
	local function burst(at: any, n: number, speed: any, drag: number)
		if not env.motion.enabled() then
			return -- Lite / reduced motion: the pass still counts, quietly
		end
		local host = rbx.Instance.new("Part")
		host.Name = "RaceJuicePop"
		host.Anchored, host.CanCollide, host.Transparency = true, false, 1
		host.CanQuery, host.CanTouch, host.CastShadow = false, false, false
		host.Size = v(1, 1, 1)
		local em = rbx.Instance.new("ParticleEmitter")
		em.Texture, em.Rate, em.LightEmission = RaceJuice.SPARK, 0, 0.4
		em.Lifetime = rbx.NumberRange.new(0.4, 0.7)
		em.Speed, em.Drag = speed, drag
		em.SpreadAngle = rbx.Vector2.new(180, 180)
		em.Acceleration = v(0, -14, 0) -- the flecks flutter down
		em.Size = rbx.NumberSequence.new(0.5, 0.15)
		em.Color = gold
		em.Parent = host
		host.Position, host.Parent = at, workspace
		env.fx.particles(em, n)
		task.delay(1.2, host.Destroy, host)
	end
	-- The chime: one reused Sound under PlayerGui, so only this racer hears it.
	-- The Sound-effects setting mutes it through SoundService's sfxMuted mirror;
	-- it stays on under Lite — a Sound costs next to nothing.
	local chime = rbx.Instance.new("Sound")
	chime.Name, chime.SoundId, chime.Volume = "RaceGate", RaceJuice.CHIME, 0.3
	chime.Parent = (player :: any):WaitForChild("PlayerGui")
	local lastLap, lastNext = 1, 1
	local function gate()
		local lap = player:GetAttribute("RaceLap") or 1
		local nextCp = player:GetAttribute("RaceNext") or 1
		-- deps.prog stamps lap before next: on a wrap the lap stamp alone already
		-- reads as a rise, so `passed` names the last gate, not the new next.
		local hit = RaceJuice.passed(S, lap, nextCp, lastLap, lastNext)
		lastLap, lastNext = lap, nextCp
		if not hit then
			return
		end
		if SoundService:GetAttribute("sfxMuted") ~= true then
			chime:Stop() -- a rapid double pass restarts the ping
			chime:Play()
		end
		burst(cps[hit :: number], RaceJuice.BURST, rbx.NumberRange.new(10, 16), 3)
	end
	player:GetAttributeChangedSignal("RaceNext"):Connect(gate)
	player:GetAttributeChangedSignal("RaceLap"):Connect(gate)
	-- Wind-tunnel streaks off the rig's root while a BOOST burst runs; Lite /
	-- reduced motion keeps them off and the emitter idles between bursts.
	local wind = rbx.Instance.new("ParticleEmitter")
	wind.Name, wind.Enabled, wind.Rate = "RaceWind", false, RaceJuice.WIND_RATE
	wind.Lifetime, wind.LightEmission = rbx.NumberRange.new(0.25, 0.4), 0.5
	wind.Speed, wind.Drag = rbx.NumberRange.new(40, 70), 1
	wind.SpreadAngle = rbx.Vector2.new(60, 60)
	wind.Squash = rbx.NumberSequence.new(3) -- speed lines, not blobs
	wind.Size = rbx.NumberSequence.new(0.15)
	wind.Transparency = rbx.NumberSequence.new({
		rbx.NumberSequenceKeypoint.new(0, 0.4),
		rbx.NumberSequenceKeypoint.new(1, 1),
	})
	local spot = rbx.Instance.new("Attachment")
	spot.Name, wind.Parent = "RaceWind", spot
	local function gust()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local on = RaceJuice.boosting(S, player:GetAttribute("RaceSpeed") or 1)
			and env.motion.enabled() -- Lite drops the streaks
		if on and root then
			spot.Parent = root -- re-seat after a respawn
		end
		wind.Enabled = on and root ~= nil
	end
	player:GetAttributeChangedSignal("RaceSpeed"):Connect(gust)
	player.CharacterAdded:Connect(gust)
	-- Finish confetti: once per result, over the podium the camera's watching.
	local cheered = false
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		if state.phase ~= "result" then
			cheered = false
			return
		end
		if cheered then
			return
		end
		cheered = true
		local tier: any = workspace:FindFirstChild("RacePodium")
			and (workspace :: any).RacePodium:FindFirstChild("Tier1")
		local at = if tier then tier.Position + v(0, tier.Size.Y + 4, 0) else cps[1]
		burst(at, RaceJuice.CONFETTI, rbx.NumberRange.new(14, 22), 1.5)
	end)
end

return RaceJuice
