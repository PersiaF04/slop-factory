--!strict
-- Client leaderboard panel (#323): a button opens a panel with one tab per configured
-- board; the tab fires `LeaderboardRequest` and the `LeaderboardSync` reply fills the
-- rows — top page, then the caller's own row when off the page. Opened by touch or a
-- device/Actions binding. Roblox globals go through .ui so specs mount fake Instances.

local Actions = require("./device/Actions")

local LeaderboardPanel = {}

LeaderboardPanel.STRINGS = {
	open = "Ranks",
	title = "Leaderboards",
	you = "You",
	empty = "No scores yet",
}

export type Board = { id: string, title: string }
export type Config = { boards: { Board }, openKey: string?, openPad: string? }
-- `menu`: the host's menu opens the panel through `toggle`, so it draws no gear (#722).
export type Host = { gui: any, cas: any?, menu: boolean? }

-- Every Roblox global the panel needs, swappable in specs.
LeaderboardPanel.ui = {
	scale = function(x: number, y: number)
		return (UDim2 :: any).fromScale(x, y)
	end,
	udim = function(x: number, y: number)
		return (UDim :: any).new(x, y)
	end,
	vec = function(x: number, y: number)
		return (Vector2 :: any).new(x, y)
	end,
	enum = function(set: string, name: string)
		return (Enum :: any)[set][name]
	end,
	make = function(className: string, props: { [string]: any }, parent: any): any
		local node = (Instance :: any).new(className)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end,
	clear = function(parent: any)
		local children: { any } = table.clone(parent:GetChildren())
		for _, child in children do
			child:Destroy()
		end
	end,
}

-- Row labels for a sync payload: the page's entries, then the caller's own row marked
-- `you` when it did not make the page.
function LeaderboardPanel.rows(payload: any): { string }
	local strings = LeaderboardPanel.STRINGS
	local mine = payload.mine
	local texts, onPage = {}, false
	for _, entry in payload.entries or {} do
		table.insert(texts, `#{entry.rank}  {entry.userId}  {entry.score}`)
		if mine and entry.userId == mine.userId then
			onPage = true
		end
	end
	if #texts == 0 then
		texts[1] = strings.empty
	end
	if mine and not onPage then
		table.insert(texts, `{strings.you} #{mine.rank}  {mine.score}`)
	end
	return texts
end

local function sized(ui: any, node: any)
	ui.make("UITextSizeConstraint", { MinTextSize = 14 }, node)
	ui.make("UISizeConstraint", { MinSize = ui.vec(44, 44) }, node)
end

local function frame(ui: any, name: string, parent: any, extra: { [string]: any }?): any
	local props: { [string]: any } = {
		Name = name,
		Size = ui.scale(1, 0),
		AutomaticSize = ui.enum("AutomaticSize", "Y"),
		BackgroundTransparency = 1,
	}
	local extraProps: { [string]: any } = extra or {}
	for key, value in extraProps do
		props[key] = value
	end
	return ui.make("Frame", props, parent)
end

-- Mounts under host.gui; returns the root frame, gear, tab buttons and the rows frame.
function LeaderboardPanel.mount(remotes: any, config: Config, host: Host)
	local ui = LeaderboardPanel.ui
	local strings = LeaderboardPanel.STRINGS
	local make, gui = ui.make, host.gui
	gui.ScreenInsets = ui.enum("ScreenInsets", "CoreUISafeInsets")

	local gear = if host.menu
		then nil
		else make("TextButton", {
			Name = "LeaderboardsButton",
			Text = strings.open,
			AnchorPoint = ui.vec(1, 0),
			Position = ui.scale(0.9, 0.01),
			Size = ui.scale(0.07, 0.05),
			TextScaled = true,
		}, gui)
	if gear then
		sized(ui, gear)
	end

	local panel = frame(ui, "LeaderboardPanel", gui, {
		AnchorPoint = ui.vec(1, 0),
		Position = ui.scale(0.99, 0.08),
		Size = ui.scale(0.45, 0),
		Visible = false,
	})
	make("UIListLayout", { Padding = ui.udim(0, 4) }, panel)
	make("TextLabel", {
		Name = "Title",
		Text = strings.title,
		Size = ui.scale(1, 0),
		AutomaticSize = ui.enum("AutomaticSize", "Y"),
		TextScaled = true,
		BackgroundTransparency = 1,
	}, panel)

	local tabs = frame(ui, "Tabs", panel)
	make("UIListLayout", {
		FillDirection = ui.enum("FillDirection", "Horizontal"),
		Padding = ui.udim(0, 4),
	}, tabs)

	local list = frame(ui, "Rows", panel)
	make("UIListLayout", { Padding = ui.udim(0, 2) }, list)

	local current: string? = config.boards[1] and config.boards[1].id
	local function ask()
		if current then
			remotes.LeaderboardRequest:FireServer(current, 1)
		end
	end

	local function show(payload: any)
		if payload.board ~= current then
			return
		end
		ui.clear(list)
		for index, text in LeaderboardPanel.rows(payload) do
			local label = make("TextLabel", {
				Name = `Row{index}`,
				Text = text,
				Size = ui.scale(1, 0),
				AutomaticSize = ui.enum("AutomaticSize", "Y"),
				TextScaled = true,
				BackgroundTransparency = 1,
			}, list)
			make("UITextSizeConstraint", { MinTextSize = 14 }, label)
		end
	end
	remotes.LeaderboardSync.OnClientEvent:Connect(show)

	local tabButtons: { any } = {}
	for _, board in config.boards do
		local tab = make("TextButton", {
			Name = `Tab{board.id}`,
			Text = board.title,
			Size = ui.scale(0.3, 0),
			AutomaticSize = ui.enum("AutomaticSize", "Y"),
			TextScaled = true,
		}, tabs)
		sized(ui, tab)
		tab.Activated:Connect(function()
			current = board.id
			ask()
		end)
		table.insert(tabButtons, tab)
	end

	local function toggle()
		panel.Visible = not panel.Visible
		if panel.Visible then
			ask()
		end
	end
	if gear then
		gear.Activated:Connect(toggle)
	end
	if host.cas then
		local began = ui.enum("UserInputState", "Begin")
		Actions.bind(host.cas, "LeaderboardsMenu", {
			title = strings.open,
			keyboard = { ui.enum("KeyCode", config.openKey or "L") },
			gamepad = { ui.enum("KeyCode", config.openPad or "ButtonX") },
			menu = host.menu,
		}, function(state) -- on the press only: the release would close it again
			if state == began then
				toggle()
			end
		end)
	end

	return { root = panel, gear = gear, tabs = tabButtons, list = list, toggle = toggle }
end

return LeaderboardPanel
