--!strict
-- The loading screen's parallax sky (#1427): three bands of torn-paper clouds drifting at
-- their own speeds, far bands slower and paler. Each puff is the game's own uploaded
-- torn-paper cloud (`factory assets`' paperCloud) when its id is set, else rounded Frames
-- with a shade edge; nothing from the Creator Store. `rbx` is the engine types for the spec.

local LoadingSky = {}

-- Far to near. `speed` is screen widths per second; `y` is the band's top, `h` its height.
LoadingSky.LAYERS = {
	{ speed = 0.004, y = 0.08, h = 0.16, alpha = 0.45 },
	{ speed = 0.009, y = 0.26, h = 0.2, alpha = 0.25 },
	{ speed = 0.016, y = 0.66, h = 0.26, alpha = 0 },
}

-- Puffs across one screen width: x and width as a share of the band, height of the band.
LoadingSky.PUFFS = { { 0.04, 0.22, 0.7 }, { 0.36, 0.3, 1 }, { 0.72, 0.18, 0.6 } }

-- The band's X position after `t` seconds: it slides left one screen and wraps. Each band
-- is two screens wide with the same puffs on both halves, so the wrap is seamless.
function LoadingSky.drift(speed: number, t: number): number
	return -((math.max(t, 0) * speed) % 1)
end

-- Builds the bands under `parent` and returns them far to near, for the script to drift.
-- `image` is the paperCloud asset id; 0 or nil keeps the Frame clouds.
function LoadingSky.build(rbx: any, parent: any, cloud: any, shade: any, image: number?): { any }
	local art = if image and image > 0 then `rbxassetid://{image}` else nil
	local bands = {}
	for i, layer in LoadingSky.LAYERS do
		local band = rbx.Instance.new("Frame")
		band.Name = `Clouds{i}`
		band.BackgroundTransparency = 1
		band.Position = rbx.UDim2.fromScale(0, layer.y)
		band.Size = rbx.UDim2.fromScale(2, layer.h)
		band.ZIndex = i
		for half = 0, 1 do
			for j, p in LoadingSky.PUFFS do
				if art then -- the art carries its own torn edge and kraft rim
					local puff = rbx.Instance.new("ImageLabel")
					puff.Name, puff.Image, puff.ScaleType =
						`Puff{half}{j}`, art, rbx.Enum.ScaleType.Fit
					puff.AnchorPoint = rbx.Vector2.new(0, 1)
					puff.Position = rbx.UDim2.fromScale((half + p[1]) / 2, 1)
					puff.Size = rbx.UDim2.fromScale(p[2] / 2, p[3])
					puff.BackgroundTransparency, puff.ImageTransparency = 1, layer.alpha
					puff.ZIndex, puff.Parent = i, band
					continue
				end
				-- The torn edge: a shade sheet peeking under each puff, like cut paper.
				for k, sheet in { { shade, 0.06 }, { cloud, 0 } } do
					local puff = rbx.Instance.new("Frame")
					puff.Name = if k == 1 then `Edge{half}{j}` else `Puff{half}{j}`
					puff.AnchorPoint = rbx.Vector2.new(0, 1)
					puff.Position = rbx.UDim2.fromScale((half + p[1]) / 2, 1 + sheet[2] / 2)
					puff.Size = rbx.UDim2.fromScale(p[2] / 2, p[3])
					-- far bands fade by mixing toward the sky: solid, so overlapping puffs show no seams
					puff.BackgroundColor3 = sheet[1]:Lerp(parent.BackgroundColor3, layer.alpha)
					puff.BackgroundTransparency = 0
					puff.BorderSizePixel = 0
					puff.ZIndex = i
					local round = rbx.Instance.new("UICorner")
					round.CornerRadius = rbx.UDim.new(0.5, 0)
					round.Parent = puff
					for _, b in { { 0.34, 0.95 }, { 0.62, 0.75 } } do -- the cloud's puffs on top
						local bump = rbx.Instance.new("Frame")
						bump.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
						bump.Position = rbx.UDim2.fromScale(b[1], 0.2)
						bump.Size = rbx.UDim2.fromScale(b[2], b[2])
						bump.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY
						bump.BackgroundColor3, bump.BackgroundTransparency =
							puff.BackgroundColor3, 0
						bump.BorderSizePixel, bump.ZIndex = 0, i
						local r2 = rbx.Instance.new("UICorner")
						r2.CornerRadius = rbx.UDim.new(0.5, 0)
						r2.Parent = bump
						bump.Parent = puff
					end
					puff.Parent = band
				end
			end
		end
		band.Parent = parent
		table.insert(bands, band)
	end
	return bands
end

return LoadingSky
