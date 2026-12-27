--!strict
-- The leaderboards card (#1210): a paper tab per HubBoards board, a Global / Friends switch
-- and LeaderRows' pooled rows. A tab asks the server (LeaderboardRequest) only when its reply
-- is older than FRESH s, so flicking tabs never spams; no reply in WAIT s reads as resting.
-- Taps are 44 px GuiButtons (touch, click, pad); Theme tokens, HubBoards.TEXT strings.
local LeaderPanel = {}

LeaderPanel.FRESH = 30 -- s a board's reply is reused before asking again
LeaderPanel.WAIT = 5 -- s without a reply before the card says the boards are resting

export type Opts = {
	logic: any, -- ReplicatedStorage.Simulator.HubBoards
	theme: any, -- ReplicatedStorage.Simulator.Theme
	rows: any, -- client/ui/LeaderRows
	phone: boolean?,
	abbreviate: (number) -> string, -- Rules.abbreviate
	tap: (button: any, fn: () -> ()) -> (), -- Activated
	ask: (boardId: string) -> (), -- fires LeaderboardRequest(boardId, 1)
	now: () -> number, -- os.clock
	delay: (number, () -> ()) -> (), -- task.delay
}

function LeaderPanel.new(env: any, o: Opts)
	local r, L, tk = env.rbx, o.logic, o.theme
	local pool = o.rows.new(env, { theme = tk, phone = o.phone, count = L.TOP + 1 })
	local make, text, hex, UDim2 = pool.kit.make, pool.kit.text, pool.kit.hex, r.UDim2
	local root = make("Frame", { Name = "LeaderPanel", Size = UDim2.fromScale(1, 0) }, nil)
	root.AutomaticSize, root.BackgroundTransparency = r.Enum.AutomaticSize.Y, 1
	local down = make("UIListLayout", { Padding = r.UDim.new(0, 8) }, root)
	down.SortOrder = r.Enum.SortOrder.LayoutOrder

	local function strip(order: number): any -- a row of equal buttons
		local f = make("Frame", { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order }, root)
		f.BackgroundTransparency = 1
		local across = make("UIListLayout", { Padding = r.UDim.new(0.02, 0) }, f)
		across.FillDirection = r.Enum.FillDirection.Horizontal
		return f
	end
	local function button(parent: any, label: string, count: number): any
		local b = text("TextButton", "label", parent, { Text = label, AutoButtonColor = false })
		b.Size, b.BackgroundTransparency = UDim2.fromScale(1 / count - 0.02, 1), 0
		make("UICorner", { CornerRadius = r.UDim.new(0, tk.radius.small) }, b)
		local edge = make("UIStroke", { Color = hex("ink"), Thickness = tk.stroke.regular }, b)
		edge.ApplyStrokeMode = r.Enum.ApplyStrokeMode.Border
		make("UISizeConstraint", { MinSize = r.Vector2.new(44, 44) }, b)
		env.motion.press(b)
		return b
	end

	local state = { board = L.BOARDS[1].id, scope = "global", ticket = 0 }
	local cache: { [string]: { payload: any, at: number } } = {}
	local tabs: { [string]: any }, scopes: { [string]: any } = {}, {}
	local tabRow, scopeRow = strip(1), strip(2)
	pool.list.LayoutOrder, pool.list.Parent = 3, root
	local status =
		text("TextLabel", "body", root, { Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 4 })
	local function paint()
		for id, b in tabs do
			b.BackgroundColor3 = hex(if id == state.board then "paper" else "kraft")
		end
		for id, b in scopes do
			b.BackgroundColor3 = hex(if id == state.scope then "sky" else "paper")
		end
	end
	local function render(fresh: boolean)
		local hit = cache[state.board]
		local p = hit and hit.payload
		local rows = {}
		if p then
			local friends = state.scope == "friends"
			local page = if friends then p.friends else p.entries
			rows = L.rows(page, p.names, p.mine, o.abbreviate, friends)
		end
		pool.draw(rows, L.rankText, fresh, o.delay)
		status.Text = if not p
			then L.TEXT.loading
			elseif #rows == 0 then L.TEXT.empty
			else L.TEXT.updates
	end
	local function select(board: string)
		state.board = board
		paint()
		render(false)
		local hit = cache[board]
		if not hit or o.now() - hit.at >= LeaderPanel.FRESH then
			state.ticket += 1
			local ticket = state.ticket
			o.ask(board)
			o.delay(LeaderPanel.WAIT, function()
				if state.ticket == ticket and not cache[board] then
					status.Text = L.TEXT.resting
				end
			end)
		end
	end

	for _, def in L.BOARDS do
		tabs[def.id] = button(tabRow, L.TEXT[def.id], #L.BOARDS)
		o.tap(tabs[def.id], function()
			select(def.id)
		end)
	end
	for _, scope in { "global", "friends" } do
		scopes[scope] = button(scopeRow, L.TEXT[scope], 2)
		o.tap(scopes[scope], function()
			state.scope = scope
			paint()
			render(true)
		end)
	end
	paint()
	render(false)

	local self = { root = root, tabs = tabs, scopes = scopes, rows = pool.rows, status = status }
	-- A LeaderboardSync reply: cached by board, drawn when it is the board on show.
	function self.show(payload: any)
		if type(payload) ~= "table" or not L.board(payload.board) then
			return
		end
		cache[payload.board] = { payload = payload, at = o.now() }
		if payload.board == state.board then
			render(true)
		end
	end
	function self.open() -- the card opened: show the current board, asking if stale
		select(state.board)
	end
	return self
end

return LeaderPanel
