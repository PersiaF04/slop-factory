--!strict
-- Top-3 statues at spawn (#888): three podiums beside the spawn pad honouring the rebirth
-- leaderboard's top players. Each podium carries the player's R15 rig (built from their
-- HumanoidDescription) and a rank/name/score board. `refresh` is fed leaderboard entries
-- ({ userId, score, rank }) by the caller; a podium's rig is rebuilt only when its
-- userId changes, so a board tick that keeps the same top 3 costs nothing.
local Statues = {}

-- Podium spots on the plaza's front edge, facing the spawn pad: 1st centre and tallest.
Statues.PODIUMS = {
	{ rank = 1, x = 0, h = 4 },
	{ rank = 2, x = -7, h = 3 },
	{ rank = 3, x = 7, h = 2 },
}
Statues.Z = 16

Statues.TEXT = {
	podium = "#%d %s - %s",
	empty = "#%d",
}

function Statues.start(deps: {
	rbx: any,
	rules: any,
	palette: { [string]: any },
	nameOf: (userId: number) -> string?,
	describe: (userId: number) -> any?,
	modelOf: (desc: any) -> any?,
	place: (model: any, cf: any) -> (),
}): { root: any, refresh: (entries: { any }) -> () }
	local rbx, rules, palette = deps.rbx, deps.rules, deps.palette
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local function colour(rgb: { number })
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local function block(into: any, name: string, size: any, cf: any, rgb: { number })
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
		part.Color, part.TopSurface, part.BottomSurface =
			colour(rgb), rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		part.Parent = into
		return part
	end

	local root = rbx.Instance.new("Folder")
	root.Name = "Podiums"
	local slots = {}
	for _, podium in Statues.PODIUMS do
		local base = block(
			root,
			`Podium{podium.rank}`,
			v(5, podium.h, 5),
			at(podium.x, podium.h / 2, Statues.Z),
			palette.ground
		)
		local gui = rbx.Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.MaxDistance =
			rbx.UDim2.fromScale(10, 2), rbx.Vector3.new(0, podium.h / 2 + 4, 0), 100
		local label = rbx.Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextScaled =
			rbx.UDim2.fromScale(1, 1), 1, true
		label.Font, label.TextColor3, label.TextStrokeTransparency =
			rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0
		label.Text = string.format(Statues.TEXT.empty, podium.rank)
		label.Parent, gui.Parent = gui, base
		slots[podium.rank] = { podium = podium, label = label, statue = nil, userId = nil }
	end

	local function refresh(entries: { any })
		for rank, slot in slots do
			local entry = entries[rank]
			slot.label.Text = if entry
				then string.format(
					Statues.TEXT.podium,
					rank,
					deps.nameOf(entry.userId) or "?",
					rules.abbreviate(entry.score)
				)
				else string.format(Statues.TEXT.empty, rank)
			if (entry and entry.userId) ~= slot.userId then
				slot.userId = entry and entry.userId
				if slot.statue then
					slot.statue:Destroy()
					slot.statue = nil
				end
				local desc = entry and deps.describe(entry.userId)
				local model = desc and deps.modelOf(desc)
				if model then
					model.Parent = root
					deps.place(
						model,
						at(slot.podium.x, slot.podium.h + 3, Statues.Z)
							* rbx.CFrame.Angles(0, math.rad(180), 0)
					)
					slot.statue = model
				end
			end
		end
	end

	return { root = root, refresh = refresh }
end

return Statues
