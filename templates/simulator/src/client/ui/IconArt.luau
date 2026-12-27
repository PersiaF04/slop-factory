--!strict
-- IconArt (#1194): builds one shared/Icons medallion from Frames, once per HUD control (never per
-- frame). A paper coin with an ink rim and a soft top-lit sheen, sitting on an offset ink
-- shadow so it reads as cut card lifted off the HUD; every shape on it a token-coloured Frame
-- with a hairline ink seam. Square by UIAspectRatioConstraint: the caller sizes it.
--
--   local icon = IconArt.new(env, Icons.currency("Breeze"))
--   icon.frame.Parent = row
--   icon.bump()     -- a pulse and a little paper wobble; settles at once under reduced motion
--   icon.wobble()   -- the wobble alone, when the caller already pulses a parent

local IconArt = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Enum
	motion: any, -- env.motion: enabled, scale, tween
	theme: any, -- ReplicatedStorage.Simulator.Theme
	tokens: any?, -- Theme tokens; theme.base by default (an event theme recolours the set)
}
export type IconArt = { frame: any, bump: () -> (), wobble: () -> () }

IconArt.LIFT = 0.07 -- the shadow's drop, in the icon's Scale
IconArt.WOBBLE = 9 -- degrees the coin tips before the pulse settles it

local function round(rbx: any, frame: any)
	local corner = rbx.Instance.new("UICorner")
	corner.CornerRadius = rbx.UDim.new(1, 0)
	corner.Parent = frame
end
local function seam(rbx: any, frame: any, colour: any, thickness: number)
	local stroke = rbx.Instance.new("UIStroke")
	stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
	stroke.Color, stroke.Thickness, stroke.Parent = colour, thickness, frame
end
local function cut(rbx: any, name: string, parent: any, colour: any): any
	local frame = rbx.Instance.new("Frame")
	frame.Name, frame.BorderSizePixel = name, 0
	frame.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = colour
	frame.Parent = parent
	return frame
end

function IconArt.new(env: Env, art: any): IconArt
	local rbx, Theme = env.rbx, env.theme
	local UDim2 = rbx.UDim2
	local tokens = env.tokens or Theme.base
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local ink = hex("ink")

	local frame = rbx.Instance.new("Frame")
	frame.Name, frame.BackgroundTransparency = "Icon", 1
	local square = rbx.Instance.new("UIAspectRatioConstraint")
	square.Parent = frame

	local shadow = cut(rbx, "Shadow", frame, ink)
	shadow.BackgroundTransparency = 0.45
	shadow.Position = UDim2.fromScale(0.5, 0.5 + IconArt.LIFT) -- device-check: ignore (art)
	shadow.Size = UDim2.fromScale(0.9, 0.9)
	round(rbx, shadow)

	local chit = cut(rbx, "Chit", frame, hex(art.chit))
	chit.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (art)
	chit.Size = UDim2.fromScale(0.9, 0.9)
	round(rbx, chit)
	seam(rbx, chit, ink, Theme.stroke.regular)
	-- Top-lit card: chalk at the top fading to a little ink at the foot (a multiply, so the
	-- chit token still decides the hue).
	local sheen = rbx.Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = rbx.ColorSequence.new(
		hex("chalk"),
		rbx.Color3.fromHex(Theme.mix(tokens.chalk, tokens.ink, 0.18))
	)
	sheen.Parent = chit

	for i, piece in art.pieces do
		local shape = cut(rbx, `Cut{i}`, chit, hex(piece.tone))
		if piece.head then -- a diamond seen through a window cut at its middle: a flat-based triangle
			shape.BackgroundTransparency, shape.ClipsDescendants = 1, true
			for _, c in shape:GetChildren() do
				if c:IsA("UICorner") or c:IsA("UIStroke") then
					c:Destroy()
				end
			end
			local d = rbx.Instance.new("Frame")
			d.Name, d.AnchorPoint, d.Rotation = "Diamond", rbx.Vector2.new(0.5, 0.5), 45
			d.Position = rbx.UDim2.fromScale(0.5, 1) -- device-check: ignore (its centre on the base line)
			d.Size = rbx.UDim2.fromScale(1 / math.sqrt(2), 1 / math.sqrt(2)) -- device-check: ignore (inside a chit)
			d.SizeConstraint = rbx.Enum.SizeConstraint.RelativeXX
			d.BackgroundColor3, d.BorderSizePixel = hex(piece.tone), 0
			d.Parent = shape
		end
		shape.Position = UDim2.fromScale(piece.x, piece.y) -- device-check: ignore (art)
		shape.Size = UDim2.fromScale(piece.w, piece.h)
		shape.Rotation, shape.ZIndex = piece.r, i + 1
		if piece.round then
			round(rbx, shape)
		end
		if piece.tone ~= "ink" and not art.merge then
			seam(rbx, shape, ink, Theme.stroke.hairline)
		end
	end

	local icon = { frame = frame }
	function icon.wobble()
		if env.motion.enabled() then
			chit.Rotation = -IconArt.WOBBLE
		end
		env.motion.tween(chit, "pulse", { Rotation = 0 })
	end
	function icon.bump()
		env.motion.scale(frame, "pulse")
		icon.wobble()
	end
	return table.freeze(icon :: any) :: IconArt
end

return table.freeze(IconArt)
