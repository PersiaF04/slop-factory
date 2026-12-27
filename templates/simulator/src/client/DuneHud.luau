--!strict
-- The dune place's client (#1017): when publish.eventPlaceIds.dune names this place, init.client
-- runs DuneHud.start instead of the game's full HUD, as the AFK island runs AfkHud: the Spice
-- balance, a notice line, Train for the wind-storms and Back to Kite Rush. Buttons only send
-- intents; the balance mirrors leaderstats. Every element sits at a Slots.luau slot (Fit-checked
-- on a 390-wide phone). Deps are injected so specs run it under Lune.
local DuneHud = {}

export type Deps = {
	rules: any,
	slots: any,
	rbx: any, -- Instance/UDim/Vector2/Color3/Enum
	remotes: any, -- the Remotes folder (or a fake with WaitForChild)
	into: any, -- the PlayerGui (or a spec container)
	balance: () -> number, -- the player's Spice, from leaderstats
	event: any, -- the dune event: the Wurm's shared clock
	now: () -> number, -- workspace:GetServerTimeNow()
	onBalance: (fn: () -> ()) -> (),
	bind: (button: any, fn: () -> ()) -> (), -- Activated in play, captured in specs
	fit: (node: any, slot: any, i: number?) -> (), -- Fit.apply in play
	-- device/Actions in play: keyboard and gamepad inputs for an action (its pill is the touch one)
	keys: (name: string, title: string, keyboard: any, gamepad: any, fn: () -> ()) -> (),
}

function DuneHud.start(deps: Deps): any
	local rbx, rules, slots = deps.rbx, deps.rules, deps.slots
	local Vector2 = rbx.Vector2 -- the device check reads literal `Vector2.new`
	local text = rules.DUNE_TEXT
	local gui = rbx.Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn = "DuneUI", false
	gui.ScreenInsets = rbx.Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = deps.into

	local function label(name: string, at: any): any
		local l = rbx.Instance.new("TextLabel")
		l.Name, l.BackgroundTransparency, l.TextScaled = name, 1, true
		l.TextColor3, l.Font = rbx.Color3.new(1, 1, 1), rbx.Enum.Font.FredokaOne
		l.TextStrokeTransparency = 0.3
		deps.fit(l, at)
		l.Parent = gui
		return l
	end
	local function pill(name: string, at: any, hex: string, i: number?): any
		local b = rbx.Instance.new("TextButton")
		b.Name, b.AutoButtonColor, b.TextScaled = name, false, true
		b.BackgroundColor3, b.TextColor3 = rbx.Color3.fromHex(hex), rbx.Color3.new(1, 1, 1)
		b.Font = rbx.Enum.Font.FredokaOne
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

	local spice = label("Spice", slots.duneBar)
	local function refresh()
		spice.Text = string.format(text.spice, rules.abbreviate(deps.balance()))
	end
	deps.onBalance(refresh)
	refresh()
	local notice = label("Notice", slots.duneNotice)
	notice.Visible = false
	local shown = 0
	local function say(line: string)
		notice.Text, notice.Visible, shown = line, true, 0
	end
	-- The Mega-Wurm banner: its countdown from the shared clock, HP and outcome from WurmSync.
	local boss, wurm: any = label("Boss", slots.duneBoss), { phase = "idle", hp = 0, max = 0 }
	local function banner()
		local phase, left = rules.wurm(deps.event, deps.now())
		local m, s = left // 60, math.floor(left % 60)
		boss.Text = if phase == "erupt" and wurm.phase == "defeated"
			then text.beaten
			elseif phase == "erupt" then string.format(text.erupt, wurm.hp, wurm.max, m, s)
			elseif phase == "rumble" then string.format(text.rumble, m, s)
			else string.format(text.idle, m, s)
	end
	deps.remotes:WaitForChild("WurmSync").OnClientEvent:Connect(function(state: any)
		wurm = state
		banner()
	end)
	banner()
	-- The notice line breathes for ~4 s; init.client ticks this once a second.
	local function tick()
		shown += 1
		notice.Visible = notice.Visible and shown < 4
		banner()
	end

	local train = pill("Train", slots.duneTrain, "#e8590c")
	train.Text = text.train
	local function trainNow()
		deps.remotes:WaitForChild("DuneTrain"):FireServer()
	end
	deps.bind(train, trainNow)
	deps.keys("DuneTrain", text.train, rbx.Enum.KeyCode.T, rbx.Enum.KeyCode.ButtonR2, trainNow)
	local back = pill("Back", slots.duneBack, "#5c6770")
	back.Text = text.backShort -- a small corner button (#1164); its action keeps the long name
	local function goBack()
		deps.remotes:WaitForChild("DuneBack"):FireServer()
	end
	deps.bind(back, goBack)
	deps.keys("DuneBack", text.back, rbx.Enum.KeyCode.B, rbx.Enum.KeyCode.ButtonSelect, goBack)
	-- DuneSync: what the server just paid ("thermal"/"chest", amount) on the notice line.
	deps.remotes:WaitForChild("DuneSync").OnClientEvent:Connect(function(kind: string, amount: any)
		local line = text[kind]
		if type(line) == "string" then
			say(string.format(line, amount))
		end
	end)
	local function beaten(): boolean
		return wurm.phase == "defeated"
	end
	return {
		gui = gui,
		into = deps.into,
		say = say,
		tick = tick,
		pill = pill,
		label = label,
		beaten = beaten,
	}
end

return DuneHud
