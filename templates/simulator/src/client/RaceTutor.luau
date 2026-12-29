--!strict
-- RaceTutor (#1756 R-TUTOR): first-run ghost guide + TutorOverlay for the Sky Race.
local RaceTutor = {}
-- The slim pill fits ~13 chars at the phone's 14 px floor (#1902 R15).
RaceTutor.TEXT = table.freeze({
	steer = "Steer to ring",
	ring = "Fly the rings",
	boost = "Tap BOOST",
	skip = "Skip",
})
RaceTutor.TUTOR_SECS = 12 -- the whole tutorial caps out: it suppresses
-- off-course flags while it shows, so it can't sit forever (#1902 R13)
-- No aims anywhere: the screen reticle covered mid-screen / keep zones — the next
-- ring's glow and the 3D RaceGuide point at the gate instead (#1902 R15).
RaceTutor.STEPS = table.freeze({
	{ id = "steer", text = RaceTutor.TEXT.steer, ["until"] = "steer" },
	{ id = "ring", text = RaceTutor.TEXT.ring, ["until"] = "ring" },
	{ id = "boost", text = RaceTutor.TEXT.boost, ["until"] = "boost" },
} :: { any })
function RaceTutor.shouldRun(sync: any): boolean
	local done = type(sync) == "table" and type(sync.done) == "table" and sync.done.race == true
	return type(sync) == "table" and sync.active == "race" and not done
end
function RaceTutor.new()
	return { index = 1, skipped = false, done = false, t = 0 } -- t: os.clock() of the
	-- current step's start; the mount resets it and times the step out at STEP_SECS
end
function RaceTutor.current(st: any): any?
	local s = not (st.done or st.skipped) and RaceTutor.STEPS[st.index] or nil
	return s and { id = s.id, text = s.text, aim = s.aim, index = st.index, of = #RaceTutor.STEPS }
end
function RaceTutor.advance(st: any, sig: string): boolean
	if sig == "skip" then
		st.skipped = true
		return true
	end
	local s = not (st.done or st.skipped) and RaceTutor.STEPS[st.index] or nil
	if s and s["until"] == sig then
		st.index += 1
		st.done = st.index > #RaceTutor.STEPS
		return true
	end
	return false
end
-- The TUTOR_SECS escape: end the tutorial, signal or not — it suppresses the
-- missed/wrong-way attributes while it shows, so a stuck step can't run on.
function RaceTutor.timeout(st: any): boolean
	if not (st.done or st.skipped) then
		st.done = true
		return true
	end
	return false
end
function RaceTutor.ghostAt(S: any, track: any, u: number)
	local n, f = S.CHECKPOINTS, (u % 1) * S.CHECKPOINTS
	local i = math.floor(f)
	local s, k1 = f - i, i + 1
	local t, k2 = s * s * (3 - 2 * s), k1 % n + 1
	local c1, r1 = S.checkpoint(track, k1), S.ring(track, k1)
	local c2, r2, p = S.checkpoint(track, k2), S.ring(track, k2), S.at(track, u)
	local function b(q: string)
		return p[q] + (r1[q] - c1[q]) * (1 - t) + (r2[q] - c2[q]) * t
	end
	return { x = b("x"), y = b("y"), z = b("z") }
end
function RaceTutor.mount(env: any, remotes: any, pad: BasePart)
	local RS, Run = game:GetService("ReplicatedStorage"), game:GetService("RunService")
	local Players = game:GetService("Players")
	local Sim, Fw = RS.Simulator, RS.Framework
	local S, track, Theme = require(Sim.RaceTrack), require(Sim.RaceTracks)[1], require(Sim.Theme)
	local layer = env.layers.get("Game")
	local origin, lapLen = S.origin(pad, CFrame), S.length(track)
	local function toW(p: any)
		return origin * Vector3.new(p.x, p.y, p.z)
	end
	local overlay = require(script.Parent.ui.TutorOverlay).mount({
		rbx = env.rbx,
		name = "RaceTutor",
		Theme = Theme,
		tokens = Theme.base,
		phone = require(Fw.device.Device).read().smallScreen,
		Fit = require(Fw.device.Fit),
		slot = require(Sim.Slots).raceTutor, -- the slim pill: clear of the boost zone
		layer = layer,
		slim = true, -- one dark line, no dots, no reticle deps (#1902 R15)
	})
	-- A kit-styled chip hanging off the pill's right end: a 44 px hit button with a
	-- ~30 px dark chip inside it, one 14 px bold line — no TextScaled (#1902 R15).
	local skip = Instance.new("TextButton")
	skip.Name, skip.Visible = "RaceTutorSkip", false
	skip.BackgroundTransparency = 1
	skip.AnchorPoint = Vector2.new(0, 0.5)
	skip.Position = UDim2.new(1, 8, 0.5, 0) -- device-check: ignore (8 px right of the pill)
	skip.Size = UDim2.fromOffset(56, 44) -- device-check: ignore (44 px hit pad, chip inside)
	skip.Parent = overlay.root
	Instance.new("UISizeConstraint", skip).MinSize = Vector2.new(44, 44)
	local chip = Instance.new("Frame")
	chip.AnchorPoint = Vector2.new(0, 0.5)
	chip.Position = UDim2.fromScale(0, 0.5) -- device-check: ignore (inside the hit pad)
	chip.Size = UDim2.new(1, 0, 0, 30) -- device-check: ignore (the chip's own px height)
	chip.BackgroundColor3 = Color3.fromHex(Theme.base.ink)
	chip.Parent = skip
	Instance.new("UICorner", chip).CornerRadius = UDim.new(0, Theme.radius.small)
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = Color3.fromHex(Theme.base.chalk), Theme.stroke.regular
	edge.Parent = chip
	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.Size = UDim2.fromScale(1, 1)
	tag.Text, tag.TextSize = RaceTutor.TEXT.skip, 14
	tag.TextColor3 = Color3.fromHex(Theme.textOn(Theme.base, "ink"))
	tag.FontFace, tag.Parent = Theme.font("label", Font, Enum), chip
	local ghost = Instance.new("Part")
	ghost.Name, ghost.Anchored, ghost.CanCollide = "RaceTutorGhost", true, false
	ghost.CastShadow, ghost.Transparency, ghost.Material = false, 0.55, Enum.Material.Neon
	ghost.Size, ghost.Color = Vector3.new(5, 0.3, 4), Color3.fromHex(Theme.base.accent)
	local eligible, racing, ghostU, lap, nextCp, run = false, false, 0, 1, 1, RaceTutor.new()
	local function syncUi()
		local step = if eligible and racing then RaceTutor.current(run) else nil
		overlay.render(step)
		skip.Visible, ghost.Parent = step ~= nil, if step then workspace else nil
		-- While a step shows, the HUD hushes Missed/WrongWay — the tutor itself is
		-- teaching the turn the flags would nag about (#1902 R11).
		Players.LocalPlayer:SetAttribute("RaceTutorial", if step then true else nil)
	end
	env.onRaceTutor = function(ev: string)
		if eligible and racing and RaceTutor.advance(run, ev) then
			syncUi() -- run.t is the tutorial's birth, not the step's: the cap is total
		end
	end
	skip.Activated:Connect(function()
		env.onRaceTutor("skip")
	end)
	remotes:WaitForChild("TutorialSync").OnClientEvent:Connect(function(payload: any)
		eligible = RaceTutor.shouldRun(payload)
		syncUi()
	end)
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(st: any)
		if type(st) == "table" and st.id == "race" then
			local was, nxt = racing, math.clamp(st.next or 1, 1, S.CHECKPOINTS)
			racing = st.phase == "racing"
			if racing ~= was then
				if racing then
					run, ghostU, lap, nextCp = RaceTutor.new(), 0, st.lap or 1, nxt
					run.t = os.clock()
				end
				syncUi()
			elseif racing and (st.lap ~= lap or nxt ~= nextCp) then
				lap, nextCp = st.lap or lap, nxt
				env.onRaceTutor("ring")
			end
		end
	end)
	Run.RenderStepped:Connect(function(dt: number)
		if eligible and racing then
			local step = RaceTutor.current(run)
			if step and os.clock() - (run.t or 0) > RaceTutor.TUTOR_SECS then
				if RaceTutor.timeout(run) then
					syncUi()
				end
			end
			if RaceTutor.current(run) ~= nil then
				ghostU = (ghostU + S.speedOf(track) * 0.95 * dt / lapLen) % 1
				local a, b =
					RaceTutor.ghostAt(S, track, ghostU), RaceTutor.ghostAt(S, track, ghostU + 0.01)
				ghost.CFrame = CFrame.lookAt(toW(a), toW(b))
			end
		end
	end)
end
return RaceTutor
