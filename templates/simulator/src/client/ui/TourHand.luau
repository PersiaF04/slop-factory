--!strict
-- TourHand (#1213): the first-time tour's art, built once. A one-shape pointer (a white triangle
-- with an ink edge, tip at the top), a ring that marks the control it points at, and a 44 pt
-- Skip chip. Original shapes: no images or emoji.
-- Hand and ring are plain Frames, so they never take a tap; client/ui/TourPointer moves them.
--
--   local art = TourHand.build(layer, hint)   -- { box, ring, chip }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Device = require(ReplicatedStorage.Framework.device.Device)
local Theme = require(ReplicatedStorage.Simulator.Theme)
local Tour = require(ReplicatedStorage.Simulator.Tour)

local TourHand = {}

local function hex(token: string): Color3
	return Color3.fromHex((Theme.base :: any)[token])
end

-- The tour pointer (Persia, 12-27: "simplify to one shape"): a white triangle with an ink edge,
-- tip at the top, the jump arrow's head shape. Plain Frames, so it never takes a tap.
local function hand(parent: Instance)
	for i, tone in { "ink", "chalk" } do
		local inset = if i == 1 then 0 else 0.06 -- the ink sheet peeks out as the edge
		local window = Instance.new("Frame")
		window.Name, window.BackgroundTransparency, window.ClipsDescendants = `Pointer{i}`, 1, true
		window.Position = UDim2.fromScale(0.1 + inset, 0.05 + inset * 1.6) -- device-check: ignore (inside the hand box)
		window.Size = UDim2.fromScale(0.8 - inset * 2, 0.4 - inset) -- device-check: ignore (inside the hand box)
		local d = Instance.new("Frame")
		d.AnchorPoint, d.Rotation = Vector2.new(0.5, 0.5), 45
		d.Position = UDim2.fromScale(0.5, 1) -- device-check: ignore (its centre on the base line)
		d.Size = UDim2.fromScale(1 / math.sqrt(2), 1 / math.sqrt(2)) -- device-check: ignore (the top half shows)
		d.SizeConstraint, d.BorderSizePixel = Enum.SizeConstraint.RelativeXX, 0
		d.BackgroundColor3, d.Parent = hex(tone), window
		window.ZIndex, window.Parent = i, parent
	end
end
-- The hand and ring go on `layer` (the FX layer), hidden; the chip rides under `hint`.
function TourHand.build(
	layer: Instance,
	hint: GuiObject
): { box: Frame, ring: Frame, chip: TextButton }
	local box = Instance.new("Frame")
	box.Name, box.BackgroundTransparency, box.Visible = "TourHand", 1, false
	box.AnchorPoint, box.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.12, 0.12)
	box.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local fit = Instance.new("UISizeConstraint")
	fit.MinSize, fit.MaxSize, fit.Parent = Vector2.new(48, 48), Vector2.new(96, 96), box
	hand(box)
	local ring = Instance.new("Frame")
	ring.Name, ring.BackgroundTransparency, ring.Visible = "TourRing", 1, false
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	local glow = Instance.new("UIStroke")
	glow.Color, glow.Thickness, glow.Parent = hex("accent"), Theme.stroke.bold, ring
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0, Theme.radius.small), ring
	ring.Parent, box.Parent = layer, layer

	local chip = Instance.new("TextButton")
	chip.Name, chip.Visible = "SkipTour", false
	chip.Text = Tour.TEXT.skip
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 1, 6) -- device-check: ignore (under the slot-placed hint)
	chip.Size, chip.BackgroundColor3 = UDim2.fromScale(0.3, 0.8), hex("kraft")
	chip.TextColor3 = Color3.fromHex(Theme.textOn(Theme.base, "kraft"))
	chip.FontFace = Theme.font("label", Font, Enum)
	chip.TextSize = Theme.size("label", Device.read().smallScreen)
	local floor = Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(88, 44), chip
	local chipCorner = Instance.new("UICorner")
	chipCorner.CornerRadius, chipCorner.Parent = UDim.new(1, 0), chip
	local chipEdge = Instance.new("UIStroke")
	chipEdge.ApplyStrokeMode, chipEdge.Color = Enum.ApplyStrokeMode.Border, hex("ink")
	chipEdge.Thickness, chipEdge.Parent = Theme.stroke.regular, chip
	chip.Parent = hint
	return { box = box, ring = ring, chip = chip }
end

return TourHand
