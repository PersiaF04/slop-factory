--!strict
-- The dune HUD's cards (#1017): panels at the duneCard slot whose rows wrap at 16 pt and scroll
-- (390-wide phones). First the Desert Chosen's five steps, each with a Claim once done.
local DuneCards = {}

export type Deps = {
	hud: any, -- DuneHud.start's: gui, pill
	rbx: any,
	rules: any,
	slots: any,
	remotes: any,
	fit: (node: any, slot: any, i: number?) -> (),
	bind: (button: any, fn: () -> ()) -> (),
}

function DuneCards.start(deps: Deps): any
	local rbx, text, UDim2 = deps.rbx, deps.rules.DUNE_TEXT, deps.rbx.UDim2
	local self = {}

	-- A card: a dark scrolling panel; one is open at a time.
	local open: any = nil
	function self.card(name: string): any
		local frame = rbx.Instance.new("ScrollingFrame")
		frame.Name, frame.Visible, frame.ScrollBarThickness = name, false, 6
		frame.BackgroundColor3, frame.BackgroundTransparency = rbx.Color3.fromHex("#2b1d14"), 0.15
		frame.AutomaticCanvasSize = rbx.Enum.AutomaticSize.Y
		frame.CanvasSize = UDim2.fromScale(0, 0)
		local list = rbx.Instance.new("UIListLayout")
		list.Padding, list.SortOrder = rbx.UDim.new(0, 6), rbx.Enum.SortOrder.LayoutOrder
		list.Parent = frame
		frame.ZIndex = 5 -- over the HUD's own buttons, which the open card may cover
		deps.fit(frame, deps.slots.duneCard)
		frame.Parent = deps.hud.gui
		self.row(frame, 0, "", text.close, function()
			self.toggle(frame, false)
		end).Name =
			"Close"
		return frame
	end
	function self.toggle(frame: any, show: boolean?)
		if open and open ~= frame then
			open.Visible = false
		end
		frame.Visible = if show == nil then not frame.Visible else show
		open = if frame.Visible then frame else nil
	end
	-- A row: wrapped 16 pt text and, when `action` is given, a 44 pt button on its right.
	function self.row(frame: any, i: number, line: string, action: string?, fn: (() -> ())?): any
		local row = rbx.Instance.new("Frame")
		row.Name, row.LayoutOrder, row.BackgroundTransparency = `Row{i}`, i, 1
		row.Size, row.AutomaticSize = UDim2.new(1, -10, 0, 64), rbx.Enum.AutomaticSize.Y
		local across = rbx.Instance.new("UIListLayout") -- the words, then the button
		across.FillDirection, across.Padding =
			rbx.Enum.FillDirection.Horizontal, rbx.UDim.new(0.02, 0)
		across.SortOrder, across.Parent = rbx.Enum.SortOrder.LayoutOrder, row
		local words = rbx.Instance.new("TextLabel")
		words.Name, words.BackgroundTransparency, words.TextWrapped = "Text", 1, true
		words.Size = UDim2.new(0.7, 0, 0, 56) -- and taller as it wraps
		if not action then
			words.Size = UDim2.new(1, 0, 0, 56)
		end
		words.AutomaticSize = rbx.Enum.AutomaticSize.Y
		words.TextSize, words.Text = 16, line
		words.TextColor3, words.Font = rbx.Color3.new(1, 1, 1), rbx.Enum.Font.FredokaOne
		words.TextXAlignment = rbx.Enum.TextXAlignment.Left
		words.Parent = row
		if action then
			local b = rbx.Instance.new("TextButton")
			b.Name, b.Text, b.TextSize, b.Font = "Action", action, 18, rbx.Enum.Font.FredokaOne
			b.Size = UDim2.new(0.28, 0, 0, 48)
			b.LayoutOrder = 1
			b.BackgroundColor3, b.TextColor3 =
				rbx.Color3.fromHex("#e8590c"), rbx.Color3.new(1, 1, 1)
			b.Parent = row
			if fn then
				deps.bind(b, fn)
			end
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
			local icon = text.icons[q.kind] or ""
			local reward = deps.rules.eventReward(q.reward, text.reward)
			local line = `{icon} {q.text} ({math.min(q.got, q.goal)}/{q.goal}) → {reward}`
			local action = if q.claimed then text.claimed elseif q.done then text.claim else nil
			self.row(quests, i, line, action, function()
				if q.done and not q.claimed then
					deps.remotes:WaitForChild("ClaimEventQuest"):FireServer(q.id)
				end
			end)
		end
	end
	deps.remotes:WaitForChild("EventQuestSync").OnClientEvent:Connect(render)
	local button = deps.hud.pill("QuestsButton", deps.slots.duneQuests, "#8c5a2b")
	button.Text = text.quests
	deps.bind(button, function()
		self.toggle(quests)
	end)
	deps.remotes:WaitForChild("DuneSync").OnClientEvent:Connect(function(kind: string)
		if kind == "openQuests" then -- the Desert Chosen's prompt
			self.toggle(quests, true)
		end
	end)
	return self
end

return DuneCards
