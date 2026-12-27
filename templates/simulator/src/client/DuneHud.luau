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
	rbx: any, -- Instance/UDim/UDim2/Vector2/Color3/Enum/Font
	remotes: any, -- the Remotes folder (or a fake with WaitForChild)
	into: any, -- the PlayerGui (or a spec container)
	balance: () -> number, -- the player's Spice, from leaderstats
	event: any, -- the dune event: the Wurm's shared clock
	theme: any, -- shared/Theme: the #1132 paper-craft tokens, fonts and sizes
	phone: boolean?, -- Device smallScreen: Theme's phone text sizes
	hit: ((lost: number) -> ())?, -- the Wurm lost HP: ring burst, "-1", flinch and shake
	surfaced: (() -> ())?, -- the Wurm's first surfacing: point at the nearest thermal
	roar: (() -> ())?, -- every surfacing: its ElevenLabs bellow (silent until uploaded)
	motion: any?, -- client/ui/Motion in play: press feedback (specs leave it out)
	kite: ((name: string, label: string) -> (any, any))?, -- PaperUi.kiteButton in play: wrap, button
	now: () -> number, -- workspace:GetServerTimeNow()
	onBalance: (fn: () -> ()) -> (),
	bind: (button: any, fn: () -> ()) -> (), -- Activated in play, captured in specs
	fit: (node: any, slot: any, i: number?) -> (), -- Fit.apply in play
	-- device/Actions in play: keyboard and gamepad inputs for an action (its pill is the touch one)
	keys: (name: string, title: string, keyboard: any, gamepad: any, fn: () -> ()) -> (),
	-- #1194: puts an Icons medallion in a pill or chip, or level inside a paper kite (wrap, kite)
	wear: ((node: any, icon: string, wrap: any?, kite: any?) -> ())?,
}

