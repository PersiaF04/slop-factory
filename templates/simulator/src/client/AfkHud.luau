--!strict
-- The AFK place's client (#972): when publish.afkPlaceId names this place, init.client runs
-- AfkHud.start instead of the game's full HUD — a calm island read-out: the paper chips
-- (ui/IslandChips, #1190: the earnings rate, the visit timer, Back in the corner), the chest
-- ladder (lit when its minute lands), the free-spin clock and the "tap to stay" nudge. All
-- state comes from the attributes the server publishes each tick (AfkElapsed/AfkRate/
-- AfkSpinIn/AfkChest/AfkStay); the buttons only send intents to the Afk remotes. AfkSync
-- carries the join-away pay and chest/spin/orb prizes as notice lines; an orb also pops.
-- Deps are injected so specs run it under Lune; every element sits at a Slots.luau slot.
local AfkHud = {}

local IslandChips = require("./ui/IslandChips")

export type Deps = {
	config: any,
	rules: any,
	slots: any,
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum
	player: any,
	remotes: any, -- the ReplicatedStorage.Remotes folder (or a fake with WaitForChild)
	into: any, -- the PlayerGui (or a spec container)
	onAttr: (player: any, name: string, fn: () -> ()) -> (),
	bind: (button: any, fn: () -> ()) -> (), -- Activated in play, captured in specs
	fit: (node: any, slot: any, i: number?) -> (), -- Fit.apply in play
	ui: (gui: any) -> any, -- IslandChips' env for this ScreenGui (client/AfkUi in play)
}

function AfkHud.start(deps: Deps): any
	local rbx, rules, slots, player = deps.rbx, deps.rules, deps.slots, deps.player
	local Vector2 = rbx.Vector2 -- the device check reads literal `Vector2.new`
	local text = rules.AFK_ISLAND_TEXT
	local island = rules.AFK_ISLAND
	local accent = (deps.config.theme and deps.config.theme.accent) or "#ffd43b"
	local dim, lit = "#5c6770", accent

	local gui = rbx.Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn = "AfkUI", false
	gui.ScreenInsets = rbx.Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = deps.into

	local function label(name: string, at: any): any
		local l = rbx.Instance.new("TextLabel")
		l.Name, l.BackgroundTransparency, l.TextScaled = name, 1, true
		l.TextColor3, l.Font = rbx.Color3.new(1, 1, 1), rbx.Enum.Font.FredokaOne
		deps.fit(l, at)
		l.Parent = gui
		return l
	end
	local function pill(name: string, at: any, hex: string, i: number?): any
		local b = rbx.Instance.new("TextButton")
		b.Name, b.AutoButtonColor = name, false
		b.BackgroundColor3 = rbx.Color3.fromHex(hex)
		b.TextColor3 = rbx.Color3.new(1, 1, 1)
		b.TextScaled = true
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius = rbx.UDim.new(1, 0)
		corner.Parent = b
		local floor = rbx.Instance.new("UISizeConstraint")
		floor.MinSize = Vector2.new(44, 44)
		floor.Parent = b
		local fit = rbx.Instance.new("UITextSizeConstraint")
		fit.MinTextSize, fit.MaxTextSize = 14, 22
		fit.Parent = b
		deps.fit(b, at, i)
		b.Parent = gui
		return b
	end

	-- The notice line, the visit clock under it, and the chest ladder's stepped row.
	local notice = label("Notice", slots.afkNotice)
	notice.Visible = false
	local noticeHide = 0
	local function say(line: string)
		notice.Text, notice.Visible, noticeHide = line, true, 0
	end
	local chests = {}
	for i, chest in island.chests do
		local b = pill(`Chest{i}`, slots.afkChest, dim, i)
		b.Text = string.format(text.chest, i) .. `\n+{rules.abbreviate(chest.trains)}`
		deps.bind(b, function()
			deps.remotes:WaitForChild("AfkChest"):FireServer(i)
		end)
		chests[i] = b
	end

	-- The free-spin clock, the stay nudge, the way home.
	local spin = pill("Spin", slots.afkSpin, dim)
	deps.bind(spin, function()
		deps.remotes:WaitForChild("AfkSpin"):FireServer()
	end)
	local stay = pill("Stay", slots.afkStay, lit)
	stay.Text, stay.Visible = text.stay, false
	deps.bind(stay, function()
		deps.remotes:WaitForChild("AfkStay"):FireServer()
	end)
	local chips = IslandChips.mount(deps.ui(gui), {
		gui = gui,
		fit = deps.fit,
		slots = slots,
		text = text,
	})
	deps.bind(chips.back, function()
		deps.remotes:WaitForChild("AfkBack"):FireServer()
	end)

	-- The server publishes the visit each second; the HUD mirrors it.
	local function refresh()
		local elapsed = player:GetAttribute("AfkElapsed") or 0
		chips.set(player:GetAttribute("AfkRate") or 0, elapsed)
		local due = player:GetAttribute("AfkChest") or 0
		for i, chest in island.chests do
			local b = chests[i]
			b.BackgroundColor3 = rbx.Color3.fromHex(if due == i then lit else dim)
			b.TextTransparency = if elapsed >= chest.at then 0 else 0.4
		end
		local spinIn = player:GetAttribute("AfkSpinIn") or 0
		spin.Text = if spinIn <= 0
			then text.spinReady
			else string.format(text.spin, math.floor(spinIn / 60), spinIn % 60)
		spin.BackgroundColor3 = rbx.Color3.fromHex(if spinIn <= 0 then lit else dim)
		stay.Visible = player:GetAttribute("AfkStay") == true
		-- The notice line breathes for ~4s, then steps out.
		if notice.Visible then
			noticeHide += 1
			notice.Visible = noticeHide < 4
		end
	end
	for _, attr in { "AfkElapsed", "AfkRate", "AfkSpinIn", "AfkChest", "AfkStay" } do
		deps.onAttr(player, attr, refresh)
	end
	refresh()

	-- AfkSync: "away" (the banked join pay), "chest" i amount, "spin" name amount.
	local currency = deps.config.train.currency
	deps.remotes
		:WaitForChild("AfkSync").OnClientEvent
		:Connect(function(kind: string, a: any, b: any)
			if kind == "away" then
				say(string.format(rules.HOOK_TEXT.away, rules.abbreviate(a), currency))
			elseif kind == "chest" then
				say(string.format(text.paid, rules.abbreviate(b), currency))
			elseif kind == "pop" then
				local line = string.format(text.paid, rules.abbreviate(a), currency)
				say(line)
				chips.pop(line)
			elseif kind == "spin" then
				say(string.format(text.prize, a, rules.abbreviate(b), currency))
			end
		end)

	-- Hooks "nudge" (#1756): a hop home that never lands says so on the notice line.
	deps.remotes
		:WaitForChild("Hooks").OnClientEvent
		:Connect(function(kind: string, _seconds: any, line: any)
			if kind == "nudge" and type(line) == "string" then
				say(line)
			end
		end)

	return { refresh = refresh, gui = gui }
end

return AfkHud
