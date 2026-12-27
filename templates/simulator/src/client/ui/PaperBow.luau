--!strict
-- PaperBow (#1139, part of #1131): one drawn paper bow for a kite tail. Two diamond wings with
-- an ink hairline meet at an ink knot. Unlit it is plain paper; lit it turns green, or gold
-- for the tail's goal bow. Original art: no image, a few Frames, so it tints with the tokens.
--
--   local bow = PaperBow.new(env, { theme = Theme, goal = i == count })
--   bow.root.Parent = tail; bow.paint(true)
local PaperBow = {}

PaperBow.WING = 0.42 -- a wing's side, of the bow's height (a diamond spans 1.41 of it)
PaperBow.KNOT = 0.26 -- the knot's diameter, of the bow's height

export type Env = { rbx: any } -- Instance/UDim2/UDim/Vector2/Color3

function PaperBow.new(env: Env, o: { theme: any, tokens: any?, goal: boolean?, name: string? })
	local rbx, Theme = env.rbx, o.theme
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local t = o.tokens or Theme.base
	local function part(parent: any, x: number, size: number, z: number): any
		local f = rbx.Instance.new("Frame")
		f.AnchorPoint, f.ZIndex = Vector2.new(0.5, 0.5), z
		f.Position = UDim2.fromScale(x, 0.5) -- device-check: ignore (inside the bow)
		f.Size = UDim2.fromScale(size, size)
		f.Parent = parent
		return f
	end
	local root = rbx.Instance.new("Frame")
	root.Name, root.BackgroundTransparency = o.name or "Bow", 1
	root.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY
	local wings = {}
	for side = 0, 1 do
		local wing = part(root, 0.5 + (side * 2 - 1) * PaperBow.WING * 0.52, PaperBow.WING, 3)
		wing.Name, wing.Rotation = if side == 0 then "WingL" else "WingR", 45
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness = hex(t.ink), Theme.stroke.hairline
		edge.Parent = wing
		wings[side + 1] = wing
	end
	local knot = part(root, 0.5, PaperBow.KNOT, 4)
	knot.Name, knot.BackgroundColor3 = "Knot", hex(t.ink)
	local round = rbx.Instance.new("UICorner")
	round.CornerRadius, round.Parent = rbx.UDim.new(0.5, 0), knot

	local bow = { root = root, lit = false }
	-- Lit or unlit; the tail calls this only when the state changes.
	function bow.paint(on: boolean)
		bow.lit = on
		local colour = if not on then t.paper elseif o.goal then t.premium else t.buy
		for _, wing in wings do
			wing.BackgroundColor3 = hex(colour)
		end
	end
	bow.paint(false)
	return bow
end

return table.freeze(PaperBow)
