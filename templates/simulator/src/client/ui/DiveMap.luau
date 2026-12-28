--!strict
-- DiveMap (#1756 V3, #1842): the landing replay's mini top-down map — a paper square in
-- the strip's corner holding the island disc and up to DOTS ink dots. `draw(pts)` lays the
-- injected ring buffer of positions as a dotted trail centred on the pad, decimating a
-- long buffer. Theme tokens only.
--
--   local m = DiveMap.build(rbx, Theme, parent)   -- the map frame, hidden
--   m.draw({ { x = 122, z = 309 }, ... }, { x = 120, z = 310, r = 12 })

local DiveMap = {}

DiveMap.DOTS = 24 -- the most samples the trail draws

function DiveMap.build(rbx: any, Theme: any, parent: any)
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2 -- device-check: ignore (art inside the strip)
	local function new(class: string, props: { [string]: any }, p: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = p
		return o
	end
	local map = new("Frame", {
		Name = "Map",
		Visible = false,
		Size = UDim2.fromScale(0.26, 0.9),
		Position = UDim2.fromScale(0.03, 0.05), -- device-check: ignore (the map inside the strip)
		BackgroundColor3 = rbx.Color3.fromHex(t.skyDeep),
		BackgroundTransparency = 0.7,
	}, parent)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, map)
	local island = new("Frame", {
		Name = "Island",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the island centres the map)
		BackgroundColor3 = rbx.Color3.fromHex(t.accent),
		BackgroundTransparency = 0.4,
	}, map)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, island)
	local dots = {}
	for i = 1, DiveMap.DOTS do
		dots[i] = new("Frame", {
			Name = `Dot{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.06, 0.06),
			BackgroundColor3 = rbx.Color3.fromHex(t.ink),
			Visible = false,
		}, map)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, dots[i])
	end

	local m: any = { frame = map, island = island, dots = dots }
	-- The buffered positions draw as a dotted trail centred on the pad (the map covers the
	-- pad's diameter, or further if the drift carried the kite wider).
	function m.draw(pts: { { x: number, z: number } }, pad: { x: number, z: number, r: number })
		local reach = pad.r * 2
		for _, p in pts do
			reach = math.max(reach, math.abs(p.x - pad.x), math.abs(p.z - pad.z))
		end
		map.Visible = true
		island.Size = UDim2.fromScale(pad.r * 2 / reach, pad.r * 2 / reach)
		local n = math.min(#pts, DiveMap.DOTS) -- a long buffer decimates evenly
		for i, dot in dots do
			local p = if i <= n
				then pts[1 + math.floor((i - 1) * (#pts - 1) / math.max(1, n - 1))]
				else nil
			if p then
				local x = 0.5 + 0.48 * (p.x - pad.x) / reach
				local y = 0.5 + 0.48 * (p.z - pad.z) / reach
				dot.Position = UDim2.fromScale(x, y) -- device-check: ignore (a dot on the mini map)
				dot.Visible = true
			else
				dot.Visible = false
			end
		end
	end
	function m.hide()
		map.Visible = false
	end
	return m
end

return DiveMap
