-- Spawn boards (#888): the friend-multiplier sign, the next-update countdown board (with its
-- NotifyMe prompt when the spec names an Experience Event) and three podium pedestals whose
-- statues show the rebirth board's top 3. Text is Rules.BOARD_TEXT; deps keep it Lune-testable.
local SpawnBoards = {}

SpawnBoards.FRIEND, SpawnBoards.UPDATE = { -14, 5, 4 }, { 14, 5, 4 } -- studs from the pad
SpawnBoards.PODIUM = { { 0, 3, 16 }, { -7, 2, 16 }, { 7, 1, 16 } } -- rank 1, 2, 3 (x, height, z)

local function board(rbx: any, parent: any, name: string, at: any, text: string): any
	local part = rbx.Instance.new("Part")
	part.Name, part.Anchored, part.Size, part.CFrame = name, true, rbx.Vector3.new(10, 6, 1), at
	part.Color, part.Material = rbx.Color3.fromRGB(40, 60, 110), rbx.Enum.Material.SmoothPlastic
	local gui = rbx.Instance.new("SurfaceGui")
	-- The boards stand on the pad's +Z side and the Front face looks along -Z: at the pad.
	gui.Face, gui.Parent = rbx.Enum.NormalId.Front, part
	local label = rbx.Instance.new("TextLabel")
	label.Name, label.Size, label.BackgroundTransparency = "Text", rbx.UDim2.fromScale(1, 1), 1
	label.TextScaled, label.Text = true, text
	label.TextColor3, label.Font = rbx.Color3.new(1, 1, 1), rbx.Enum.Font.FredokaOne
	label.Parent = gui
	part.Parent = parent
	return label, part
end

function SpawnBoards.build(config: any, rules: any, rbx: any, parent: any, spawn: any): any
	local model = rbx.Instance.new("Model")
	model.Name, model.Parent = "SpawnBoards", parent
	local function near(offset: { number }): any
		return spawn * rbx.CFrame.new(offset[1], offset[2], offset[3])
	end
	local built = { model = model, pedestals = {}, shown = {} }
	local sign = rules.friendSign(config)
	if sign then
		built.friend = board(rbx, model, "FriendSign", near(SpawnBoards.FRIEND), sign)
	end
	local update = rules.nextUpdate(config)
	if update then
		local label, part = board(rbx, model, "UpdateBoard", near(SpawnBoards.UPDATE), "")
		built.update = label
		if update.eventId then -- the client answers it with PromptRSVPToEventAsync
			local prompt = rbx.Instance.new("ProximityPrompt")
			prompt.Name, prompt.ObjectText = "NotifyMe", update.name
			prompt.ActionText, prompt.RequiresLineOfSight = rules.BOARD_TEXT.notify, false
			prompt.Parent = part
			built.prompt = prompt
		end
	end
	for rank, spot in SpawnBoards.PODIUM do
		local pedestal = rbx.Instance.new("Part")
		pedestal.Name, pedestal.Anchored = `Podium{rank}`, true
		pedestal.Size = rbx.Vector3.new(5, spot[2] * 2, 5)
		pedestal.CFrame = spawn * rbx.CFrame.new(spot[1], spot[2], spot[3])
		pedestal.Color, pedestal.Material =
			rbx.Color3.fromRGB(255, 212, 59), rbx.Enum.Material.Marble
		pedestal.Parent = model
		built.pedestals[rank] = pedestal
	end
	return built
end

-- Once a second: the countdown text.
function SpawnBoards.tick(config: any, rules: any, built: any, now: number)
	local update = rules.nextUpdate(config)
	if built.update and update then
		local left = rules.countdown(update.at, now)
		built.update.Text = `{update.name}\n{string.format(rules.BOARD_TEXT.update, left)}`
	end
end

-- Names a statue "#rank Name" (overhead, through its Humanoid); nil `name` (a failed lookup)
-- leaves it "#rank" and the next refresh asks again.
local function plate(rules: any, shown: any, rank: number, name: string?)
	local text = if name then string.format(rules.BOARD_TEXT.statue, rank, name) else `#{rank}`
	local humanoid = shown.model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = text
	end
	shown.model.Name, shown.named = text, name ~= nil
end

-- Puts each podium entry's avatar statue on its pedestal. `deps`: avatar(userId) -> Model?
-- (R15, may yield), name(userId) -> string? (nil on failure, may yield), feet(model) -> studs
-- from its pivot down to its feet, pivot(model, cframe) (Model:PivotTo in game). A rank whose
-- holder is unchanged is left alone (a missing name is retried), an emptied rank is cleared.
-- Lookups yield, so a holder that changed meanwhile drops the stale result; the server never
-- runs two refreshes at once.
function SpawnBoards.statues(rules: any, built: any, entries: { any }, deps: any)
	local top = rules.podium(entries)
	for rank, pedestal in built.pedestals do
		local entry, shown = top[rank], built.shown[rank]
		if shown and entry and shown.userId == entry.userId then
			if not shown.named then
				plate(rules, shown, rank, deps.name(entry.userId))
			end
			continue
		end
		if shown then
			shown.model:Destroy()
		end
		built.shown[rank] = nil
		local statue = entry and deps.avatar(entry.userId)
		if statue then
			for _, part in statue:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
				end
			end
			local lift = pedestal.Size.Y / 2 + deps.feet(statue) -- feet on the pedestal's top
			deps.pivot(statue, pedestal.CFrame * deps.rbx.CFrame.new(0, lift, 0))
			statue.Parent = built.model
			built.shown[rank] = { userId = entry.userId, model = statue, named = false }
			plate(rules, built.shown[rank], rank, deps.name(entry.userId))
		end
	end
end

return SpawnBoards
