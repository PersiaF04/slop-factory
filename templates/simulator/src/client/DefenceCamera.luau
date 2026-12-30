--!strict
-- The old Defence board-shot framing (#1893): the path's bounds and the frame that fit it
-- in the HUD-free area. Nothing mounts it (the run keeps the player's own camera); the
-- module goes in the next part.
local DefenceMaps = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceMaps)
	else require("../shared/DefenceMaps")

local DefenceCamera = {}

DefenceCamera.PITCH = math.rad(60) -- steep enough that the lanes don't foreshorten
DefenceCamera.YAW = math.rad(18) -- swung off south so the Seam reads top-left
DefenceCamera.FIT = 1.08 -- margin so the board's far corners don't crop on small screens
DefenceCamera.SIDE = 120 -- px of HUD side cards kept clear, each side
DefenceCamera.TOP = 0.24 -- the chip strip's share of the viewport's height
DefenceCamera.TRAY = 0.2 -- the bottom tray's largest share

-- The path's board-space bounds: every route point padded by the path's half width and the
-- board's build margin (the Seam arch and Anchor face sit inside it). Returns the bounds'
-- centre (x, z) and half-extents (hx, hz).
function DefenceCamera.bounds(map: any): (number, number, number, number)
	local pad = DefenceMaps.PATH_WIDTH / 2 + DefenceMaps.MARGIN
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, route in map.routes do
		for _, p in route do
			x0, x1 = math.min(x0, p[1] - pad), math.max(x1, p[1] + pad)
			z0, z1 = math.min(z0, p[2] - pad), math.max(z1, p[2] + pad)
		end
	end
	return (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
end

-- The shot for a board of half-extents `hx` by `hz` on a `vw` by `vh` px viewport with
-- vertical `fov`: how far out the camera stands so the board fits the area the HUD leaves
-- (the SIDE px card columns, the TOP and TRAY strips), and the NDC offset (nx, ny) the
-- board's centre should project at so it centres in that area.
function DefenceCamera.frame(
	hx: number,
	hz: number,
	fov: number,
	vw: number,
	vh: number
): (number, number, number)
	local usableW = math.max(vw - 2 * DefenceCamera.SIDE, vw * 0.2)
	local usableH = math.max(vh * (1 - DefenceCamera.TOP - DefenceCamera.TRAY), vh * 0.2)
	local tanV = math.tan(math.rad(fov / 2))
	local tanH = tanV * (vw / math.max(vh, 1))
	local need = math.max(
		hx / (tanH * usableW / vw),
		(hz * math.cos(DefenceCamera.PITCH)) / (tanV * usableH / vh)
	)
	local nx = ((DefenceCamera.SIDE + usableW / 2) / vw) * 2 - 1
	local ny = 1 - ((DefenceCamera.TOP * vh + usableH / 2) / vh) * 2
	return need * DefenceCamera.FIT, nx, ny
end

return DefenceCamera
