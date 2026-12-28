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
	local wave, waveCard = card(d.layer, "DefenceWave", d.slots.wave)
	local chip = new("Frame", {
		Name = "Chip",
		Size = UDim2.fromScale(0.46, 0.5),
		Position = UDim2.fromScale(0.05, 0.06), -- device-check: ignore (the chip's corner of the card)
		BackgroundColor3 = hex(tokens.ink),
	}, waveCard)
	round(chip, Theme.radius.small)
	local waveText = new("TextLabel", {
		Name = "Wave",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(tokens.chalk),
	}, chip)
	local go = new("TextButton", {
		Name = "Go",
		Size = UDim2.fromScale(0.4, 0.62),
		Position = UDim2.fromScale(0.56, 0.06), -- device-check: ignore (the GO chip's corner of the card)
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
		Size = UDim2.fromScale(0.9, 0.26),
		Position = UDim2.fromScale(0.05, 0.68), -- device-check: ignore (a row inside the card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, waveCard)

	-- Under the wave card: the next wave's drone preview while the build clock runs.
	local nextRoot, nextCard = card(d.layer, "DefenceNext", d.slots.next)
	local preview = label({
		Name = "Preview",
		Size = UDim2.fromScale(0.92, 0.8),
		Position = UDim2.fromScale(0.04, 0.1), -- device-check: ignore (the line inside the chip)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, nextCard)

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
		-- The preview names the wave being built: drone types and counts off the shared table.
		if state.phase == "build" and d.preview then
			local names = {}
			for _, run in d.preview(state.cleared + 1) do
				table.insert(
					names,
					string.format(d.text.run, run[2], d.text.drones[run[1]] or run[1])
				)
			end
			preview.Text = string.format(d.text.next, table.concat(names, " · "))
			nextRoot.Visible = true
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
