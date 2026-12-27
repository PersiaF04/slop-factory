--!strict
-- Client panel for the daily streak and live events (#334): a row per streak day, a claim
-- button and the running event with its end time, all drawn from the server's StreakSync
-- view (LiveOps.view). Texts come from STRINGS, so a game can swap or translate them. Taps
-- send the ClaimStreak intent, and the panel opens by itself on join when a claim is ready,
-- unless `host.menu`: then the host's menu opens it through `toggle` and shows the waiting
-- claim as a badge, and the panel draws no open button of its own (#722).
-- Every Roblox global goes through StreakPanel.ui so a Lune spec can mount it on fake
-- Instances. Device rules: the button and claim carry MinSize = Vector2.new(44, 44) via ui.vec;
-- the open action binds Enum.KeyCode.ButtonL1 through device/Actions.

local Actions = require("./device/Actions")
local Cleanup = require("./Cleanup")
local Style = require("./Style")

local StreakPanel = {}

StreakPanel.STRINGS = {
	open = "Daily",
	title = "Daily streak",
	day = "Day",
	claim = "Claim",
	claimed = "Come back tomorrow",
	endsIn = "ends in",
}
export type Strings = typeof(StreakPanel.STRINGS)

-- `style` names the Style preset whose unit sizes the panel (default classic).
export type Host = {
	gui: any,
	cas: Actions.Service?,
	minText: number?,
	style: string?,
	menu: boolean?,
}

-- Every Roblox global the panel needs, swappable in specs.
StreakPanel.ui = {
	scale = function(x: number, y: number)
		return (UDim2 :: any).fromScale(x, y)
	end,
	vec = function(x: number, y: number)
		return (Vector2 :: any).new(x, y)
	end,
	offset = function(px: number)
		return (UDim :: any).new(0, px)
	end,
	key = function(name: string)
		return (Enum :: any).KeyCode[name]
	end,
	began = function()
		return (Enum :: any).UserInputState.Begin
	end,
	make = function(className: string, props: { [string]: any }, parent: any): any
		local node = (Instance :: any).new(className)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end,
}

-- "2h 5m", "4m" or "30s" until an event ends.
function StreakPanel.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return `{s // 3600}h {s % 3600 // 60}m`
	end
	return if s >= 60 then `{s // 60}m` else `{s}s`
end

-- The panel's texts for a StreakSync view: one per streak day, the claim button, the event.
function StreakPanel.lines(
	view: any,
	strings: Strings
): { days: { string }, claim: string, event: string }
	local days = {}
	for k, reward in view.rewards do
		local mark = if view.day > 0 and k == (view.day - 1) % #view.rewards + 1 then "> " else ""
		table.insert(days, `{mark}{strings.day} {k}: {reward}`)
	end
	local event = view.events[1]
	return {
		days = days,
		claim = if view.ready then `{strings.claim} {view.reward}` else strings.claimed,
		event = if event
			then `{event.id} {strings.endsIn} {StreakPanel.duration(event.endsAt - view.now)}`
			else "",
	}
end

-- Mounts under host.gui; returns the root frame, the open button, the claim button, the day
-- labels and the event label.
function StreakPanel.mount(remotes: any, strings: Strings?, host: Host)
	local ui, make, gui = strings or StreakPanel.STRINGS, StreakPanel.ui.make, host.gui
	local preset = Style.get(host.style)
	local base = host.minText or Style.text(preset, "small")
	-- A scaled text node with the phone text floor, and a 44 pt minimum when it is tapped.
	local function node(className: string, name: string, size: any, parent: any): any
		local made = make(className, { Name = name, Size = size, TextScaled = true }, parent)
		make("UITextSizeConstraint", { MinTextSize = base }, made)
		if className == "TextButton" then
			make("UISizeConstraint", { MinSize = StreakPanel.ui.vec(44, 44) }, made)
		end
		return made
	end
	local open = if host.menu
		then nil
		else node("TextButton", "StreakButton", StreakPanel.ui.scale(0.08, 0.05), gui)
	if open then
		open.Text, open.Position = ui.open, StreakPanel.ui.scale(0.01, 0.12)
	end
	local panel = make("Frame", {
		Name = "StreakPanel",
		Position = StreakPanel.ui.scale(0.3, 0.2),
		Size = StreakPanel.ui.scale(0.4, 0.6),
		Visible = false,
	}, gui)
	make("UICorner", { CornerRadius = StreakPanel.ui.offset(Style.corner(preset)) }, panel)
	make("UIListLayout", { Padding = StreakPanel.ui.offset(Style.space(preset, 1)) }, panel)
	local function label(name: string): any
		return node("TextLabel", name, StreakPanel.ui.scale(1, 0.1), panel)
	end
	label("Title").Text = ui.title
	local claim = node("TextButton", "Claim", StreakPanel.ui.scale(1, 0.12), panel)
	claim.Text = ui.claimed
	local event = label("Event")
	local days: { any } = {}
	local synced = false
	-- The last StreakSync and its watchers: a widget mounted later still gets the join view.
	local last: any, watchers: { (any) -> () } = nil, {}

	local function toggle()
		panel.Visible = not panel.Visible
	end
	local bag = Cleanup.new()
	bag:add(panel)
	if open then
		bag:add(open)
		bag:connect(open.Activated, toggle)
	end
	bag:connect(claim.Activated, function()
		remotes.ClaimStreak:FireServer()
	end)
	if host.cas then
		Actions.bind(host.cas, "DailyStreak", {
			title = ui.open,
			keyboard = { StreakPanel.ui.key("F3") },
			gamepad = { StreakPanel.ui.key("ButtonL1") },
			menu = host.menu,
		}, function(state)
			if state == StreakPanel.ui.began() then
				toggle()
			end
		end)
		bag:add(function()
			Actions.unbind(host.cas, "DailyStreak")
		end)
	end
	bag:connect(remotes.StreakSync.OnClientEvent, function(view)
		local lines = StreakPanel.lines(view, ui)
		for k, text in lines.days do
			days[k] = days[k] or label(`Day{k}`)
			days[k].Text = text
		end
		claim.Text, event.Text = lines.claim, lines.event
		if not synced and view.ready and not host.menu then
			panel.Visible = true -- a claim is waiting: show it on join
		end
		synced, last = true, view
		for _, watcher in watchers do
			watcher(view)
		end
	end)
	-- unmount() destroys the panel's Instances and drops every connection in one call.
	return {
		root = panel,
		open = open,
		claim = claim,
		days = days,
		event = event,
		toggle = toggle,
		-- Calls `fn` with every StreakSync view, the last one at once if it has come.
		watch = function(fn: (any) -> ())
			table.insert(watchers, fn)
			if last then
				fn(last)
			end
		end,
		unmount = function()
			bag:clean()
		end,
	}
end

return StreakPanel
