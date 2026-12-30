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
	fight: any?, -- shared/WurmFight: rings combo, plate window and team grade (#1861 W2)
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
	spice.Text.TextXAlignment = rbx.Enum.TextXAlignment.Left -- #1164: the count starts the bar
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
	-- W2: the fight read-outs that hang off the boss chip — the rings combo row under it,
	-- the PLATE OPEN banner under that (premium gold, draining), and the ×PLATE tag inside.
	local fight = deps.fight
	local ringRow, ringText, ringPips, plateBanner, plateFill, plateTag, grade, gradeFill, endCard
	if fight then
		local function frame(name: string, at: number, w: number, h: number, parent: any): any
			local f = rbx.Instance.new("Frame")
			f.Name, f.AnchorPoint, f.BackgroundTransparency = name, Vector2.new(0.5, 0), 1
			f.Position = UDim2.new(0.5, 0, at, 4) -- device-check: ignore (hangs off the boss chip)
			f.Size = UDim2.fromScale(w, h)
			f.Visible, f.Parent = false, parent
			return f
		end
		grade = frame("Grade", 1.05, 0.9, 0.16, boss) -- the thin team damage-free bar
		grade.BackgroundTransparency, grade.BackgroundColor3 = 0.7, rbx.Color3.fromHex(tokens.ink)
		rbx.Instance.new("UICorner").Parent = grade
		grade.UICorner.CornerRadius = rbx.UDim.new(0.5, 0)
		gradeFill = rbx.Instance.new("Frame")
		gradeFill.Name, gradeFill.BackgroundColor3 = "Fill", rbx.Color3.fromHex(tokens.sky)
		gradeFill.Size, gradeFill.Parent = UDim2.fromScale(1, 1), grade
		rbx.Instance.new("UICorner").Parent = gradeFill
		gradeFill.UICorner.CornerRadius = rbx.UDim.new(0.5, 0)
		for i, at in fight.STARS do -- the star thresholds the bar is graded against
			local n = rbx.Instance.new("Frame")
			n.Name, n.AnchorPoint = "Notch" .. i, Vector2.new(0.5, 0)
			n.Position = UDim2.fromScale(at, 0) -- device-check: ignore (a notch inside the bar)
			n.Size = UDim2.new(0, 2, 1, 0) -- device-check: ignore (a 2px hairline)
			n.BackgroundColor3, n.BorderSizePixel = rbx.Color3.fromHex(tokens.ink), 0
			n.Parent = grade
		end
		ringRow = frame("Rings", 1.35, 0.9, 0.9, boss)
		local lt = rbx.Instance.new("TextLabel")
		lt.Name, lt.BackgroundTransparency = "Text", 1
		lt.Position, lt.Size = UDim2.fromScale(0, 0), UDim2.fromScale(0.6, 1) -- device-check: ignore (inside the row)
		lt.FontFace, lt.TextSize =
			theme.font("label", rbx.Font, rbx.Enum), theme.size("label", deps.phone)
		lt.TextColor3, lt.Parent = rbx.Color3.fromHex(theme.textOn(tokens, "ink")), ringRow
		ringText = lt
		ringPips = {}
		local tones = { "accent", "skyDeep", "premium" } -- a token tone per ring
		for i = 1, fight.STAGGER_RINGS do
			local pip = rbx.Instance.new("Frame")
			pip.Name, pip.BackgroundColor3 =
				`Pip{i}`, rbx.Color3.fromHex(tokens[tones[(i - 1) % 3 + 1]])
			pip.AnchorPoint, pip.BackgroundTransparency = Vector2.new(1, 0.5), 0.7
			pip.Position = UDim2.new(1 - (i - 1) * 0.14, 0, 0.5, 0) -- device-check: ignore (inside the row)
			pip.Size = UDim2.new(0, 12, 0, 12) -- device-check: ignore (12 px combo pips)
			rbx.Instance.new("UICorner").Parent = pip
			pip.UICorner.CornerRadius = rbx.UDim.new(0.5, 0)
			pip.Parent = ringRow
			ringPips[i] = pip
		end
		plateBanner = frame("Plate", 2.45, 1, 1.1, boss)
		plateBanner.BackgroundTransparency, plateBanner.BackgroundColor3 =
			0, rbx.Color3.fromHex(tokens.premium)
		rbx.Instance.new("UICorner").Parent = plateBanner
		plateBanner.UICorner.CornerRadius = rbx.UDim.new(0.4, 0)
		plateFill = rbx.Instance.new("Frame")
		plateFill.Name, plateFill.Size = "Drain", UDim2.fromScale(1, 1)
		plateFill.BackgroundColor3, plateFill.BackgroundTransparency =
			rbx.Color3.fromHex(tokens.accent), 0.7
		plateFill.Parent = plateBanner
		local pt = rbx.Instance.new("TextLabel")
		pt.Name, pt.BackgroundTransparency, pt.ZIndex = "Text", 1, 2
		pt.Size = UDim2.fromScale(1, 1)
		pt.FontFace, pt.TextSize =
			theme.font("heading", rbx.Font, rbx.Enum), theme.size("heading", deps.phone)
		pt.TextColor3, pt.Parent = rbx.Color3.fromHex(theme.textOn(tokens, "premium")), plateBanner
		plateTag = rbx.Instance.new("TextLabel")
		plateTag.Name, plateTag.AnchorPoint, plateTag.BackgroundTransparency =
			"PlateHit", Vector2.new(1, 0.5), 1
		plateTag.Position = UDim2.fromScale(0.96, 0.5) -- device-check: ignore (inside the boss chip)
		plateTag.Size = UDim2.fromScale(0.14, 0.9)
		plateTag.FontFace, plateTag.TextSize =
			theme.font("number", rbx.Font, rbx.Enum), theme.size("number", deps.phone)
		plateTag.TextColor3 = rbx.Color3.fromHex(tokens.premium)
		plateTag.Text = string.format(text.plateHit, fight.PLATE)
		plateTag.Visible, plateTag.Parent = false, boss
		-- The end card: the team's stars plus its knock count, under the chip on defeat.
		endCard = frame("End", 1, 1, 2.4, boss)
		endCard.BackgroundTransparency, endCard.BackgroundColor3 =
			0, rbx.Color3.fromHex(tokens.paper)
		rbx.Instance.new("UICorner").Parent = endCard
		endCard.UICorner.CornerRadius = rbx.UDim.new(0.4, 0)
		local edge = rbx.Instance.new("UIStroke")
		edge.Color, edge.Thickness, edge.Parent =
			rbx.Color3.fromHex(tokens.ink), theme.stroke.regular, endCard
		local knocks = rbx.Instance.new("TextLabel")
		for i = 1, 3 do
			local star = rbx.Instance.new("TextLabel")
			star.Name, star.BackgroundTransparency = "Star" .. i, 1
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position = UDim2.fromScale(0.35 + (i - 1) * 0.15, 0.32) -- device-check: ignore (inside the card)
			star.Size = UDim2.fromScale(0.14, 0.45)
			star.FontFace, star.TextSize =
				theme.font("heading", rbx.Font, rbx.Enum), theme.size("heading", deps.phone)
			star.TextColor3, star.Text = rbx.Color3.fromHex(tokens.premium), text.star
			star.Parent = endCard
		end
		knocks.Name, knocks.BackgroundTransparency = "Text", 1
		knocks.Position, knocks.Size = UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.32) -- device-check: ignore (inside the card)
		knocks.FontFace, knocks.TextSize =
			theme.font("body", rbx.Font, rbx.Enum), theme.size("body", deps.phone)
		knocks.TextColor3, knocks.Parent =
			rbx.Color3.fromHex(theme.textOn(tokens, "paper")), endCard
	end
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
		if fight then -- the rings combo, the plate banner and the ×PLATE tag
			local now, seen, n = deps.now(), {}, 0
			for _, h in wurm.rings or {} do
				if now - h.at <= fight.STAGGER_WINDOW and h.at <= now and not seen[h.ring] then
					seen[h.ring], n = true, n + 1
				end
			end
			ringRow.Visible = up
			ringText.Text = string.format(text.rings, n, fight.STAGGER_RINGS)
			for i, pip in ringPips do
				pip.BackgroundTransparency = if seen[i] then 0 else 0.7
			end
			local plateUntil = fight.stagger(wurm.rings or {}, now)
			local plating = plateUntil ~= nil and plateUntil > now
			plateBanner.Visible, plateTag.Visible = plating, plating
			if plating then
				plateBanner.Text.Text = string.format(text.plate, math.ceil(plateUntil - now))
				local frac = math.clamp((plateUntil - now) / fight.STAGGER_FOR, 0, 1)
				plateFill.Size = UDim2.fromScale(frac, 1)
			end
			local players, knocks = math.max(wurm.players or 1, 1), wurm.knocks or 0
			grade.Visible = up
			gradeFill.Size = UDim2.fromScale(fight.bar(knocks, players), 1)
			local beaten = wurm.phase == "defeated" -- the end card grades the finished fight
			endCard.Visible = beaten
			if beaten then
				local won = fight.stars(true, knocks, players)
				for i = 1, 3 do
					endCard["Star" .. i].TextTransparency = if i <= won then 0 else 0.75
				end
				endCard.Text.Text = string.format(text.teamKnocks, knocks)
			end
		end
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
	-- Hooks "nudge" (#1756): a hop home that never lands says so on the same notice line.
	deps.remotes
		:WaitForChild("Hooks").OnClientEvent
		:Connect(function(kind: string, secs: any, line: any)
			if kind == "nudge" and type(line) == "string" then
				say(line, secs)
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
