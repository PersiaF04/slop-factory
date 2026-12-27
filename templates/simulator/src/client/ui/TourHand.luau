--!strict
-- TourHand (#1213): the first-time tour's art, built once. A paper-cut hand (a kraft under-sheet
-- under the paper face, an accent cuff, index finger up with its tip at 0.5, 0.05), a ring that
-- marks the control it points at, and a 44 pt Skip chip. Original shapes: no images or emoji.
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

-- One paper piece with an ink edge, centred at `x, y` of its parent (scale).
local function cut(parent: Instance, tone: string, w: number, h: number, x: number, y: number)
	local f = Instance.new("Frame")
	f.AnchorPoint, f.BackgroundColor3 = Vector2.new(0.5, 0.5), hex(tone)
	f.Size, f.Position = UDim2.fromScale(w, h), UDim2.fromScale(x, y) -- device-check: ignore (a piece inside the hand)
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0.5, 0), f
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness, edge.Parent = hex("ink"), Theme.stroke.regular, f
	f.ZIndex, f.Parent = #parent:GetChildren() + 1, parent
	return f
end

-- The hand, index finger up (tip at 0.5, 0.05): a kraft under-sheet, then the paper face.
local function hand(parent: Instance)
	for i, tone in { "kraft", "paper" } do
		local sheet = Instance.new("Frame")
		sheet.BackgroundTransparency, sheet.Size = 1, UDim2.fromScale(1, 1)
		local drop = if i == 1 then 0.04 else 0 -- the under-sheet peeks out down-right
		sheet.Position = UDim2.fromScale(drop, drop) -- device-check: ignore (inside the hand)
		cut(sheet, tone, 0.22, 0.5, 0.5, 0.3) -- the pointing finger
		cut(sheet, tone, 0.56, 0.42, 0.55, 0.66) -- palm
		cut(sheet, tone, 0.13, 0.22, 0.69, 0.5) -- folded knuckles
		cut(sheet, tone, 0.13, 0.2, 0.81, 0.53)
		cut(sheet, tone, 0.14, 0.3, 0.28, 0.62).Rotation = -30 -- thumb
		cut(sheet, if i == 1 then tone else "accent", 0.5, 0.14, 0.55, 0.92) -- the cuff
		sheet.ZIndex, sheet.Parent = i, parent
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
