--!strict
-- Next-update board at spawn (#888): a standing sign beside the podiums counting down to the
-- spec event's `starts` (then "LIVE" through `ends`), plus a "Notify Me" ProximityPrompt when
-- spec `event.notifyId` names the Roblox event — the client RSVPs on trigger, no remote needed.
local UpdateBoard = {}

UpdateBoard.X, UpdateBoard.Z = 14, 16

function UpdateBoard.start(deps: {
	rbx: any,
	rules: any,
	config: any,
	palette: { [string]: any },
}): { root: any, refresh: (now: number) -> () }
	local rbx, rules, config, palette = deps.rbx, deps.rules, deps.config, deps.palette
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local function colour(rgb: { number })
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end

	local root = rbx.Instance.new("Folder")
	root.Name = "UpdateBoard"
	local post = rbx.Instance.new("Part")
	post.Name, post.Anchored, post.Size, post.CFrame =
		"Post", true, v(1, 6, 1), at(UpdateBoard.X, 3, UpdateBoard.Z)
	post.Color, post.TopSurface, post.BottomSurface =
		colour(palette.ground), rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
	local sign = rbx.Instance.new("Part")
	sign.Name, sign.Anchored, sign.Size, sign.CFrame =
		"Sign", true, v(10, 5, 0.6), at(UpdateBoard.X, 7.5, UpdateBoard.Z)
	sign.Color, sign.TopSurface, sign.BottomSurface =
		colour(palette.accent), rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
	post.Parent, sign.Parent = root, root

	local gui = rbx.Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize = rbx.Enum.NormalId.Front, rbx.Vector2.new(600, 300)
	local title = rbx.Instance.new("TextLabel")
	title.Size, title.BackgroundTransparency, title.TextScaled =
		rbx.UDim2.new(1, 0, 0.3, 0), 1, true
	title.Font, title.TextColor3, title.TextStrokeTransparency =
		rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0
	title.Text = rules.UPDATE_TEXT.title
	local line = rbx.Instance.new("TextLabel")
	line.Position, line.Size, line.BackgroundTransparency, line.TextScaled =
		rbx.UDim2.new(0, 0, 0.32, 0), rbx.UDim2.new(1, 0, 0.68, 0), 1, true
	line.Font, line.TextColor3, line.TextStrokeTransparency, line.TextWrapped =
		rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0, true
	title.Parent, line.Parent, gui.Parent = gui, gui, sign

	local prompt = rbx.Instance.new("ProximityPrompt")
	prompt.Name = "UpdateRsvp"
	prompt.ObjectText, prompt.ActionText = rules.UPDATE_TEXT.title, "Notify Me"
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
	prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 12
	prompt.Enabled = (config.event and config.event.notifyId) ~= nil
	prompt.Parent = sign

	local function refresh(now: number)
		line.Text = rules.updateBanner(config, now)
	end
	return { root = root, refresh = refresh, prompt = prompt, line = line }
end

return UpdateBoard
