--!strict
-- The Critter Defence edge HUD (#1611): while a run is joined, two paper chips at the
-- screen's edges replace the old centre strip — the Anchor's lives and the player's run
-- Breeze top-left under the balances, the wave number and the GO early call top-right
-- beside the notice line (a front overlay; during a run the transient notice sits under
-- it). DefenceSync drives it through `hud.render(state)`; every number is the server's.
-- Hidden until the session joins, dropped the frame after it lets go.
local DefenceHud = {}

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
	local function label(props: { [string]: any }, parent: any): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font("body", rbx.Font, rbx.Enum), Theme.size("body", d.phone)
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

	-- Top-left: the Anchor's shared lives and the player's own run Breeze, two quiet lines.
	local lives, livesCard = card(d.layer, "DefenceLives", d.slots.lives)
	local anchor = label({
		Name = "Anchor",
		Size = UDim2.fromScale(0.9, 0.45),
		Position = UDim2.fromScale(0.05, 0.05), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, livesCard)
	local breeze = label({
		Name = "Breeze",
		Size = UDim2.fromScale(0.9, 0.4),
		Position = UDim2.fromScale(0.05, 0.52), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, livesCard)

	-- Top-right: the wave on an ink chip, the GO early call counting the build clock, and
	-- the early-call bonus whispered under it (or the held/lost line when done).
	-- A phone-portrait card is ~89 px wide — wave and GO can't sit side by side, so the
	-- card stacks: wave across the top, GO full width under it, the bonus line last.
	local stacked = d.stacked == true
	local wave, waveCard = card(d.layer, "DefenceWave", d.slots.wave)
	local chip = new("Frame", {
		Name = "Chip",
		Size = UDim2.fromScale(if stacked then 0.9 else 0.46, if stacked then 0.28 else 0.5),
		Position = UDim2.fromScale(0.05, if stacked then 0.04 else 0.06), -- device-check: ignore (the chip's corner of the card)
		BackgroundColor3 = hex(tokens.ink),
	}, waveCard)
	round(chip, Theme.radius.small)
	local waveText = new("TextLabel", {
		Name = "Wave",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font(if stacked then "number" else "heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size(if stacked then "number" else "heading", d.phone),
		TextColor3 = hex(tokens.chalk),
	}, chip)
	local go = new("TextButton", {
		Name = "Go",
		Size = UDim2.fromScale(if stacked then 0.9 else 0.4, if stacked then 0.36 else 0.62),
		Position = UDim2.fromScale(if stacked then 0.05 else 0.56, if stacked then 0.35 else 0.06), -- device-check: ignore (the GO chip's corner of the card)
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(tokens.ink),
		Text = d.text.go,
		Visible = false,
	}, waveCard)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, go)
	round(go, Theme.radius.small, Theme.stroke.regular)
	d.tap(go, d.send) -- Activated (touch, click, pad)
	local early = label({
		Name = "Early",
		Size = UDim2.fromScale(0.9, if stacked then 0.24 else 0.26),
		Position = UDim2.fromScale(0.05, if stacked then 0.74 else 0.68), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, waveCard)

	-- Under the wave card: the next wave's drone chips while the build clock runs (#1813).
	-- One chip per spawn run — the type's mini icon plus "×N" — a sky wing on flying
	-- types (ground towers miss them), a BOSS tab in the accent ahead of the boss chip
	-- on boss waves, and a "+N" tail once a wave sends more kinds than four cells hold.
	-- The card hugs the row (AutomaticSize.X, anchored under the wave card's right edge)
	-- while the cells stay fixed-width: an aspect constraint inside an auto-size parent
	-- resolves to nothing, so the icon takes an explicit px square. The kraft under-sheet
	-- becomes a 4 px foot inside the card — a childless auto-size sheet collapses to 0.
	local nextRoot, nextCard = card(d.layer, "DefenceNext", d.slots.next)
	local restPos = nextRoot.Position -- Fit's slot box, the slide-in's landing spot
	for _, sheet in nextRoot:GetChildren() do -- the kraft under-sheet folds into a foot
		if sheet ~= nextCard then
			sheet.Name = "Foot"
			sheet.Size = UDim2.new(1, 0, 0, 4)
			sheet.AnchorPoint = Vector2.new(0, 1)
			sheet.Position = UDim2.new(0, 0, 1, 0) -- device-check: ignore (the kraft peek under the card's face)
			sheet.Parent = nextCard
		end
	end
	nextCard.ClipsDescendants = true -- clips the foot to the card's round corners
	nextCard.AutomaticSize = rbx.Enum.AutomaticSize.X
	nextCard.Size = UDim2.new(0, 0, 1, 0)
	nextCard.AnchorPoint = Vector2.new(1, 0)
	nextCard.Position = UDim2.new(1, 0, 0, 0) -- device-check: ignore (the card hugs the slot's right edge)
	-- The cells live in their own Row so the list layout never treats the foot as an item.
	local row = new("Frame", {
		Name = "Row",
		AutomaticSize = rbx.Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the row centred in the card)
		BackgroundTransparency = 1,
	}, nextCard)
	new("UIPadding", {
		PaddingTop = rbx.UDim.new(0, 3),
		PaddingBottom = rbx.UDim.new(0, 7), -- clears the foot's 4 px strip under the chips
		PaddingLeft = rbx.UDim.new(0, 5),
		PaddingRight = rbx.UDim.new(0, 5),
	}, row)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = rbx.UDim.new(0, 4),
	}, row)
	local iconPx = if stacked then 30 else 16 -- a phone-portrait card is ~44 px inside
	local countW = 34 -- "×30" at the number role
	local function droneChip(order: number, run: { any }): any -- the icon + "×N" of one run
		local cell = new("Frame", {
			Name = `Chip{order}`,
			LayoutOrder = order,
			Size = UDim2.new(0, iconPx + 4 + countW, 1, 0),
			BackgroundTransparency = 1,
		}, row)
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
			Position = UDim2.new(0, iconPx + 4, 0.5, 0), -- device-check: ignore (the count beside its icon)
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextColor3 = hex(Theme.textOn(tokens, "paper")),
			Text = string.format(d.text.times, run[2]),
		}, cell)
		count.FontFace = Theme.font("number", rbx.Font, rbx.Enum)
		count.TextSize = Theme.size("number", d.phone)
		return cell
	end
	local function bossTab(order: number): any -- the accent tab a boss preview opens with
		local tab = new("Frame", {
			Name = "BossTab",
			LayoutOrder = order,
			Size = UDim2.new(0, 56, 1, 0), -- "BOSS" at the number role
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
	local function moreCell(order: number, n: number): any -- the "+N" tail past four kinds
		local tail = label({
			Name = `More{order}`,
			LayoutOrder = order,
			Size = UDim2.new(0, 30, 1, 0), -- "+12" at the number role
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
		lives.Visible, wave.Visible = on, on
		nextRoot.Visible, pace.Visible, boss.Visible = false, false, false
		if not on then
			wasBreak = false -- the next break slides the preview in again
			return
		end
		anchor.Text = string.format(d.text.lives, state.lives)
		local banked = state.breeze and state.breeze[d.me] or 0
		breeze.Text = string.format(d.text.breeze, d.fmt(math.floor(banked)))
		waveText.Text = string.format(
			d.text.wave,
			if state.phase == "build" then state.cleared + 1 else state.wave
		)
		if state.phase == "done" then
			go.Visible = false
			early.Text = if state.lives > 0 then d.text.done else d.text.lost
		else
			early.Text = if state.phase == "build" then string.format(d.text.early, d.bonus) else ""
			go.Visible = state.phase == "build"
			go.Text = if go.Visible and (state.left or 0) > 0
				then string.format(d.text.count, math.ceil(state.left))
				else d.text.go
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
				for _, child in row:GetChildren() do -- drop last break's chips, keep layout + padding
					if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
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
				if bossNow then
					bossTab(order)
					order += 1
				end
				local shown = math.min(#ordered, room)
				if #ordered > room then -- the "+N" tail takes the last cell
					shown = room - 1
				end
				for i = 1, shown do
					droneChip(order, ordered[i])
					order += 1
				end
				if shown < #ordered then
					moreCell(order, #ordered - shown)
				end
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
