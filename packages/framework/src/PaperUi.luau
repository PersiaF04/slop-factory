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

PaperUi.TUG = 4 -- px a pressed kite is pulled down its string

-- A paper kite button named `name` (its seed): a diamond sail behind the label, with a bow
-- tail below. Press tugs the kite down its string (and Ui.lively shrinks it); release lets it
-- fly back. Returns the wrapper, the TextButton and `flutter(t, wind)` to swing it.
function PaperUi.kiteButton(
	env: Ui.Env,
	opts: { name: string, text: string, onTap: (() -> ())? }
): (any, any, (number, number) -> ())
	local rbx, theme = env.rbx, env.theme
	local wrap = rbx.Instance.new("Frame")
	wrap.Name, wrap.BackgroundTransparency = opts.name, 1
	local kite = rbx.Instance.new("Frame")
	kite.Name = "Kite"
	Ui.face(env, kite, theme.primary, 2)
	kite.AnchorPoint, kite.Rotation = rbx.Vector2.new(0.5, 0.5), 45
	-- A square at 0.7 of the button turned 45 degrees spans its full width corner to corner.
	kite.Position, kite.Size = rbx.UDim2.fromScale(0.5, 0.5), rbx.UDim2.fromScale(0.7, 0.7)
	local square = rbx.Instance.new("UIAspectRatioConstraint")
	square.Parent, kite.Parent = kite, wrap
	local bow = strip(env, wrap, theme.accent, 0, 0, 8, 8)
	bow.Name, bow.AnchorPoint = "Bow", rbx.Vector2.new(0.5, 0)
	bow.Position = rbx.UDim2.fromScale(0.5, 1)
	local b = rbx.Instance.new("TextButton")
	b.BackgroundTransparency, b.Text = 1, opts.text
	b.Size = rbx.UDim2.fromScale(1, 1)
	Ui.ink(env, b, "body")
	if opts.onTap then
		Ui.on(env, b, "Activated", opts.onTap)
	end
	Ui.on(env, b, "InputBegan", function(input: any)
		if input.UserInputState == rbx.Enum.UserInputState.Begin then
			kite.Position = rbx.UDim2.new(0.5, 0, 0.5, PaperUi.TUG)
		end
	end)
	Ui.on(env, b, "InputEnded", function()
		kite.Position = rbx.UDim2.fromScale(0.5, 0.5)
	end)
	Ui.lively(env, b)
	b.Parent = wrap
	return wrap,
		b,
		function(t: number, wind: number)
			kite.Rotation = 45 + PaperCraft.sway(opts.name, t, wind)
		end
end

return PaperUi
