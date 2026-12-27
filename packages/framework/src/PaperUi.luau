--!strict
-- Paper-craft sky builders (#852 C): torn-paper sail panels hung on swaying string, and a
-- level bar drawn as a kite tail of bows. Shapes come from PaperCraft; colours, font and
-- strokes from the Theme, through Ui's `face` and `ink`. `env` is Ui's Env.

local PaperCraft = require("./PaperCraft")
local Theme = require("./Theme")
local Ui = require("./Ui")

local PaperUi = {}

PaperUi.STRING = 24 -- px of string above a sail at UIScale 1
PaperUi.WIDTH = 240 -- px a sail's edge is torn and stitched for; Scale sizes stretch it

local function strip(
	env: Ui.Env,
	parent: any,
	fill: string,
	x: number,
	y: number,
	w: number,
	h: number
)
	local rbx = env.rbx
	local f = rbx.Instance.new("Frame")
	f.BackgroundColor3, f.BorderSizePixel = rbx.Color3.fromHex(fill), 0
	f.Position, f.Size = rbx.UDim2.fromOffset(x, y), rbx.UDim2.fromOffset(w, h)
	f.Parent = parent
	return f
end

-- A sail panel named `name` (its seed): a paper face leaning by PaperCraft.tilt, a torn bottom
-- edge of notches, a stitched line under the top and a string up to where it hangs. Returns the
-- sail, its body for content, and `sway(t, wind)` to swing it on its string each frame.
function PaperUi.sail(
	env: Ui.Env,
	opts: { name: string, title: string? }
): (any, any, (number, number) -> ())
	local rbx, theme = env.rbx, env.theme
	local sail = rbx.Instance.new("Frame")
	sail.Name = opts.name
	Ui.face(env, sail, theme.primary, 2) -- cut paper: nearly square corners
	local tilt = PaperCraft.tilt(opts.name)
	sail.Rotation = tilt
	local tear = rbx.Instance.new("Frame") -- notches hang below the bottom edge
	tear.Name, tear.BackgroundTransparency = "Tear", 1
	tear.Position, tear.Size =
		rbx.UDim2.fromScale(0, 1), rbx.UDim2.new(1, 0, 0, PaperCraft.NOTCH.max)
	tear.Parent = sail
	local depths = PaperCraft.tear(opts.name, PaperUi.WIDTH)
	local n = #depths
	for i, depth in depths do
		local notch = strip(env, tear, theme.primary, 0, 0, 0, depth)
		notch.Position = rbx.UDim2.fromScale((i - 1) / n, 0)
		notch.Size = rbx.UDim2.new(1 / n, 0, 0, depth)
	end
	local stitch = rbx.Instance.new("Frame")
	stitch.Name, stitch.BackgroundTransparency = "Stitch", 1
	stitch.Position, stitch.Size = rbx.UDim2.fromOffset(0, 6), rbx.UDim2.new(1, 0, 0, 2)
	stitch.Parent = sail
	for _, dash in PaperCraft.stitches(PaperUi.WIDTH, 6, 4) do
		local d = strip(env, stitch, Theme.lift(theme.primary, 0.6), 0, 0, 0, 2)
		d.Position = rbx.UDim2.fromScale(dash[1] / PaperUi.WIDTH, 0)
		d.Size = rbx.UDim2.new((dash[2] - dash[1]) / PaperUi.WIDTH, 0, 0, 2)
	end
	local cord = strip(env, sail, theme.outline, 0, 0, 2, PaperUi.STRING)
	cord.Name, cord.AnchorPoint = "String", rbx.Vector2.new(0.5, 1)
	cord.Position = rbx.UDim2.fromScale(0.5, 0)
	local body = rbx.Instance.new("Frame")
	body.Name, body.BackgroundTransparency = "Body", 1
	body.Position, body.Size = rbx.UDim2.fromOffset(8, 12), rbx.UDim2.new(1, -16, 1, -16)
	body.Parent = sail
	if opts.title then
		local title = rbx.Instance.new("TextLabel")
		title.Name, title.BackgroundTransparency, title.Text = "Title", 1, opts.title
		Ui.ink(env, title, "title")
		title.Size = rbx.UDim2.new(1, 0, 0, theme.text.title + 8)
		title.Parent = body
	end
	return sail,
		body,
		function(t: number, wind: number)
			sail.Rotation = tilt + PaperCraft.sway(opts.name, t, wind)
		end
end

-- The level bar as a tail of `count` bows, each an accent fill inside a dark knot. Returns the
-- tail and `set(progress 0..1)`, which fills whole bows and the next one part way.
function PaperUi.bowTail(env: Ui.Env, opts: { count: number }): (any, (number) -> ())
	local rbx, theme = env.rbx, env.theme
	local tail = rbx.Instance.new("Frame")
	tail.Name, tail.BackgroundTransparency = "BowTail", 1
	local list = rbx.Instance.new("UIListLayout")
	list.FillDirection, list.Padding = rbx.Enum.FillDirection.Horizontal, rbx.UDim.new(0, 4)
	list.SortOrder = rbx.Enum.SortOrder.LayoutOrder
	list.Parent = tail
	local fills = {}
	for i = 1, opts.count do
		local bow = rbx.Instance.new("Frame")
		bow.Name, bow.LayoutOrder = `Bow{i}`, i
		Ui.face(env, bow, theme.shade, theme.corner)
		bow.Size = rbx.UDim2.new(1 / opts.count, -4, 1, 0)
		local fill = strip(env, bow, theme.accent, 0, 0, 0, 0)
		fill.Name, fill.Size = "Fill", rbx.UDim2.fromScale(0, 1)
		bow.Parent = tail
		fills[i] = fill
	end
	return tail,
		function(progress: number)
			local b = PaperCraft.bows(progress, opts.count)
			for i, fill in fills do
				local x = if i <= b.full then 1 elseif i == b.full + 1 then b.part else 0
				fill.Size = rbx.UDim2.fromScale(x, 1)
			end
		end
end

-- Dress an existing panel as a hanging sail without touching its contents: a torn hem
-- below the bottom edge, a stitched line under the top edge and a cord hanging up from
-- the top centre — all decoration, so a card full of text never tilts or shifts (#852 C,
-- calmer after the #962 playtest). `fill` is the card's own hex, so the hem reads as one
-- cut piece. Returns `sway(t, wind)` swinging just the cord on its top anchor.
function PaperUi.sailDress(
	env: Ui.Env,
	card: any,
	seed: string,
	fill: string
): (number, number) -> ()
	local rbx = env.rbx
	local hem = rbx.Instance.new("Frame")
	hem.Name, hem.BackgroundTransparency = "Tear", 1
	hem.Position, hem.Size = rbx.UDim2.fromScale(0, 1), rbx.UDim2.new(1, 0, 0, PaperCraft.NOTCH.max)
	hem.Parent = card
	local depths = PaperCraft.tear(seed, PaperUi.WIDTH)
	for i, depth in depths do
		local notch = strip(env, hem, fill, 0, 0, 0, depth)
		notch.Position = rbx.UDim2.fromScale((i - 1) / #depths, 0)
		notch.Size = rbx.UDim2.new(1 / #depths, 0, 0, depth)
	end
	local stitch = rbx.Instance.new("Frame")
	stitch.Name, stitch.BackgroundTransparency = "Stitch", 1
	stitch.Position, stitch.Size = rbx.UDim2.fromOffset(0, 5), rbx.UDim2.new(1, 0, 0, 2)
	stitch.Parent = card
	local thread = Theme.lift(fill, 0.55)
	for _, dash in PaperCraft.stitches(PaperUi.WIDTH, 6, 4) do
		local d = strip(env, stitch, thread, 0, 0, 0, 2)
		d.Position = rbx.UDim2.fromScale(dash[1] / PaperUi.WIDTH, 0)
		d.Size = rbx.UDim2.new((dash[2] - dash[1]) / PaperUi.WIDTH, 0, 0, 2)
	end
	local cord = strip(env, card, env.theme.outline, 0, 0, 2, PaperUi.STRING)
	cord.Name, cord.AnchorPoint = "String", rbx.Vector2.new(0.5, 1)
	cord.Position = rbx.UDim2.fromScale(0.5, 0)
	return function(t: number, wind: number)
		cord.Rotation = PaperCraft.sway(seed, t, wind)
	end
end

PaperUi.TUG = 4 -- px a pressed kite is pulled down its string
-- `under` layout, as fractions of the button's height: the kite's centre and side, and where the
-- label strip starts. A side-s square turned 45 degrees spans s * 1.414, so the diamond runs
-- from 0.02 to 0.58 and the label never touches it.
PaperUi.UNDER = { y = 0.3, size = 0.4, label = 0.62 }

-- A paper kite button named `name` (its seed): a diamond sail behind the label, with a bow
-- tail below. Press tugs the kite down its string (and Ui.lively shrinks it); release lets it
-- fly back. Returns the wrapper, the TextButton and `flutter(t, wind)` to swing it.
function PaperUi.kiteButton(
	env: Ui.Env,
	opts: { name: string, text: string, onTap: (() -> ())?, under: boolean? }
): (any, any, (number, number) -> ())
	local rbx, theme = env.rbx, env.theme
	local wrap = rbx.Instance.new("Frame")
	wrap.Name, wrap.BackgroundTransparency = opts.name, 1
	local kite = rbx.Instance.new("Frame")
	kite.Name = "Kite"
	Ui.face(env, kite, theme.primary, 2)
	kite.AnchorPoint, kite.Rotation = rbx.Vector2.new(0.5, 0.5), 45
	-- A square at 0.7 of the button turned 45 degrees spans its full width corner to corner.
	-- `under` shrinks the kite into the top square and bottom-aligns the label in the strip
	-- below it — for menu slots too wide for a full diamond (#962 lesson: labels never spill).
	if opts.under then
		local u = PaperUi.UNDER
		kite.Position, kite.Size =
			rbx.UDim2.fromScale(0.5, u.y), rbx.UDim2.fromScale(u.size, u.size)
	else
		kite.Position, kite.Size = rbx.UDim2.fromScale(0.5, 0.5), rbx.UDim2.fromScale(0.7, 0.7)
	end
	local square = rbx.Instance.new("UIAspectRatioConstraint")
	square.Parent, kite.Parent = kite, wrap
	local bow = strip(env, wrap, theme.accent, 0, 0, 8, 8)
	bow.Name, bow.AnchorPoint = "Bow", rbx.Vector2.new(0.5, 0)
	bow.Position = rbx.UDim2.fromScale(0.5, if opts.under then PaperUi.UNDER.label - 0.04 else 1)
	local b = rbx.Instance.new("TextButton")
	b.BackgroundTransparency, b.Text = 1, opts.text
	b.Size = rbx.UDim2.fromScale(1, 1)
	if opts.under then
		-- The label lives in the strip under the diamond: padding keeps scaled text out of it.
		b.TextYAlignment = rbx.Enum.TextYAlignment.Bottom
		local pad = rbx.Instance.new("UIPadding")
		pad.PaddingTop, pad.Parent = rbx.UDim.new(PaperUi.UNDER.label, 0), b
	end
	Ui.ink(env, b, "body")
	if opts.onTap then
		Ui.on(env, b, "Activated", opts.onTap)
	end
	local centre = kite.Position
	Ui.on(env, b, "InputBegan", function(input: any)
		if input.UserInputState == rbx.Enum.UserInputState.Begin then
			kite.Position = centre + rbx.UDim2.fromOffset(0, PaperUi.TUG)
		end
	end)
	Ui.on(env, b, "InputEnded", function()
		kite.Position = centre
	end)
	Ui.lively(env, b)
	b.Parent = wrap
	return wrap,
		b,
		function(t: number, wind: number)
			kite.Rotation = 45 + PaperCraft.sway(opts.name, t, wind)
		end
end

PaperUi.NODE = 24 -- px across a journey node at UIScale 1: room for "50" at the 14 px floor

-- The Sky Journey HUD path (#852 E): `size` nodes on a winding string, the next prize's text
-- and a kite Claim button (shown only once the next node is reached). The caller passes
-- player-facing text from its spec or string table. Returns the path and
-- `set(node?, reached, progress, total, prize?)`, fed straight from the template's
-- `SkyJourney.next`: claimed nodes are filled, the next fills by its progress, later ones wait.
function PaperUi.journeyPath(
	env: Ui.Env,
	opts: {
		name: string,
		size: number,
		claimText: string,
		onClaim: (() -> ())?,
	}
): (any, (number?, boolean, number, number, string?) -> ())
	local rbx, theme = env.rbx, env.theme
	local path = rbx.Instance.new("Frame")
	path.Name, path.BackgroundTransparency = opts.name, 1
	local track = rbx.Instance.new("Frame")
	track.Name, track.BackgroundTransparency = "Track", 1
	track.Size = rbx.UDim2.new(1, -96, 1, 0) -- the Claim kite sits to the right
	track.Parent = path
	local nodes = {}
	for i, at in PaperCraft.winding(opts.size) do
		local node = rbx.Instance.new("Frame")
		node.Name, node.AnchorPoint = `Node{i}`, rbx.Vector2.new(0.5, 0.5)
		Ui.face(env, node, theme.shade, PaperUi.NODE // 2)
		node.Position = rbx.UDim2.fromScale(at[1], at[2])
		node.Size = rbx.UDim2.fromOffset(PaperUi.NODE, PaperUi.NODE)
		local fill = strip(env, node, theme.accent, 0, 0, 0, 0)
		fill.Name, fill.Size = "Fill", rbx.UDim2.fromScale(0, 1)
		local round = rbx.Instance.new("UICorner") -- the fill stays inside the round node
		round.CornerRadius, round.Parent = rbx.UDim.new(0, PaperUi.NODE // 2), fill
		local number = rbx.Instance.new("TextLabel")
		number.Name, number.BackgroundTransparency = "Number", 1
		number.Size = rbx.UDim2.fromScale(1, 1)
		Ui.ink(env, number, "small")
		number.Parent = node
		node.Parent = track
		nodes[i] = node
	end
	local prize = rbx.Instance.new("TextLabel")
	prize.Name, prize.BackgroundTransparency = "Prize", 1
	prize.AnchorPoint, prize.Position = rbx.Vector2.new(1, 1), rbx.UDim2.fromScale(1, 0)
	prize.Size = rbx.UDim2.fromOffset(96, theme.text.small + 4)
	Ui.ink(env, prize, "small")
	prize.Parent = path
	local claim, button =
		PaperUi.kiteButton(env, { name = "Claim", text = opts.claimText, onTap = opts.onClaim })
	claim.AnchorPoint, claim.Position = rbx.Vector2.new(1, 0.5), rbx.UDim2.fromScale(1, 0.5)
	claim.Size = rbx.UDim2.fromOffset(88, 44) -- the 44 px touch target
	claim.Visible, button.Active = false, false -- until `set` says the node is reached
	claim.Parent = path
	return path,
		function(node: number?, reached: boolean, progress: number, total: number, text: string?)
			local first = PaperCraft.journeyStart(node, total, opts.size)
			for i, dot in nodes do
				local k = first + i - 1
				dot.Visible = k <= total
				dot:FindFirstChild("Number").Text = tostring(k)
				local x = if node == nil or k < node then 1 elseif k == node then progress else 0
				dot:FindFirstChild("Fill").Size = rbx.UDim2.fromScale(math.clamp(x, 0, 1), 1)
			end
			prize.Text = text or ""
			claim.Visible, button.Active = reached, reached
		end
end

return PaperUi
