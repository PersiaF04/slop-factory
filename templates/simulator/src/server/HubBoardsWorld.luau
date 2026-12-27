--!strict
-- The hub's in-world leaderboards (#1210): one paper-craft notice board per HubBoards board
-- (Top Breeze, Most Rebirths, Best Combo) in an arc behind the spawn podium, each facing the
-- pad. A board is two kraft posts, a kraft backing sheet with a cream paper face pinned on at
-- a slight hand-made tilt, and a coloured ribbon header; its SurfaceGui lists the top ten with
-- gold, silver and bronze discs. Built once (7 parts and ~45 GUI instances a board), the text
-- is rewritten in place from the cached board read once a minute, never per frame. Colours
-- and fonts are Theme tokens; text is HubBoards.TEXT. `rbx` holds the engine types (Lune).
local World = {}

World.SPOTS = { { -20, 30 }, { 0, 36 }, { 20, 30 } } -- x, z studs from the pad, board order
World.CARD = { 10, 12 } -- the paper face, studs wide and tall
World.LIFT = 3 -- studs from the ground to the card's bottom edge
World.PPS = 40 -- SurfaceGui pixels per stud
World.SEEN = 120 -- studs: past this the boards' GUIs stop drawing (low-end devices)
World.TILT = { -2, 1.5, -1 } -- degrees each paper face leans, so they read as pinned by hand
World.RIBBON = { topBreeze = "sky", topRebirths = "premium", topCombo = "accent" }
World.MEDAL = { gold = "premium", silver = "chalk", bronze = "kraft" }

local function part(rbx: any, parent: any, name: string, size: any, at: any, hex: string): any
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
	p.Color, p.Material = rbx.Color3.fromHex(hex), rbx.Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = parent
	return p
end

local function label(rbx: any, theme: any, parent: any, role: string, text: string, size: number)
	local l = rbx.Instance.new("TextLabel")
	l.BackgroundTransparency, l.Text, l.TextSize = 1, text, size
	l.FontFace = theme.font(role, rbx.Font, rbx.Enum)
	l.TextColor3 = rbx.Color3.fromHex(theme.base.ink)
	l.Parent = parent
	return l
end

local function gui(rbx: any, adornee: any): any
	local g = rbx.Instance.new("SurfaceGui")
	g.Face, g.SizingMode = rbx.Enum.NormalId.Front, rbx.Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud, g.LightInfluence, g.MaxDistance = World.PPS, 0, World.SEEN
	g.Parent = adornee
	return g
end

