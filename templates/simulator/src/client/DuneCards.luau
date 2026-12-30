--!strict
-- The dune HUD's cards (#1017): panels at the duneCard slot whose rows wrap at 16 pt and scroll
-- (390-wide phones). First the Desert Chosen's five steps, each with a Claim once done.
local DuneCards = {}

export type Deps = {
	hud: any, -- DuneHud.start's: into, menu
	rbx: any,
	rules: any,
	slots: any,
	remotes: any,
	theme: any, -- shared/Theme: the #1132 tokens, fonts and sizes
	phone: boolean?,
	fit: (node: any, slot: any, i: number?) -> (),
	bind: (button: any, fn: () -> ()) -> (),
	icons: any, -- shared/Icons: reward medallion art
	iconArt: any, -- client/ui/IconArt: turns one medallion into Frames
}

function DuneCards.start(deps: Deps): any
	local rbx, text, UDim2 = deps.rbx, deps.rules.DUNE_TEXT, deps.rbx.UDim2
	local theme = deps.theme
	local tokens = theme.base
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local self = {}

	-- The cards draw on their own ScreenGui over the HUD (#1164), Sibling-ordered so a card's
	-- rows stay on it, behind a dim backdrop that swallows taps meant for the HUD under it.
	local gui = rbx.Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DuneCards", false, 10
	gui.ZIndexBehavior, gui.Enabled = rbx.Enum.ZIndexBehavior.Sibling, false
	gui.ScreenInsets = rbx.Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = deps.hud.into
	local dim = rbx.Instance.new("TextButton") -- a tap outside the card shuts it
	dim.Name, dim.Text, dim.AutoButtonColor, dim.Active = "Backdrop", "", false, true
	dim.Selectable = false -- device-check: ignore (a gamepad lands on the card, not the dim)
	dim.Size, dim.Position = UDim2.new(1, 240, 1, 240), UDim2.fromOffset(-120, -120) -- device-check: ignore (a full-bleed dim past the insets, not a HUD slot)
	dim.BackgroundColor3, dim.BackgroundTransparency = rbx.Color3.new(0, 0, 0), 0.45
	dim.Parent = gui
	self.gui = gui
	-- A card: an opaque paper panel that scrolls down only; one is open at a time.
	local open: any = nil
	function self.card(name: string): any
		local frame = rbx.Instance.new("ScrollingFrame")
		frame.Name, frame.Visible, frame.ScrollBarThickness = name, false, 6
		frame.BackgroundColor3, frame.BackgroundTransparency = hex("paper"), 0
		frame.ZIndex, frame.Active, frame.ClipsDescendants = 2, true, true -- over the backdrop
		frame.ScrollingDirection = rbx.Enum.ScrollingDirection.Y
		frame.ScrollBarImageColor3 = hex("kraft")
		frame.VerticalScrollBarInset = rbx.Enum.ScrollBarInset.ScrollBar
		frame.AutomaticCanvasSize = rbx.Enum.AutomaticSize.Y
		frame.CanvasSize = UDim2.fromScale(0, 0) -- grows with its rows
		local list = rbx.Instance.new("UIListLayout")
		list.Padding, list.SortOrder = rbx.UDim.new(0, 6), rbx.Enum.SortOrder.LayoutOrder
		list.HorizontalAlignment = rbx.Enum.HorizontalAlignment.Left
		list.Parent = frame
		local pad = rbx.Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = rbx.UDim.new(0, 12), rbx.UDim.new(0, 12)
		pad.PaddingTop, pad.PaddingBottom = rbx.UDim.new(0, 10), rbx.UDim.new(0, 10)
		pad.Parent = frame
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(0, 14), frame
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness = hex("ink"), theme.stroke.bold
		edge.ApplyStrokeMode, edge.Parent = rbx.Enum.ApplyStrokeMode.Border, frame
		local cap = rbx.Instance.new("UISizeConstraint") -- never sprawls on a tablet or desktop
		cap.MaxSize, cap.Parent = rbx.Vector2.new(520, 2000), frame
		deps.fit(frame, deps.slots.duneCard)
		frame.Parent = gui
		self.row(frame, 0, name, text.close, function()
			self.toggle(frame, false)
		end, { role = "close", heading = true }).Name =
			"Close"
		return frame
	end
	function self.toggle(frame: any, show: boolean?)
		if open and open ~= frame then
			open.Visible = false
		end
		frame.Visible = if show == nil then not frame.Visible else show
		open = if frame.Visible then frame else nil
		gui.Enabled = open ~= nil -- the backdrop only while a card is up
	end
	deps.bind(dim, function()
		if open then
			self.toggle(open, false)
		end
	end)
	-- A row: wrapped 16 pt text and, when `action` is given, a 44 pt button on its right.
	-- A row: wrapped body text and, when `action` is given, a 44 pt button on its right in a
	-- token role (`look.role`: accent by default; buy, skyDeep, close, kraft). `look.tag` puts a
	-- rarity word on a `look.tagOn` token chip at the left; `look.heading` sets a section title.
	function self.row(
		frame: any,
		i: number,
		line: string,
		action: string?,
		fn: (() -> ())?,
		look: any?
	): any
		local style = look or {}
		local row = rbx.Instance.new("Frame")
		row.Name, row.LayoutOrder, row.BackgroundTransparency = `Row{i}`, i, 1
		row.Size, row.AutomaticSize = UDim2.new(1, 0, 0, 48), rbx.Enum.AutomaticSize.Y
		local words = rbx.Instance.new("TextLabel")
		words.Name, words.BackgroundTransparency, words.TextWrapped = "Text", 1, true
		-- Left-aligned from the row's left edge, wrapping before the button: no layout to centre it.
		words.Size = UDim2.new(1, 0, 0, 44) -- and taller as it wraps
		if action then
			words.Size = UDim2.new(0.7, 0, 0, 44)
		end
		local role = if style.heading then "heading" else "body"
		words.AutomaticSize = rbx.Enum.AutomaticSize.Y
		words.TextSize, words.Text = theme.size(role, deps.phone), line
		words.TextColor3, words.FontFace = hex("ink"), theme.font(role, rbx.Font, rbx.Enum)
		words.TextXAlignment = rbx.Enum.TextXAlignment.Left -- inside the card's padding
		words.TextYAlignment = rbx.Enum.TextYAlignment.Center
		words.Parent = row
		if style.tag then -- the rarity word on its colour, never colour alone
			local tag = rbx.Instance.new("TextLabel")
			tag.Name, tag.Text, tag.BackgroundColor3 = "Tag", style.tag, hex(style.tagOn or "kraft")
			tag.TextColor3 = rbx.Color3.fromHex(theme.textOn(tokens, style.tagOn or "kraft"))
			tag.FontFace = theme.font("label", rbx.Font, rbx.Enum)
			tag.TextSize, tag.Size = theme.size("label", deps.phone), UDim2.new(0.2, 0, 0, 28)
			tag.Position = UDim2.new(0, 0, 0, 8) -- device-check: ignore (inside a card row, not a HUD slot)
			local pill = rbx.Instance.new("UICorner")
			pill.CornerRadius, pill.Parent = rbx.UDim.new(1, 0), tag
			tag.Parent = row
			words.Size = UDim2.new(if action then 0.48 else 0.78, 0, 0, 44) -- device-check: ignore (Scale set by the tag)
			words.Position = UDim2.new(0.22, 0, 0, 0) -- device-check: ignore (after the tag)
		end
		if action then
			local surface = style.role or "accent"
			local b = rbx.Instance.new("TextButton")
			b.Text = action
			b.Name = "Action"
			b.FontFace, b.TextSize =
				theme.font("label", rbx.Font, rbx.Enum), theme.size("label", deps.phone)
			b.Size, b.AutoButtonColor = UDim2.new(0.28, 0, 0, 44), true
			b.AnchorPoint = rbx.Vector2.new(1, 0) -- the row's right edge
			b.Position = UDim2.new(1, 0, 0, 2) -- device-check: ignore (inside a card row, not a HUD slot)
			local round = rbx.Instance.new("UICorner")
			round.CornerRadius, round.Parent = rbx.UDim.new(0, theme.radius.small), b
			b.BackgroundColor3 = hex(surface)
			b.TextColor3 = rbx.Color3.fromHex(theme.textOn(tokens, surface))
			b.Parent = row
			if fn then
				deps.bind(b, fn)
			end
		end
		row.Parent = frame
		return row
	end

	-- One quest as its own paper card: a drawn reward medallion, separated title/detail,
	-- count, progress bar, reward line, and Claim once the server says it is done.
	local function questRow(
		frame: any,
		q: any,
		i: number,
		reward: string,
		action: string?,
		fn: () -> ()
	)
		local row = rbx.Instance.new("Frame")
		row.Name, row.LayoutOrder = `Row{i}`, i
		row.Size = UDim2.new(1, 0, 0, 112)
		row.BackgroundColor3 = rbx.Color3.fromHex(theme.mix(tokens.paper, tokens.kraft, 0.16))
		row.BackgroundTransparency, row.BorderSizePixel = 0, 0
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(0, theme.radius.small), row
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness, edge.Parent = hex("ink"), theme.stroke.regular, row

		local icon = deps.iconArt.new({ rbx = rbx, theme = theme }, deps.icons.reward(q.reward))
		icon.frame.Name = "RewardIcon"
		icon.frame.Position, icon.frame.Size = UDim2.new(0, 8, 0, 8), UDim2.new(0, 40, 0, 40) -- device-check: ignore (inside a quest row)
		icon.frame.Parent = row

		local title, detail = string.match(q.text, "^([^:]+):?%s*(.*)$")
		local width = if action then -142 else -66
		local function words(name: string, y: number, h: number, role: string, copy: string)
			local label = rbx.Instance.new("TextLabel")
			label.Name, label.BackgroundTransparency, label.Text = name, 1, copy
			label.Position = UDim2.new(0, 56, 0, y) -- device-check: ignore (inside a quest row)
			label.Size = UDim2.new(1, width, 0, h) -- device-check: ignore (inside a quest row)
			label.FontFace, label.TextSize =
				theme.font(role, rbx.Font, rbx.Enum), theme.size(role, deps.phone)
			label.TextColor3 = hex(if name == "Reward" then "kraft" else "ink")
			label.TextXAlignment, label.TextWrapped = rbx.Enum.TextXAlignment.Left, true
			label.Parent = row
		end
		words("Title", 7, 20, "label", title or q.text)
		words("Detail", 29, 27, "body", detail or "")
		words("Reward", 55, 30, "label", reward)

		local count = rbx.Instance.new("TextLabel")
		count.Name, count.BackgroundTransparency = "Count", 1
		count.Text = `{math.min(q.got, q.goal)}/{q.goal}`
		count.AnchorPoint = rbx.Vector2.new(1, 0)
		count.Position, count.Size = UDim2.new(1, -10, 0, 88), UDim2.new(0, 64, 0, 18) -- device-check: ignore (inside a quest row)
		count.FontFace, count.TextSize =
			theme.font("label", rbx.Font, rbx.Enum), theme.size("label", deps.phone)
		count.TextColor3, count.TextXAlignment = hex("ink"), rbx.Enum.TextXAlignment.Right
		count.Parent = row

		local back = rbx.Instance.new("Frame")
		back.Name, back.BorderSizePixel = "Progress", 0
		back.Position = UDim2.new(0, 56, 0, 92) -- device-check: ignore (inside a quest row)
		back.Size = UDim2.new(0.58, 0, 0, 10)
		back.BackgroundColor3 = rbx.Color3.fromHex(theme.mix(tokens.paper, tokens.ink, 0.12))
		local backCorner = rbx.Instance.new("UICorner")
		backCorner.CornerRadius, backCorner.Parent = rbx.UDim.new(1, 0), back
		local fill = rbx.Instance.new("Frame")
		fill.Name, fill.BorderSizePixel = "Fill", 0
		fill.Size = UDim2.fromScale(math.clamp((q.got or 0) / math.max(q.goal, 1), 0, 1), 1)
		fill.BackgroundColor3 = hex(if q.done then "buy" else "accent")
		local fillCorner = rbx.Instance.new("UICorner")
		fillCorner.CornerRadius, fillCorner.Parent = rbx.UDim.new(1, 0), fill
		fill.Parent, back.Parent = back, row

		if action then
			local surface = if q.claimed then "kraft" else "buy"
			local b = rbx.Instance.new("TextButton")
			b.Name, b.Text, b.AutoButtonColor = "Action", action, true
			b.AnchorPoint = rbx.Vector2.new(1, 0.5)
			b.Position, b.Size = UDim2.new(1, -10, 0.56, 0), UDim2.new(0, 76, 0, 44) -- device-check: ignore (inside a quest row)
			b.FontFace, b.TextSize =
				theme.font("label", rbx.Font, rbx.Enum), theme.size("label", deps.phone)
			b.BackgroundColor3 = hex(surface)
			b.TextColor3 = rbx.Color3.fromHex(theme.textOn(tokens, surface))
			local round = rbx.Instance.new("UICorner")
			round.CornerRadius, round.Parent = rbx.UDim.new(0, theme.radius.small), b
			b.Parent = row
			deps.bind(b, fn)
		end
		row.Parent = frame
		return row
	end

	-- The questline: rows rebuilt from every EventQuestSync.
	local quests = self.card("Quests")
	local function render(rows: { any })
		for _, child in quests:GetChildren() do
			if child:IsA("Frame") and child.Name ~= "Close" then
				child:Destroy()
			end
		end
		for i, q in rows do
			local reward = deps.rules.eventReward(q.reward, text.reward)
			local action = if q.claimed then text.claimed elseif q.done then text.claim else nil
			questRow(quests, q, i, reward, action, function()
				if q.done and not q.claimed then
					deps.remotes:WaitForChild("ClaimEventQuest"):FireServer(q.id)
				end
			end)
		end
	end
	deps.remotes:WaitForChild("EventQuestSync").OnClientEvent:Connect(render)
	deps.hud.menu("QuestsButton", deps.slots.duneQuests, text.quests, function()
		self.toggle(quests)
	end, "quests")
	deps.remotes:WaitForChild("DuneSync").OnClientEvent:Connect(function(kind: string)
		if kind == "openQuests" then -- the Desert Chosen's prompt
			self.toggle(quests, true)
		end
	end)
	return self
end

return DuneCards
