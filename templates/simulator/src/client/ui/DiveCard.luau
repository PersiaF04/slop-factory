--!strict
-- Kite Dive's result card (#1167): after a landing, the grade, rings and pay the server sent,
-- then the best-dive board (DiveScore.rank on the server: the top dives of the last minutes).
-- It opens through Motion on the Panels layer at Slots.diveCard, closes on a tap or after
-- SHOW seconds, and refreshes when the board lands just after the result. Deps are injected
-- so specs run it under Lune.
local DiveCard = {}

export type Deps = {
	text: any, -- DiveScore.TEXT
	rbx: any, -- Instance, UDim, UDim2, Vector2, Color3, Enum, Font
	Theme: any, -- shared Theme (tokens, font, size)
	phone: () -> boolean,
	slots: any,
	fit: (node: any, slot: any) -> (), -- Fit.apply
	layer: (name: string) -> any, -- env.layers.get
	motion: any, -- env.motion
	Paper: any, -- DivePaper
	abbreviate: (n: number) -> string,
	currency: string,
	delay: (seconds: number, fn: () -> ()) -> (),
}

DiveCard.ROWS = 9 -- grade, rings, pay, the board title and 5 board rows
DiveCard.SHOW = 6 -- seconds the card stays up

function DiveCard.new(deps: Deps)
	local rbx, text, self = deps.rbx, deps.text, {}
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2 -- the device checks read the bare names
	local board: { any }, last: any = {}, nil
	local card = deps.Paper.make(deps, "TextButton", deps.layer("Panels"), "paper")
	card.Name, card.Visible, card.Text, card.AutoButtonColor = "DiveCard", false, "", false
	deps.fit(card, deps.slots.diveCard)
	local floor = rbx.Instance.new("UISizeConstraint") -- the whole card is the close tap
	floor.MinSize, floor.Parent = Vector2.new(44, 44), card
	local list = rbx.Instance.new("UIListLayout")
	list.SortOrder, list.Parent = rbx.Enum.SortOrder.LayoutOrder, card
	local ink, rows = rbx.Color3.fromHex(deps.Theme.textOn(deps.Theme.base, "paper")), {}
	for i = 1, DiveCard.ROWS do
		local row = deps.Paper.make(deps, "TextLabel", card)
		row.LayoutOrder, row.TextColor3 = i, ink
		row.Size = UDim2.fromScale(1, 1 / DiveCard.ROWS)
		rows[i] = row
	end

	local function paint()
		local lines = {}
		if last then
			table.insert(lines, text.grade[last.grade])
			table.insert(lines, string.format(text.rings, last.rings, last.of))
			local paid = if last.landed then text.landed else text.missed
			table.insert(lines, string.format(paid, deps.abbreviate(last.breeze), deps.currency))
		end
		table.insert(lines, text.board)
		for i, e in board do
			table.insert(lines, string.format(text.row, i, e.name, e.score))
		end
		for i, row in rows do
			row.Text = lines[i] or ""
		end
	end

	-- DiveSync "end" (not cancelled): open on the result.
	function self.result(result: any)
		last = result
		paint()
		card.Visible = true
		deps.motion.open(card)
		deps.delay(DiveCard.SHOW, function()
			if last == result then
				card.Visible = false
			end
		end)
	end

	-- DiveSync "board": lands just after "end", so an open card refreshes.
	function self.board(entries: { any })
		board = entries
		if card.Visible then
			paint()
		end
	end

	function self.hide()
		card.Visible = false
	end
	card.Activated:Connect(function()
		deps.motion.close(card, function()
			card.Visible = false
		end)
	end)
	return self
end

return DiveCard
