--!strict
-- RushBoard (#1756): Breeze Rush's crown pill on the top-band rushBoard slot — the round's
-- top three (the leader in premium gold) plus the player's own rank, chalk on the dark kraft
-- pill. RushSync's payload drives it: `on` gates the pill, `won` plays the shared
-- ui/ResultCard once — the same consumer pattern MinigameResult uses (#1756). The countdown
-- stays on the notice line; the server owns every number.
--
--   local board = RushBoard.new({ rbx, theme, phone, layer, fit, slot, fmt })
--   board.render(payload) -- a RushSync payload; `on ~= true` hides it
local PaperKit = require("./PaperKit")

local RushBoard = {}

RushBoard.TEXT = table.freeze({
	leader = "♛ %s · %s", -- the crown row: premium on the dark pill
	row = "%d. %s · %s",
	mine = "You #%d · %s",
	empty = "No scores yet",
	unranked = "Earn Breeze to place",
})

-- The round-end card's strings for ui/ResultCard: the crown line pairs the winner's name
-- (or "You") with the winning total, `rank` shows the player's own placement.
RushBoard.RESULT_TEXT = table.freeze({
	title = "Breeze Rush",
	win = "You won Breeze Rush!",
	done = "Breeze Rush over",
	newBest = "CROWNED",
	xp = "♛ %s · %s",
	rank = "You placed #%d",
	reward = "+%s %s",
	again = "Nice!",
	leave = "Close",
})

-- Maps a `won` payload to the result shape ResultCard.play takes: the winner's total counts
-- up, stars by placement, CROWNED + the perk reward when the player took it.
function RushBoard.result(payload: any, me: string, perk: string): any
	local won, mine = payload.won, payload.mine
	local crown, rank = won.name == me, mine and mine.rank or 0
	return {
		outcome = crown and "win" or "done",
		score = won.total or 0,
		stars = if crown then 3 elseif rank == 2 then 2 elseif rank == 3 then 1 else 0,
		newBest = crown,
		level = if crown then "You" else won.name, -- the crown line's name
		xp = won.total or 0,
		rank = mine and mine.rank,
		rewards = crown and { { item = perk, amount = 1 } } or {},
	}
end

function RushBoard.new(d: any)
	local rbx, Theme = d.rbx, d.theme
	local K, k = Theme.base, PaperKit.new({ rbx = rbx, theme = Theme, phone = d.phone })
	local UDim2, text = rbx.UDim2, RushBoard.TEXT
	local root = k.box(d.layer, K.kraft, Theme.radius.large, Theme.stroke.regular)
	root.Name, root.Visible = "RushBoard", false
	d.fit(root, d.slot)
	local list = rbx.Instance.new("UIListLayout")
	list.FillDirection = rbx.Enum.FillDirection.Vertical
	list.HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center
	list.VerticalAlignment = rbx.Enum.VerticalAlignment.Center
	list.Padding = rbx.UDim.new(0.02, 0)
	list.SortOrder = rbx.Enum.SortOrder.LayoutOrder
	list.Parent = root
	-- One row per board line; chalk on the dark pill, the leader in premium.
	local function row(name: string, order: number, colour: string, role: string?): any
		local l = k.label(root, role or "label", colour)
		l.Name, l.LayoutOrder = name, order
		l.Size = UDim2.fromScale(0.96, 0.23)
		l.TextXAlignment, l.TextTruncate = rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
		local cap = rbx.Instance.new("UITextSizeConstraint")
		cap.MinTextSize, cap.Parent = 14, l -- the phone floor
		return l
	end
	local crown = row("Crown", 1, K.premium, "number")
	local rows = { row("Row2", 2, K.chalk), row("Row3", 3, K.chalk) }
	local mine = row("Mine", 4, K.accent)

	local api = { root = root }
	function api.render(payload: any)
		if not payload or payload.on ~= true then
			root.Visible = false
			return
		end
		root.Visible = true
		local board = payload.board or {}
		crown.Text = if board[1]
			then string.format(text.leader, board[1].name, d.fmt(board[1].total))
			else text.empty
		for i, l in rows do
			local entry = board[i + 1]
			l.Visible = entry ~= nil
			if entry then
				l.Text = string.format(text.row, i + 1, entry.name, d.fmt(entry.total))
			end
		end
		local own = payload.mine
		mine.Text = if own
			then string.format(text.mine, own.rank, d.fmt(own.total))
			else text.unranked
	end
	return api
end

function RushBoard.mount(env: any, remotes: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Framework, Sim = ReplicatedStorage.Framework, ReplicatedStorage.Simulator
	local Theme, Rules, Slots = require(Sim.Theme), require(Sim.Rules), require(Sim.Slots)
	local Fit, device = require(Framework.device.Fit), require(Framework.device.Device).read()
	local phone = device.smallScreen
	local board = RushBoard.new({
		rbx = env.rbx,
		theme = Theme,
		phone = phone,
		layer = env.layers.get("Game"), -- up over the plaza while a round runs
		fit = Fit.apply,
		slot = Slots.rushBoard,
		fmt = Rules.abbreviate,
	})
	-- The round-end card: the shared ResultCard on the Panels layer, mounted the way
	-- MinigameResult mounts it.
	local card = (require("./ResultCard") :: any).mount({
		rbx = env.rbx,
		theme = Theme,
		Fit = Fit,
		slot = Slots.mgResult,
		layer = env.layers.get("Panels"),
		motion = env.motion,
		delay = task.delay,
		tap = function(button: GuiButton, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		coinFly = env.coinFly,
		panel = function(title: string)
			return (require("./PaperPanel") :: any).new(
				{ rbx = env.rbx, theme = Theme, close = Rules.HUD_TEXT.close, phone = phone },
				{ title = title }
			)
		end,
		fmt = Rules.abbreviate,
		text = RushBoard.RESULT_TEXT,
		phone = phone,
		landscape = device.preset ~= "phonePortrait",
	})
	local perk = Rules.rushEvent(require(Sim.Config)).perk.name
	local function close() end -- both chips just fold the announcement
	local sync = remotes:WaitForChild("RushSync") :: RemoteEvent
	sync.OnClientEvent:Connect(function(payload: any)
		board.render(payload)
		if payload and payload.won then
			card.play(
				RushBoard.result(payload, env.player.Name, perk),
				{ again = close, leave = close }
			)
		end
	end)
	return board
end

return RushBoard