-- Builds every board under `parent`; `pad` is the spawn CFrame. Returns { [id] = board }.
function World.build(rbx: any, theme: any, logic: any, parent: any, pad: any): { [string]: any }
	local model = rbx.Instance.new("Model")
	model.Name, model.Parent = "HubLeaderboards", parent
	local base, w, h = theme.base, World.CARD[1], World.CARD[2]
	local built = {}
	for i, def in logic.BOARDS do
		local spot = World.SPOTS[i]
		local foot = (pad * rbx.CFrame.new(spot[1], 0, spot[2])).Position
		local yaw = math.atan2(foot.X - pad.X, foot.Z - pad.Z) -- the look (-Z) toward the pad
		local face = rbx.CFrame.new(foot) * rbx.CFrame.Angles(0, yaw, 0)
		local board = rbx.Instance.new("Model")
		board.Name, board.Parent = def.id, model
		local V, C, tall = rbx.Vector3.new, rbx.CFrame.new, World.LIFT + h + 2
		local mid = face * C(0, World.LIFT + h / 2, 0)
		for side = -1, 1, 2 do
			local at = face * C(side * (w / 2 + 0.6), tall / 2, 0.3)
			local post = part(rbx, board, "Post", V(0.8, tall, 0.8), at, base.kraft)
			post.Material, post.CanCollide = rbx.Enum.Material.Wood, true
		end
		part(rbx, board, "Backing", V(w + 0.8, h + 0.8, 0.3), mid, base.kraft)
		local lean = rbx.CFrame.Angles(0, 0, math.rad(World.TILT[i]))
		local paper =
			part(rbx, board, "Paper", V(w, h, 0.1), mid * C(0, 0, -0.2) * lean, base.paper)
		for side = -1, 1, 2 do
			local at = paper.CFrame * C(side * (w / 2 - 0.6), h / 2 - 0.6, -0.15)
			part(rbx, board, "Pin", V(0.5, 0.5, 0.5), at, base.close).Shape = rbx.Enum.PartType.Ball
		end
		local tint = base[World.RIBBON[def.id] or "accent"]
		local ribbon =
			part(rbx, board, "Ribbon", V(w + 2, 2, 0.2), mid * C(0, h / 2 + 0.6, -0.35), tint)
		local title = label(rbx, theme, gui(rbx, ribbon), "heading", logic.TEXT[def.id], 52)
		title.Size, title.TextColor3 = rbx.UDim2.fromScale(1, 1), rbx.Color3.fromHex(base.ink)
		local sheet = gui(rbx, paper)
		local list = rbx.Instance.new("UIListLayout")
		list.Padding, list.SortOrder = rbx.UDim.new(0.01, 0), rbx.Enum.SortOrder.LayoutOrder
		list.Parent = sheet
		local rows = {}
		for r = 1, logic.TOP do
			local row = rbx.Instance.new("Frame")
			row.Name, row.LayoutOrder, row.BackgroundTransparency = `Row{r}`, r, 1
			row.Size, row.Parent = rbx.UDim2.fromScale(1, 0.085), sheet
			local disc = rbx.Instance.new("Frame")
			disc.Size, disc.Position =
				rbx.UDim2.fromScale(0.13, 0.9), rbx.UDim2.fromScale(0.04, 0.05)
			disc.Name, disc.BackgroundTransparency, disc.Parent = "Disc", 1, row
			local ring = rbx.Instance.new("UIStroke") -- a silver disc still reads on cream paper
			ring.Color, ring.Thickness, ring.Parent =
				rbx.Color3.fromHex(base.ink), theme.stroke.regular, disc
			local corner = rbx.Instance.new("UICorner")
			corner.CornerRadius, corner.Parent = rbx.UDim.new(0.5, 0), disc
			local rank = label(rbx, theme, disc, "number", "", 26)
			rank.Size = rbx.UDim2.fromScale(1, 1)
			local name = label(rbx, theme, row, "label", "", 28)
			name.Size, name.Position = rbx.UDim2.fromScale(0.5, 1), rbx.UDim2.fromScale(0.2, 0)
			name.TextXAlignment, name.TextTruncate =
				rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
			local score = label(rbx, theme, row, "number", "", 28)
			score.Size, score.Position = rbx.UDim2.fromScale(0.26, 1), rbx.UDim2.fromScale(0.7, 0)
			score.TextXAlignment = rbx.Enum.TextXAlignment.Right
			rows[r] = { frame = row, disc = disc, rank = rank, name = name, score = score }
		end
		local note = label(rbx, theme, sheet, "body", logic.TEXT.empty, 24)
		note.Size, note.LayoutOrder = rbx.UDim2.fromScale(1, 0.08), logic.TOP + 1
		built[def.id] = { model = board, rows = rows, note = note }
	end
	return built
end

-- Rewrites one board from HubBoards.rows: filled rows show, the rest hide; the note says the
-- board is empty, or that it refreshes. Setting an unchanged value replicates nothing.
function World.show(rbx: any, theme: any, logic: any, board: any, rows: { any })
	for r, slot in board.rows do
		local row = rows[r]
		slot.frame.Visible = row ~= nil
		if row then
			local medal = row.medal and World.MEDAL[row.medal]
			slot.disc.BackgroundTransparency = if medal then 0 else 1
			if medal then
				slot.disc.BackgroundColor3 = rbx.Color3.fromHex(theme.base[medal])
			end
			slot.rank.Text, slot.name.Text = logic.rankText(row.rank), row.name
			slot.score.Text = row.score
		end
	end
	board.note.Text = if #rows == 0 then logic.TEXT.empty else logic.TEXT.updates
end

-- The minute's refresh (yields): each board's cached top page, its names in one batch.
-- `hub` is server/HubLeaderboards; a failed read leaves the board as it stood.
function World.refresh(rbx: any, theme: any, logic: any, built: any, hub: any, abbreviate: any)
	for id, board in built do
		local entries, ids = hub.boards[id].top(1), {}
		for _, entry in entries do
			table.insert(ids, entry.userId)
		end
		World.show(rbx, theme, logic, board, logic.rows(entries, hub.names(ids), nil, abbreviate))
	end
end

return World
