--!strict
-- Signposts at the hub's junctions (#1193, part of #1175): where each path leaves the plaza, a
-- fluted kraft post with a folded cap and up to three paper boards, each in its zone's hue
-- and tipped with a diamond point, aimed at that zone's gate (shared/ZoneGates.posts plans
-- them). The zone's spec name reads on both faces, so it localizes like every spec name
-- (Localization.csv). About 9 anchored parts a post, built once at server start; each post
-- streams in whole. `rbx` holds the engine types (Lune builds it).
local GateSigns = {}

GateSigns.SIZE = { post = 1.2, height = 10, board = 7, thick = 0.4, rise = 1.5 } -- studs

local function part(rbx: any, into: any, name: string, size: any, at: any, hex: string): any
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
	p.Color, p.Material = rbx.Color3.fromHex(hex), rbx.Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = into
	return p
end

local function label(rbx: any, theme: any, board: any, face: any, text: string, ink: string)
	local gui = rbx.Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.PixelsPerStud = face, 0, 40
	local t = rbx.Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency = rbx.UDim2.fromScale(0.86, 0.9), 1
	t.Position = rbx.UDim2.fromScale(0.04, 0.05) -- device-check: ignore (inside a SurfaceGui)
	t.Text, t.TextScaled, t.FontFace = text, true, theme.font("heading", rbx.Font, rbx.Enum)
	t.TextColor3 = rbx.Color3.fromHex(ink)
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = rbx.Color3.fromHex(theme.base.ink), theme.stroke.regular
	stroke.Parent, t.Parent, gui.Parent = t, gui, board
end

-- One post at `p` (ZoneGates.Post) on grass at height `top`. `hue(zoneId)` is ZoneTheme.hue
-- and `name(zoneId)` the zone's spec name.
function GateSigns.post(rbx: any, theme: any, into: any, p: any, top: number, hue: any, name: any)
	local base, C, V, S = theme.base, rbx.CFrame.new, rbx.Vector3.new, GateSigns.SIZE
	local sign = rbx.Instance.new("Model")
	sign.Name, sign.ModelStreamingMode = "Signpost", rbx.Enum.ModelStreamingMode.Atomic
	local foot = C(p.x, top, p.z)
	local post = part(
		rbx,
		sign,
		"Post",
		V(S.post, S.height, S.post),
		foot * C(0, S.height / 2, 0),
		base.kraft
	)
	post.CanCollide = true
	local turn = rbx.CFrame.Angles(0, math.pi / 4, 0)
	local pleat = theme.mix(base.kraft, base.paper, 0.45) -- the folded inner pleat catches light
	part(
		rbx,
		sign,
		"Pleat",
		V(S.post * 0.8, S.height - 0.6, S.post * 0.8),
		post.CFrame * turn,
		pleat
	)
	local cap = V(S.post * 1.5, 0.8, S.post * 1.5)
	part(rbx, sign, "Cap", cap, foot * C(0, S.height + 0.4, 0) * turn, base.accent)
	for i, b in p.boards do
		local colour = theme.legible(hue(b.zone), base.chalk) -- the chalk name always reads
		local at = foot
			* C(0, S.height - 1 - (i - 1) * S.rise, 0)
			* rbx.CFrame.Angles(0, -b.angle, 0)
		local size = V(S.board, S.rise - 0.25, S.thick)
		local board = part(rbx, sign, "Board", size, at * C(S.post / 2 + S.board / 2, 0, 0), colour)
		local tip = at * C(S.post / 2 + S.board, 0, 0) * rbx.CFrame.Angles(0, 0, math.pi / 4)
		part(rbx, sign, "Tip", V(size.Y * 0.71, size.Y * 0.71, S.thick), tip, colour)
		board:SetAttribute("Zone", b.zone)
		for _, face in { rbx.Enum.NormalId.Front, rbx.Enum.NormalId.Back } do
			label(rbx, theme, board, face, name(b.zone), base.chalk)
		end
	end
	sign.PrimaryPart, sign.Parent = post, into
	return sign
end

-- Every planned post into a Signposts model in `island` (the Patchwork Sky tilts it too).
function GateSigns.build(
	rbx: any,
	theme: any,
	island: any,
	posts: { any },
	top: number,
	hue: any,
	name: any
): any
	local root = rbx.Instance.new("Model")
	root.Name = "Signposts"
	for _, p in posts do
		GateSigns.post(rbx, theme, root, p, top, hue, name)
	end
	root.Parent = island
	return root
end

return GateSigns
