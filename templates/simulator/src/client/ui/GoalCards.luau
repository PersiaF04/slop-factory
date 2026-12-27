--!strict
-- GoalCards (#1178): the Goals panel's board. A "Next up" heading over SLOTS pooled GoalCards
-- (the live queue, ready first, then this session's stamps, from shared/GoalBoard), then a
-- "This session" heading over a kraft note of the session's gains. render() only restyles:
-- the cards are built once, so the goal tick never creates instances.
--
--   local board = GoalCards.new(env, { text = Rules.GOAL_TEXT, icons = GoalIcons, bind = bind, onGo = go })
--   board.frame.Parent = goalsList
--   board.render(GoalBoard.cards(state, queue), sessionLines, os.clock())
local GoalCard = require("./GoalCard")

local GoalCards = {}

GoalCards.SLOTS = 8 -- the whole goal queue (5) plus the session's stamps (GoalBoard.MAX_DONE)
GoalCards.GAP = 10 -- px between cards

function GoalCards.new(env: GoalCard.Env, opts: GoalCard.Opts)
	local rbx, Theme, text = env.rbx, env.theme, opts.text
	local Enum, UDim2 = rbx.Enum, rbx.UDim2
	local function make(class: string, parent: any, props: { [string]: any }): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local frame = make("Frame", nil, {
		Name = "GoalCards",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	make("UIListLayout", frame, {
		Padding = rbx.UDim.new(0, GoalCards.GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local function words(role: string, order: number, props: { [string]: any }): any
		props.LayoutOrder, props.BackgroundTransparency = order, props.BackgroundTransparency or 1
		props.FontFace, props.TextSize =
			Theme.font(role, rbx.Font, Enum), Theme.size(role, env.phone)
		props.TextColor3, props.TextXAlignment =
			rbx.Color3.fromHex(Theme.base.ink), Enum.TextXAlignment.Left
		props.Size, props.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
		props.TextWrapped = true
		return make("TextLabel", frame, props)
	end
	words("heading", 0, { Name = "Next", Text = text.next })
	local cards = {}
	for i = 1, GoalCards.SLOTS do
		cards[i] = GoalCard.new(env, opts)
		cards[i].root.Name, cards[i].root.LayoutOrder = `Goal{i}`, i
		cards[i].root.Parent = frame
	end
	words("heading", GoalCards.SLOTS + 1, { Name = "SessionHeading", Text = text.session })
	local note = words("body", GoalCards.SLOTS + 2, {
		Name = "Session",
		BackgroundTransparency = 0,
		BackgroundColor3 = rbx.Color3.fromHex(Theme.mix(Theme.base.paper, Theme.base.kraft, 0.25)),
	})
	make("UICorner", note, { CornerRadius = rbx.UDim.new(0, Theme.radius.small) })
	make(
		"UIStroke",
		note,
		{ Color = rbx.Color3.fromHex(Theme.base.ink), Thickness = Theme.stroke.hairline }
	)
	make("UIPadding", note, {
		PaddingLeft = rbx.UDim.new(0, 12),
		PaddingRight = rbx.UDim.new(0, 12),
		PaddingTop = rbx.UDim.new(0, 8),
		PaddingBottom = rbx.UDim.new(0, 8),
	})

	local board = { frame = frame }
	-- Show `list` (GoalBoard.cards) on the pool, top down, and the session's lines in the note.
	function board.render(list: { any }, session: { string }, now: number)
		for i, card in cards do
			card.show(list[i], now)
		end
		note.Text = table.concat(session, "\n")
		note.Visible = #session > 0
	end
	function board.stop()
		for _, card in cards do
			card.stop()
		end
		frame:Destroy()
	end
	return board
end

return table.freeze(GoalCards)
