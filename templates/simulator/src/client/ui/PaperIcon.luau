--!strict
-- PaperIcon (#1184): draws any ShopArt-format icon (#1176: a disc of `back` holding paper
-- scraps) as plain Frames, for the Robux store's emblems and any card that wants the same
-- cut-paper look. A kraft under-disc drops below for depth, the disc has an ink rim, round
-- scraps are ellipses and `edge` scraps get a hairline ink cut. All Scale, so it fits any
-- square the caller sizes; static, so it costs nothing per frame.
--
--   local art = PaperIcon.new(env, Emblems.vip)
--   art.Size = UDim2.fromScale(1, 1); art.Parent = card    -- square via its aspect constraint

local PaperIcon = {}

PaperIcon.DROP = 0.06 -- the under-disc's drop, as a share of the icon
PaperIcon.CORNER = 0.25 -- a square scrap's corner, as a share of its short side

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum
	theme: any, -- ReplicatedStorage.Simulator.Theme
	tokens: any?, -- Theme tokens (an event theme); theme.base by default
}

function PaperIcon.new(env: Env, icon: any): any
	local rbx, Theme = env.rbx, env.theme
	local tokens = env.tokens or Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local function frame(name: string, parent: any, colour: string, round: boolean?): any
		local f = rbx.Instance.new("Frame")
		f.Name, f.BorderSizePixel = name, 0
		f.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = rbx.Color3.fromHex(tokens[colour])
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius = rbx.UDim.new(if round then 1 else PaperIcon.CORNER, 0)
		corner.Parent = f
		f.Parent = parent
		return f
	end
	local function cut(f: any, thickness: number)
		local stroke = rbx.Instance.new("UIStroke")
		stroke.Color = rbx.Color3.fromHex(tokens.ink)
		stroke.Thickness = thickness
		stroke.LineJoinMode = rbx.Enum.LineJoinMode.Round
		stroke.Parent = f
	end

	local root = rbx.Instance.new("Frame")
	root.Name, root.BackgroundTransparency = "PaperIcon", 1
	local aspect = rbx.Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = root

	local under = frame("Under", root, "kraft", true)
	under.Size = UDim2.fromScale(1, 1)
	under.Position = UDim2.fromScale(0.5, 0.5 + PaperIcon.DROP) -- device-check: ignore (inside the icon)
	local disc = frame("Disc", root, icon.back, true)
	disc.Size = UDim2.fromScale(1, 1)
	disc.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (inside the icon)
	disc.ZIndex = 2
	cut(disc, Theme.stroke.regular)
	for i, s in icon.shapes do
		local scrap = frame(`Scrap{i}`, disc, s.colour, s.round)
		scrap.Size = UDim2.fromScale(s.w, s.h)
		scrap.Position = UDim2.fromScale(s.x, s.y) -- device-check: ignore (inside the icon)
		scrap.Rotation = s.rot or 0
		scrap.ZIndex = i + 1
		if s.edge then
			cut(scrap, Theme.stroke.hairline)
		end
	end
	return root
end

return table.freeze(PaperIcon)
