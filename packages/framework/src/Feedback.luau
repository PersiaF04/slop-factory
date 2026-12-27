--!strict
-- Game-feel kit (#295): every core action answers with a sound, a particle burst, a screen
-- punch or tween, and a number pop. plan() is pure so Lune can test it; play() builds the
-- Instances on the client. Sounds are engine-bundled defaults (rbxasset://), overridable.

local Accessibility = require("./Accessibility")

local Feedback = {}

export type Kind = "tap" | "reward" | "wow" | "fail"
export type Preset = { sound: string, speed: number, particles: number, punch: number, pop: number }
export type Plan = {
	sound: string,
	speed: number,
	particles: number,
	punch: number,
	tween: number,
	pop: { text: string, scale: number }?,
}

-- tap: any button; reward: currency or item in; wow: rare drop, evolve, transform; fail: the
-- comedy block's funny fails, a wobble rather than a hit.
Feedback.PRESETS = {
	tap = {
		sound = "rbxasset://sounds/electronicpingshort.wav",
		speed = 1.3,
		particles = 6,
		punch = 0,
		pop = 1,
	},
	reward = {
		sound = "rbxasset://sounds/electronicpingshort.wav",
		speed = 1,
		particles = 14,
		punch = 0.15,
		pop = 1.2,
	},
	wow = {
		sound = "rbxasset://sounds/victory.wav",
		speed = 1,
		particles = 40,
		punch = 0.6,
		pop = 1.8,
	},
	fail = {
		sound = "rbxasset://sounds/collide.wav",
		speed = 0.8,
		particles = 8,
		punch = 0.3,
		pop = 1,
	},
} :: { [Kind]: Preset }

-- A template's effects budget (#1146): `particles(emitter, n)` emits through its pool (capped,
-- none when gated) and `enabled()` is its motion gate (reduced motion, Effects: Lite), which
-- then also drops the punch and the bounce. Nil: bursts emit as planned.
export type Route = { particles: (emitter: any, count: number) -> number, enabled: () -> boolean }
local routed: Route? = nil
function Feedback.use(route: Route?)
	routed = route
end

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

-- "+1.2K" style text for a gain (or "-30" for a loss).
function Feedback.short(amount: number): string
	local size, tier = math.abs(amount), 1
	while size >= 1000 and tier < #SUFFIXES do
		size, tier = size / 1000, tier + 1
	end
	local digits = if tier == 1 or size >= 100
		then string.format("%d", math.floor(size))
		else string.format("%.1f", size)
	return `{if amount < 0 then "-" else "+"}{(string.gsub(digits, "%.0$", ""))}{SUFFIXES[tier]}`
end

-- What to play for `kind`: bigger amounts pop bigger (capped), and the player's motion
-- settings and a low-end device drop the shake, tween and most particles.
function Feedback.plan(
	kind: Kind,
	amount: number?,
	settings: Accessibility.Settings?,
	lowEnd: boolean?
): Plan
	local preset = Feedback.PRESETS[kind]
	assert(preset, `unknown feedback kind {kind}`)
	local prefs = settings or Accessibility.defaults()
	local still = routed ~= nil and not routed.enabled()
	local pop = nil
	if amount and amount ~= 0 then
		local grow = 1 + 0.12 * math.log10(math.max(math.abs(amount), 1))
		pop = { text = Feedback.short(amount), scale = math.min(preset.pop * grow, 2.5) }
	end
	return {
		sound = preset.sound,
		speed = preset.speed,
		particles = if lowEnd then math.ceil(preset.particles / 4) else preset.particles,
		punch = if lowEnd or still then 0 else Accessibility.shake(prefs, preset.punch),
		tween = if still then 0 else Accessibility.tween(prefs, 0.12 + preset.punch * 0.2),
		pop = pop,
	}
end

-- Plays `kind` for the core action `action` (the name the game-feel lint looks for).
-- opts.at is where particles burst (default: the local character), opts.target a GuiObject
-- to bounce. opts.quiet skips the sound (a gain that repeats every second must not ping each
-- time), and so does the player's Sound effects setting being off. opts.pitch scales the
-- preset's playback speed, for a cue that climbs as a streak builds (1 = the preset).
function Feedback.play(gui: Instance, action: string, kind: Kind, opts: { [string]: any }?)
	local o: { [string]: any } = opts or {}
	local plan = Feedback.plan(kind, o.amount, o.settings, o.lowEnd)
	local Players, Tween = game:GetService("Players"), game:GetService("TweenService")
	local muted = o.quiet or (o.settings and o.settings.soundEffects == false)
	if not muted then
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.PlaybackSpeed =
			action, o.sound or plan.sound, plan.speed * (o.pitch or 1)
		sound.Parent = gui -- under a PlayerGui ScreenGui, only this player hears it
		sound:Play()
		task.delay(3, sound.Destroy, sound)
	end
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local at = o.at or (character and character:FindFirstChild("HumanoidRootPart"))
	if at then
		local burst = Instance.new("ParticleEmitter")
		burst.Rate, burst.Speed, burst.Lifetime =
			0, NumberRange.new(6, 12), NumberRange.new(0.3, 0.6)
		burst.Parent = at
		if routed then
			routed.particles(burst, plan.particles)
		else
			burst:Emit(plan.particles)
		end
		task.delay(1, burst.Destroy, burst)
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and plan.punch > 0 then
		local offset = Vector3.new(plan.punch * (math.random() - 0.5), plan.punch * 0.5, 0)
		humanoid.CameraOffset = offset
		Tween:Create(humanoid, TweenInfo.new(0.2), { CameraOffset = Vector3.zero }):Play()
	end
	if o.target and plan.tween > 0 then
		local scale = o.target:FindFirstChild("FeedbackScale") or Instance.new("UIScale")
		scale.Name, scale.Scale, scale.Parent = "FeedbackScale", 1.15, o.target
		Tween:Create(scale, TweenInfo.new(plan.tween, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	if plan.pop then
		-- The gain rises from the button that earned it (o.target), not the middle of the
		-- screen where it covered the character; a small white number with an ink outline.
		local label = Instance.new("TextLabel")
		local target = o.target
		local from, to
		if target and target:IsA("GuiObject") and target.AbsoluteSize.X > 0 then
			local top = target.AbsolutePosition + Vector2.new(target.AbsoluteSize.X / 2, 0)
			from, to = UDim2.fromOffset(top.X, top.Y - 8), UDim2.fromOffset(top.X, top.Y - 56)
		else
			from, to = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.5, 0.32)
		end
		if routed and not routed.enabled() then
			to = from -- gated: the number fades in place instead of rising
		end
		label.AnchorPoint, label.Position = Vector2.new(0.5, 1), from
		label.Size = UDim2.fromOffset(150 * plan.pop.scale, 32 * plan.pop.scale)
		label.BackgroundTransparency, label.TextScaled, label.Text = 1, true, plan.pop.text
		label.TextColor3, label.ZIndex = Color3.new(1, 1, 1), 5
		Instance.new("UITextSizeConstraint", label).MinTextSize = 14
		local ink = Instance.new("UIStroke")
		ink.Thickness, ink.Parent = 2, label
		-- In screen pixels, so into the ScreenGui even when handed a scaled box inside it (#1198).
		label.Parent = if gui:IsA("GuiObject")
			then gui:FindFirstAncestorOfClass("ScreenGui") or gui
			else gui
		Tween:Create(label, TweenInfo.new(0.8), { Position = to, TextTransparency = 1 }):Play()
		Tween:Create(ink, TweenInfo.new(0.8), { Transparency = 1 }):Play()
		task.delay(0.8, label.Destroy, label)
	end
end

return Feedback
