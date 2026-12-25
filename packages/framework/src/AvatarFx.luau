--!strict
-- Avatar transformation effects (#208 part 8) on the player's own Roblox avatar, client-side
-- and display only (the server owns tiers, timing and multipliers; see Transform.luau). A
-- charge-up shakes the camera and grows the aura, then the form tints the hair and eyes in the
-- tier's palette and holds the full aura in the tier's shape. Shapes and shake are pure, so
-- Lune can test them; charge() and form() only build Instances.

local AvatarFx = {}

export type Shape = { speed: number, spread: number, rise: number, rate: number, size: number }
export type Palette = { aura: string, hair: string, eyes: string }

-- Aura shapes a tier names: flickering rising flames, a crackle all round, a slow wide glow.
AvatarFx.SHAPES = {
	ember = { speed = 2, spread = 25, rise = 6, rate = 30, size = 1.2 },
	storm = { speed = 8, spread = 180, rise = 0, rate = 50, size = 0.6 },
	halo = { speed = 0.5, spread = 10, rise = 1, rate = 20, size = 2.5 },
} :: { [string]: Shape }

function AvatarFx.shape(name: string?): Shape
	return AvatarFx.SHAPES[name or "ember"] or AvatarFx.SHAPES.ember
end

-- Camera offset (studs) `t` seconds into a charge-up of `seconds`: it builds to `strength`
-- and stops when the form bursts out.
function AvatarFx.shake(t: number, seconds: number, strength: number): (number, number)
	if t <= 0 or t >= seconds then
		return 0, 0
	end
	local amplitude = strength * t / seconds
	return amplitude * math.sin(t * 53), amplitude * math.cos(t * 41)
end

local function aura(root: BasePart, shape: Shape, colour: string): ParticleEmitter
	local emitter = root:FindFirstChild("TransformAura") :: ParticleEmitter?
	local made = emitter or Instance.new("ParticleEmitter")
	made.Name, made.LightEmission, made.Lifetime = "TransformAura", 0.8, NumberRange.new(0.4, 0.9)
	made.Color, made.Size =
		ColorSequence.new(Color3.fromHex(colour)), NumberSequence.new(shape.size, 0)
	made.Speed, made.SpreadAngle =
		NumberRange.new(shape.speed), Vector2.new(shape.spread, shape.spread)
	made.Acceleration, made.Rate = Vector3.new(0, shape.rise, 0), shape.rate
	made.Parent = root
	return made
end

-- The charge-up: the aura grows from a fifth to full and the camera shakes up to `shake` studs
-- (pass 0 for low-end devices or players who turned shake off). Calls `burst` as the form starts.
function AvatarFx.charge(
	character: Model,
	palette: Palette,
	shapeName: string?,
	seconds: number,
	shake: number,
	burst: () -> ()
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		local shape, started = AvatarFx.shape(shapeName), os.clock()
		local emitter = aura(root, shape, palette.aura)
		local connection
		connection = game:GetService("RunService").RenderStepped:Connect(function()
			local t = os.clock() - started
			emitter.Rate = shape.rate * (0.2 + 0.8 * math.min(t / seconds, 1))
			local x, y = AvatarFx.shake(t, seconds, shake)
			humanoid.CameraOffset = Vector3.new(x, y, 0)
			if t >= seconds then
				connection:Disconnect()
				burst()
			end
		end)
	else
		burst()
	end
end

-- The form for `seconds`: full aura, hair accessories and the face tinted in the palette.
function AvatarFx.form(character: Model, palette: Palette, shapeName: string?, seconds: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local made: { Instance } = { aura(root, AvatarFx.shape(shapeName), palette.aura) }
		for _, accessory in character:GetChildren() do
			if
				accessory:IsA("Accessory")
				and accessory.AccessoryType == Enum.AccessoryType.Hair
			then
				local tint = Instance.new("Highlight")
				tint.FillColor, tint.FillTransparency = Color3.fromHex(palette.hair), 0.35
				tint.OutlineTransparency, tint.Parent = 1, accessory
				table.insert(made, tint)
			end
		end
		local head = character:FindFirstChild("Head")
		local face = head and head:FindFirstChildOfClass("Decal")
		if face then
			face.Color3 = Color3.fromHex(palette.eyes)
		end
		task.delay(seconds, function()
			for _, instance in made do
				instance:Destroy()
			end
			if face then
				face.Color3 = Color3.new(1, 1, 1)
			end
		end)
	end
end

return AvatarFx
