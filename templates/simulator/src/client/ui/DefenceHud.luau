--!strict
-- The Critter Defence edge HUD (#1611): while a run is joined, two paper chips at the
-- screen's edges replace the old centre strip — the Anchor's lives and the player's run
-- Breeze top-left under the balances, the wave number and the GO early call top-right
-- beside the notice line (a front overlay; during a run the transient notice sits under
-- it). DefenceSync drives it through `hud.render(state)`; every number is the server's.
-- Hidden until the session joins, dropped the frame after it lets go.
local ComboRing = require("./ComboRing")

local DefenceHud = {}

-- The wave banner (#2034): seconds "Wave N" holds top-centre as a wave starts.
DefenceHud.BANNER_HOLD = 2.5

-- The banner's line and boss flag for `state`: "Wave N" as a wave starts marching,
-- "Wave N · BOSS" on boss waves; nil outside the wave phase.
function DefenceHud.banner(
	state: any,
	isBoss: ((number) -> boolean)?,
	text: any
): (string?, boolean)
	if state == nil or state.phase ~= "wave" or (state.wave or 0) < 1 then
		return nil, false
	end
	local boss = isBoss ~= nil and isBoss(state.wave)
	return string.format(if boss then text.bossWave else text.wave, state.wave), boss
end

-- Whether a banner shown at `shownAt` is still up at `now`.
function DefenceHud.bannerVisible(shownAt: number, now: number): boolean
	return now >= shownAt and now - shownAt < DefenceHud.BANNER_HOLD
end

function DefenceHud.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function round(gui: any, r: number, edge: number?): any -- corners, and an ink edge
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end
	local function label(props: { [string]: any }, parent: any, role: string?): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font(role or "body", rbx.Font, rbx.Enum), Theme.size(role or "body", d.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return new("TextLabel", props, parent)
	end
	-- A paper card on a kraft sheet peeking 4 px under it, as every paper surface.
	local function card(parent: any, name: string, slot: any): (any, any)
		local root =
			new("Frame", { Name = name, BackgroundTransparency = 1, Visible = false }, parent)
		d.Fit.apply(root, slot)
		local sheet
		for i, tone in { "kraft", "paper" } do
			sheet = new("Frame", {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
				BackgroundColor3 = hex(tokens[tone]),
			}, root)
			round(sheet, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
		end
		return root, sheet
	end

	-- The stat chips ride the Roblox top bar's strip (TopbarSafeInsets, 16 px right of
	-- its buttons) instead of a stretched pill over the board: a heart with the Anchor's
	-- shared lives and the Breeze art with the run bank — chunky icons, big numbers
	-- (#1893). Sizes are Offset px; a UIScale carries the tablet bump, re-read on render.
	local stats = new("Frame", {
		Name = "DefenceStats",
		Visible = false,
		Size = UDim2.fromOffset(226, 34), -- device-check: ignore (the strip row, px per the layout standard)
		Position = UDim2.fromOffset(16, 12), -- device-check: ignore (16 px right of Roblox's buttons)
		BackgroundTransparency = 1,
	}, d.topbar)
	local statsScale = new("UIScale", { Name = "Scale", Scale = 1 }, stats)
	local function statChip(name: string, x: number, art: any): (any, any)
		local chip = new("Frame", {
			Name = name,
			Size = UDim2.fromOffset(108, 34), -- device-check: ignore (a strip chip, px per the standard)
			Position = UDim2.fromOffset(x, 0), -- device-check: ignore (a strip chip)
			BackgroundColor3 = hex(tokens.paper),
		}, stats)
		round(chip, Theme.radius.small, Theme.stroke.regular)
		local icon = d.statIcon(art)
		icon.Size = UDim2.fromOffset(22, 22) -- device-check: ignore (px in the strip chip)
		icon.Position = UDim2.fromOffset(7, 6) -- device-check: ignore (px in the strip chip)
		icon.Parent = chip
		local count = label({
			Name = "Count",
			Size = UDim2.fromOffset(72, 34), -- device-check: ignore (the count in the chip)
			Position = UDim2.fromOffset(34, 0), -- device-check: ignore (the count in the chip)
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
		}, chip, "number")
		return chip, count
	end
	local _, livesNum = statChip("Lives", 0, d.art.heart)
	local _, breezeNum = statChip("Breeze", 114, d.art.breeze)

	-- Top-right: the wave on an ink chip over the early-call bonus (or the held/lost line
	-- when done). GO is the accent disc beside the pace chips in the cluster's second
	-- row — the build clock drains as the ring around it, never digits in the button
	-- ("GO! 15" overflowed the card's chip row on every capture, #1893).
	local wave, waveCard = card(d.layer, "DefenceWave", d.slots.wave)
	local chip = new("Frame", {
		Name = "Chip",
		Size = UDim2.fromScale(0.92, 0.56),
		Position = UDim2.fromScale(0.04, 0.06), -- device-check: ignore (the chip inside the card)
		BackgroundColor3 = hex(tokens.ink),
	}, waveCard)
	round(chip, Theme.radius.small)
	local waveText = new("TextLabel", {
		Name = "Wave",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font(if d.phone then "number" else "heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size(if d.phone then "number" else "heading", d.phone),
		TextColor3 = hex(tokens.chalk),
	}, chip)
	local go = new("TextButton", {
		Name = "Go",
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("number", rbx.Font, rbx.Enum),
		TextSize = Theme.size("number", d.phone),
		TextColor3 = hex(tokens.ink),
		Text = d.text.go, -- just "GO!": the ring carries the countdown
		Visible = false,
	}, d.layer)
	d.Fit.apply(go, d.slots.go)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, go) -- the slot's box becomes a disc
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44), MaxSize = Vector2.new(76, 76) }, go)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, go)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, go)
	d.tap(go, d.send) -- Activated (touch, click, pad)
	local goRing = ComboRing.new(
		{ rbx = rbx, tweens = d.tweens },
		{ parent = go, theme = Theme, rules = d.rules }
	)
	local early = label({
		Name = "Early",
		Size = UDim2.fromScale(0.92, 0.32),
		Position = UDim2.fromScale(0.04, 0.64), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, waveCard)

	-- Under the wave card: the next wave's drone chips while the build clock runs (#1813).
	-- One chip per spawn run — the type's mini icon plus "×N" — a sky wing on flying
	-- types (ground towers miss them), a BOSS tab in the accent ahead of the boss chip
	-- on boss waves, and a "+N" tail once a wave sends more kinds than four cells hold.
	-- Everything is measured in px and placed explicitly: a nested auto-size chain read
	-- the 150 px row into a 112 px card and let cells spill (round-3 capture), so the
	-- card's width is computed when the chips rebuild and anchored under the wave card.
	local nextRoot = new("Frame", {
		Name = "DefenceNext",
		BackgroundTransparency = 1,
		Visible = false,
	}, d.layer)
	d.Fit.apply(nextRoot, d.slots.next)
	local restPos = nextRoot.Position -- Fit's slot box, the slide-in's landing spot
	local nextCard = new("Frame", {
		Name = "Card",
		Size = UDim2.new(0, 0, 1, 0), -- the rebuild sets its width to the chips' extent
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0), -- device-check: ignore (the card hugs the slot's right edge)
		BackgroundColor3 = hex(tokens.paper),
		ClipsDescendants = true, -- clips the foot to the card's round corners
	}, nextRoot)
	round(nextCard, Theme.radius.large, Theme.stroke.regular)
	-- The kraft peek: a strip of the sheet tone across the card's full width —
	-- the theme's kraft is violet on purpose (#1616's no-grey/cream round).
	local foot = new("Frame", {
		Name = "Foot",
		Size = UDim2.new(1, 0, 0, 4),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0), -- device-check: ignore (the kraft peek under the card's face)
		BackgroundColor3 = hex(tokens.kraft),
	}, nextCard)
	local iconPx = 16
	local countW = 34 -- "×30" at the number role
	local chipW = iconPx + 4 + countW
	local function droneChip(x: number, order: number, run: { any }): any -- icon + "×N" of a run
		local cell = new("Frame", {
			Name = `Chip{order}`,
			Size = UDim2.new(0, chipW, 1, -10), -- 3 px down, ending 3 px above the foot
			Position = UDim2.new(0, x, 0, 3), -- device-check: ignore (the chip's slot in the row)
			BackgroundTransparency = 1,
		}, nextCard)
		local icon = new("Frame", {
			Name = "Icon",
			Size = UDim2.fromOffset(iconPx, iconPx), -- device-check: ignore (the icon's px, iconPx per layout)
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0), -- device-check: ignore (the icon centred in its chip)
			BackgroundColor3 = hex(tokens.kraft),
		}, cell)
		round(icon, Theme.radius.small, Theme.stroke.regular)
		local art = d.icon and d.icon(run[1])
		if art then
			art.Size, art.Parent = UDim2.fromScale(1, 1), icon
			new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, art)
		end
		-- The wing mark: a small sky glint off the icon's top edge on flying types.
		new("Frame", {
			Name = "Wing",
			Visible = d.enemies ~= nil
				and d.enemies[run[1]] ~= nil
				and d.enemies[run[1]].flying == true,
			Size = UDim2.fromScale(0.55, 0.26),
			Position = UDim2.fromScale(0.4, -0.02), -- device-check: ignore (the wing's tip)
			Rotation = -32,
			BackgroundColor3 = hex(tokens.sky),
		}, icon)
		local count = label({
			Name = "Count",
			Size = UDim2.new(0, countW, 1, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, iconPx + 4, 0.5, 0), -- device-check: ignore (the count after its icon)
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			Text = string.format(d.text.times, run[2]),
		}, cell)
		count.FontFace = Theme.font("number", rbx.Font, rbx.Enum)
		count.TextSize = Theme.size("number", d.phone)
		return cell
	end
	local function bossTab(x: number): any -- the accent tab a boss preview opens with
		local tab = new("Frame", {
			Name = "BossTab",
			Size = UDim2.new(0, 56, 1, -10), -- "BOSS" at the number role
			Position = UDim2.new(0, x, 0, 3), -- device-check: ignore (the tab's slot in the row)
			BackgroundColor3 = hex(tokens.accent),
		}, nextCard)
		round(tab, Theme.radius.small, Theme.stroke.regular)
		local tabText = label({
			Name = "Tab",
			Size = UDim2.fromScale(1, 1),
			TextColor3 = hex(tokens.ink),
			Text = d.text.boss,
		}, tab)
		tabText.FontFace = Theme.font("heading", rbx.Font, rbx.Enum)
		tabText.TextSize = Theme.size("number", d.phone)
		return tab
	end
	local function moreCell(
		x: number,
		order: number,
		n: number
	): any -- the "+N" tail past four kinds
		local tail = label({
			Name = `More{order}`,
			Size = UDim2.new(0, 30, 1, -10), -- "+12" at the number role
			Position = UDim2.new(0, x, 0, 3), -- device-check: ignore (the tail's slot in the row)
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			Text = string.format(d.text.more, n),
		}, nextCard)
		tail.FontFace = Theme.font("number", rbx.Font, rbx.Enum)
		tail.TextSize = Theme.size("number", d.phone)
		return tail
	end

	-- The pace row: a free 2x toggle, and a skip vote once the run is co-op. Each chip
	-- shows only while its remote exists (a server lane lands them).
	local pace, paceCard = card(d.layer, "DefencePace", d.slots.pace)
	local speed = new("TextButton", {
		Name = "Speed",
		Size = UDim2.fromScale(0.44, 0.8),
		Position = UDim2.fromScale(0.04, 0.1), -- device-check: ignore (a chip inside the row)
		BackgroundColor3 = hex(tokens.ink),
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(tokens.chalk),
	}, paceCard)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, speed)
	round(speed, Theme.radius.small)
	local vote = new("TextButton", {
		Name = "Vote",
		Size = UDim2.fromScale(0.44, 0.8),
		Position = UDim2.fromScale(0.52, 0.1), -- device-check: ignore (a chip inside the row)
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(tokens.ink),
		Text = d.text.vote,
	}, paceCard)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, vote)
	round(vote, Theme.radius.small, Theme.stroke.regular)
	if d.speed then
		d.tap(speed, d.speed)
	end
	if d.skip then
		d.tap(vote, d.skip)
	end

	-- Top-centre on boss waves: the walkers' pooled health on an ink chip.
	local boss, bossCard = card(d.layer, "DefenceBoss", d.slots.boss)
	local bossName = label({
		Name = "Name",
		Size = UDim2.fromScale(0.46, 0.8),
		Position = UDim2.fromScale(0.04, 0.1), -- device-check: ignore (a row inside the bar)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(tokens.ink),
	}, bossCard)
	local bossTrack = new("Frame", {
		Name = "Track",
		Size = UDim2.fromScale(0.46, 0.5),
		Position = UDim2.fromScale(0.51, 0.25), -- device-check: ignore (the bar's track)
		BackgroundColor3 = hex(tokens.kraft),
	}, bossCard)
	round(bossTrack, Theme.radius.small)
	local bossFill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex(tokens.accent),
	}, bossTrack)
	round(bossFill, Theme.radius.small)

	-- Top-centre for a beat as each wave starts (#2034): "Wave N" on an ink card, or
	-- "Wave N · BOSS" on the accent — above the boss bar, clear of the wave card.
	local clock = d.clock or os.clock
	local banner, bannerCard = card(d.layer, "DefenceBanner", d.slots.banner)
	local bannerText = label({
		Name = "Text",
		Size = UDim2.fromScale(0.92, 0.8),
		Position = UDim2.fromScale(0.04, 0.1), -- device-check: ignore (the line inside the card)
	}, bannerCard, "heading")
	local announced, shownAt = 0, -math.huge

	-- The preview's per-break bookkeeping: which wave's chips are laid out (syncs repeat
	-- per break, so rebuild only when the wave flips), whether the slide-in already ran,
	-- and the current wave's boss flag for the one shake.
	local builtFor, wasBreak, bossNow = "", false, false

	local api = {}
	-- The tutorial overlay's arrow points at these by name (DefenceTutor's aim table).
	api.aim = { go = go, wave = wave }
	function api.render(state: any)
		-- Only a player in the run sees its chips: DefenceSync reaches everyone, and a run
		-- someone else started showed "Wave 1 · Lives 20" across every hub player's screen.
		local on = state ~= nil and d.joined()
		stats.Visible, wave.Visible = on, on
		nextRoot.Visible, pace.Visible, boss.Visible, banner.Visible = false, false, false, false
		if not on then
			wasBreak = false -- the next break slides the preview in again
			announced, shownAt = 0, -math.huge -- a rejoin never replays the last banner
			return
		end
		statsScale.Scale = if d.scale then math.max(1, d.scale()) else 1 -- the tablet bump
		livesNum.Text = tostring(state.lives)
		local banked = state.breeze and state.breeze[d.me] or 0
		breezeNum.Text = d.fmt(math.floor(banked))
		waveText.Text = string.format(
			d.text.wave,
			if state.phase == "build" then state.cleared + 1 else state.wave
		)
		local line, bossWave = DefenceHud.banner(state, d.isBoss, d.text)
		if line and state.wave ~= announced then -- syncs repeat: announce each wave once
			announced, shownAt = state.wave, clock()
			bannerText.Text = line
			bannerCard.BackgroundColor3 = hex(if bossWave then tokens.accent else tokens.ink)
			bannerText.TextColor3 = hex(if bossWave then tokens.ink else tokens.chalk)
			if d.after then -- drop it once the hold runs out, even with no sync between
				local at = shownAt
				d.after(DefenceHud.BANNER_HOLD, function()
					if at == shownAt then -- a later wave or a leave owns the banner now
						banner.Visible = DefenceHud.bannerVisible(at, clock())
					end
				end)
			end
		end
		banner.Visible = DefenceHud.bannerVisible(shownAt, clock())
		if state.phase == "done" then
			go.Visible = false
			early.Text = if state.lives > 0 then d.text.done else d.text.lost
		else
			early.Text = if state.phase == "build" then string.format(d.text.early, d.bonus) else ""
			go.Visible = state.phase == "build"
			goRing.fill(math.clamp((state.left or 0) / d.buildFor, 0, 1))
		end
		-- The preview rows the wave being built: a chip per run off the shared table —
		-- the tutorial's scripted waves while a guided run is on (state.step set,
		-- Defence.TUTORIAL.waves), Defence.spawnList on a normal run.
		if state.phase == "build" and (state.left or 0) > 0 and d.preview then
			local nextWave = state.wave + 1
			local runs = if state.step ~= nil and d.tutorial
				then d.tutorial[nextWave] or {}
				else d.preview(nextWave)
			local key = `{state.step or ""}{nextWave}` -- a guided wave differs from a normal one
			if #runs > 0 and builtFor ~= key then
				builtFor = key
				for _, child in nextCard:GetChildren() do -- drop last break's chips, keep the foot
					if child:IsA("GuiObject") and child ~= foot then
						child:Destroy()
					end
				end
				bossNow = d.isBoss ~= nil and d.isBoss(nextWave)
				-- A boss wave opens on the accent tab, its own chip ahead of the rest.
				local ordered = {}
				for _, run in runs do
					local bossRun = bossNow
						and d.enemies ~= nil
						and (d.enemies[run[1]] or {}).boss == true
					table.insert(ordered, if bossRun then 1 else #ordered + 1, run)
				end
				local order, room = 1, bossNow and 3 or 4 -- the tab spends one cell of four
				local x = 5 -- the row's left pad; each cell claims its slot plus a 4 px gap
				if bossNow then
					bossTab(x)
					order += 1
					x += 56 + 4
				end
				local shown = math.min(#ordered, room)
				if #ordered > room then -- the "+N" tail takes the last cell
					shown = room - 1
				end
				for i = 1, shown do
					droneChip(x, order, ordered[i])
					order += 1
					x += chipW + 4
				end
				if shown < #ordered then
					moreCell(x, order, #ordered - shown)
					x += 30 + 4
				end
				-- The card hugs the row: its width is exactly the cells' extent plus the
				-- right pad (x already holds the trailing gap, so +1 lands the 5 px pad).
				nextCard.Size = UDim2.new(0, x + 1, 1, 0)
			end
			if #runs > 0 then
				nextRoot.Visible = true
				if not wasBreak then -- slide in once per break; a boss preview shakes once
					wasBreak = true
					if d.motion then
						nextRoot.Position = restPos + UDim2.fromOffset(0, -8) -- device-check: ignore (the slide's start)
						d.motion.tween(nextRoot, "sheet", { Position = restPos })
					end
					if bossNow and d.juice then
						d.juice.shake("tap")
					end
				end
			end
		else
			wasBreak = false -- the break ended; the next one slides the row in again
		end
		-- Pace: 2x wherever its remote exists; the skip vote only once the run is co-op.
		local players = 0
		for _ in state.breeze or {} do
			players += 1
		end
		speed.Visible = d.speed ~= nil
		speed.Text = string.format(d.text.pace, state.speed or 1)
		vote.Visible = d.skip ~= nil and players > 1
		vote.Text = if state.votes
			then string.format(d.text.voted, state.votes, players)
			else d.text.vote
		pace.Visible = speed.Visible or vote.Visible
		-- Boss bar: pooled walker health while a boss wave marches.
		local hp, maxHp = 0, 0
		for _, e in state.enemies or {} do
			if e.boss then
				hp += e.hp
				maxHp += e.maxHp
			end
		end
		if state.phase == "wave" and maxHp > 0 then
			bossName.Text = d.text.drones.walker
			bossFill.Size = UDim2.fromScale(math.max(0, hp / maxHp), 1)
			boss.Visible = true
		end
	end
	return api
end

return DefenceHud
