--!strict
-- Effects that play a style preset (Style.luau) in game: the screen transition (a fade, or
-- speed lines bursting from the centre), the impact flash on a big hit, and an aura on a
-- character. Geometry is pure (speedLines) so Lune can test it; play() only builds Instances.

local Style = require("./Style")

local StyleFx = {}

export type Line = { angle: number, length: number, width: number }

-- `count` lines spread evenly round the centre, with a seeded jitter in angle and length so
-- the burst looks hand-drawn but is the same every time. Lengths are a share of the screen.
function StyleFx.speedLines(count: number, seed: number): { Line }
	local state = seed % 2147483646 + 1
	local function next(): number
		state = state * 48271 % 2147483647
		return state / 2147483647
	end
	local lines = {}
	for i = 1, count do
		table.insert(lines, {
			angle = (i - 1) * 360 / count + (next() - 0.5) * 360 / count * 0.6,
			length = 0.35 + next() * 0.25,
			width = 0.004 + next() * 0.004,
		})
	end
	return lines
end

local function overlay(gui: Instance, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Size, frame.BackgroundTransparency, frame.ZIndex = UDim2.fromScale(1, 1), 1, zIndex
	frame.Parent = gui
	return frame
end

-- The preset's transition over `gui`: speed lines or a fade, gone after its seconds.
function StyleFx.transition(gui: Instance, preset: Style.Preset)
	local frame = overlay(gui, 9)
	if preset.transition.kind == "speedLines" then
		for _, line in StyleFx.speedLines(24, 7) do
			local bar = Instance.new("Frame")
			bar.AnchorPoint, bar.Position = Vector2.new(0, 0.5), UDim2.fromScale(0.5, 0.5)
			bar.Size, bar.Rotation = UDim2.fromScale(line.length, line.width), line.angle
			bar.BackgroundColor3, bar.BorderSizePixel = Color3.new(1, 1, 1), 0
			bar.Parent = frame
		end
	else
		frame.BackgroundColor3, frame.BackgroundTransparency = Color3.new(0, 0, 0), 0.4
	end
	task.delay(preset.transition.seconds, frame.Destroy, frame)
end

-- A white flash for the preset's impact frame (nothing when it is 0).
function StyleFx.impact(gui: Instance, preset: Style.Preset)
	if preset.impactFrame <= 0 then
		return
	end
	local frame = overlay(gui, 10)
	frame.BackgroundColor3, frame.BackgroundTransparency = Color3.new(1, 1, 1), 0.2
	task.delay(preset.impactFrame, frame.Destroy, frame)
end

-- Sets the aura on `part` for a power tier (1 = weakest); tier 0 removes it.
function StyleFx.aura(part: BasePart, preset: Style.Preset, tier: number)
	local emitter = part:FindFirstChild("StyleAura") :: ParticleEmitter?
	if tier <= 0 then
		if emitter then
			emitter:Destroy()
		end
		return
	end
	local aura = Style.aura(preset, tier)
	local made = emitter or Instance.new("ParticleEmitter")
	made.Name, made.LightEmission, made.Lifetime = "StyleAura", 0.8, NumberRange.new(0.4, 0.8)
	made.Color = ColorSequence.new(Color3.fromHex(aura.color))
	made.Size, made.Rate = NumberSequence.new(aura.size * 0.3, 0), aura.rate
	made.Parent = part
end

return StyleFx