function DuneHud.start(deps: Deps): any
	local rbx, rules, slots = deps.rbx, deps.rules, deps.slots
	local Vector2, UDim2 = rbx.Vector2, rbx.UDim2 -- the device checks read these names literally
	local text = rules.DUNE_TEXT
	local gui = rbx.Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn = "DuneUI", false
	gui.ScreenInsets = rbx.Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = deps.into

	-- A paper chip (#1164): the hub's outlined counter, a rounded pill on a Theme token surface
	-- with an ink outline and fixed-size text in a Theme role (no TextScaled). Returns the chip;
	-- its words are the child `Text`.
	local tokens, theme = deps.theme.base, deps.theme
	local function chip(name: string, at: any, surface: string, role: string): any
		local c = rbx.Instance.new("Frame")
		c.Name, c.BackgroundColor3 = name, rbx.Color3.fromHex(tokens[surface])
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(1, 0), c
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness = rbx.Color3.fromHex(tokens.ink), theme.stroke.regular
		edge.ApplyStrokeMode, edge.Parent = rbx.Enum.ApplyStrokeMode.Border, c
		local l = rbx.Instance.new("TextLabel")
		l.Name, l.BackgroundTransparency, l.ZIndex = "Text", 1, 2 -- over a Fill bar
		l.Size, l.TextWrapped = UDim2.fromScale(1, 1), true
		l.FontFace, l.TextSize = theme.font(role, rbx.Font, rbx.Enum), theme.size(role, deps.phone)
		l.TextColor3 = rbx.Color3.fromHex(theme.textOn(tokens, surface))
		l.Parent = c
		deps.fit(c, at)
		c.Parent = gui
		return c
	end
	-- A button in the same tokens: a rounded pill on a token surface with an ink outline, fixed
	-- label text and a 44 pt floor; Motion presses it (none under reduced motion).
	local function pill(name: string, at: any, surface: string, i: number?, icon: string?): any
		local b = rbx.Instance.new("TextButton")
		b.Name, b.AutoButtonColor = name, false
		b.BackgroundColor3 = rbx.Color3.fromHex(tokens[surface])
		b.TextColor3 = rbx.Color3.fromHex(theme.textOn(tokens, surface))
		b.FontFace, b.TextSize =
			theme.font("label", rbx.Font, rbx.Enum), theme.size("label", deps.phone)
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(1, 0), b
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness = rbx.Color3.fromHex(tokens.ink), theme.stroke.regular
		edge.ApplyStrokeMode, edge.Parent = rbx.Enum.ApplyStrokeMode.Border, b
		local floor = rbx.Instance.new("UISizeConstraint")
		floor.MinSize = Vector2.new(44, 44)
		floor.Parent = b
		deps.fit(b, at, i)
		if icon and deps.wear then
			deps.wear(b, icon)
		end
		b.Parent = gui
		if deps.motion then
			deps.motion.press(b)
		end
		return b
	end
	-- A menu button (Shop, Quests): the hub's paper kite with its label under it when the client
	-- passes PaperUi's (`kite`), else a kraft pill. Returns the TextButton, bound to `fn`.
	local function menu(name: string, at: any, label: string, fn: () -> (), icon: string?): any
		local b
		if deps.kite then
			local wrap
			wrap, b = deps.kite(name, label)
			wrap.Name, b.Name = name, "Button"
			deps.fit(wrap, at)
			if icon and deps.wear then
				deps.wear(b, icon, wrap, wrap:FindFirstChild("Kite"))
			end
			wrap.Parent = gui
		else
			b = pill(name, at, "kraft", nil, icon)
			b.Text = label
		end
		deps.bind(b, fn)
		return b
	end

	local spice = chip("Spice", slots.duneBar, "accent", "number")
	if deps.wear then
		deps.wear(spice, "spice")
	end
	local function refresh()
		spice.Text.Text = string.format(text.spice, rules.abbreviate(deps.balance()))
	end
	deps.onBalance(refresh)
	refresh()
	local notice = chip("Notice", slots.duneNotice, "paper", "body")
	notice.Visible = false
	local shown, hold = 0, 4
	local function say(line: string, seconds: number?)
		notice.Text.Text, notice.Visible, shown, hold = line, true, 0, seconds or 4
	end
	local told = false -- the how-to callout, once a session, the first time it surfaces
	-- The clock's phase at boot: a join mid-eruption doesn't get the roar, only the next
	-- surfacing does.
	local lastPhase = (rules.wurm(deps.event, deps.now()))
	-- The Mega-Wurm banner: its countdown from the shared clock, HP and outcome from WurmSync.
	-- A dark timer chip that becomes the HP bar while the Wurm is up: its Fill is the HP left.
	local boss, wurm: any =
		chip("Boss", slots.duneBoss, "ink", "label"), { phase = "idle", hp = 0, max = 0 }
	local fill = rbx.Instance.new("Frame")
	fill.Name, fill.BackgroundColor3 = "Fill", rbx.Color3.fromHex(tokens.close)
	local round = rbx.Instance.new("UICorner")
	round.CornerRadius, round.Parent = rbx.UDim.new(1, 0), fill
	fill.Parent = boss
	local function banner()
		local phase, left = rules.wurm(deps.event, deps.now())
		if phase ~= lastPhase then -- the shared clock turns: an eruption starts with a roar
			lastPhase = phase
			if phase == "erupt" and deps.roar then
				deps.roar()
			end
		end
		local m, s = left // 60, math.floor(left % 60)
		local up = phase == "erupt" and wurm.phase ~= "defeated" and (wurm.max or 0) > 0
		if up and not told then
			told = true
			say(text.wurmHow, 10)
			if deps.surfaced then
				deps.surfaced()
			end
		end
		fill.Visible = up
		fill.Size = UDim2.fromScale(if up then math.clamp(wurm.hp / wurm.max, 0, 1) else 0, 1)
		boss.Text.Text = if phase == "erupt" and wurm.phase == "defeated"
			then text.beaten
			elseif phase == "erupt" then string.format(text.erupt, wurm.hp, wurm.max, m, s)
			elseif phase == "rumble" then string.format(text.rumble, m, s)
			else string.format(text.idle, m, s)
	end
	deps.remotes:WaitForChild("WurmSync").OnClientEvent:Connect(function(state: any)
		local lost = if state.phase == "erupt" and wurm.phase == "erupt"
			then (wurm.hp or 0) - (state.hp or 0)
			else 0
		wurm = state
		banner()
		if lost > 0 then -- a ring pass landed: the chip pulses, the client bursts and pops it
			if deps.motion then
				deps.motion.scale(boss, "pulse")
			end
			if deps.hit then
				deps.hit(lost)
			end
		end
	end)
	banner()
	local armed, back: any = 0, nil -- Back's confirm: seconds left to tap it again
	-- The notice line breathes for ~4 s; init.client ticks this once a second.
	local function tick()
		shown += 1
		notice.Visible = notice.Visible and shown < hold
		armed = math.max(armed - 1, 0)
		if armed == 0 and back then
			back.Text = text.backShort
		end
		banner()
	end

	local train = pill("Train", slots.duneTrain, "accent", nil, "train")
	train.Text = text.train
	local function trainNow()
		deps.remotes:WaitForChild("DuneTrain"):FireServer()
	end
	deps.bind(train, trainNow)
	deps.keys("DuneTrain", text.train, rbx.Enum.KeyCode.T, rbx.Enum.KeyCode.ButtonR2, trainNow)
	-- Back: a small secondary corner button (#1164) that asks once before the hop; its
	-- keyboard and gamepad action keeps the long name.
	back = pill("Back", slots.duneBack, "skyDeep", nil, "back")
	back.Text = text.backShort
	local function goBack()
		if armed == 0 then
			armed, back.Text = 3, text.backSure
			return
		end
		armed, back.Text = 0, text.backShort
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
		chip = chip,
		into = deps.into,
		say = say,
		tick = tick,
		pill = pill,
		menu = menu,
		beaten = beaten,
	}
end

return DuneHud
