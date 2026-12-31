--!strict
-- HatchMoves (#1140): each hatch reveal beat on client/ui/HatchStage (HatchPlayer runs the
-- clock): the egg broods and rocks, alternate sides, each swing quicker and harder; the shell
-- tears off with the hatch sound (a camera punch on rare tiers); then the bare critter turning in
-- CritterView, or a multi-hatch as inventory cells, rarest first. Gated
-- motion holds still; tweens go through Motion, which snaps them.
local HatchMoves = {}

HatchMoves.SWAY = 14 -- degrees the egg rocks at the first swing; each later swing 15% more
HatchMoves.SPIN = 0.9 -- radians a second the camera orbits the critter
HatchMoves.FLY = { top = { 0.3, -0.6, -30 }, bottom = { 0.6, 1.4, 20 } } -- x, y, degrees

-- True for the top two tiers above the commonest: the camera punch.
function HatchMoves.rare(rank: number, top: number): boolean
	return rank > 1 and rank >= top - 1
end

function HatchMoves.new(env: any)
	local stage, motion, UDim2 = env.stage, env.motion, env.rbx.UDim2
	local layout, E = env.rbx.Instance.new("UIGridLayout"), env.rbx.Enum -- the cells' grid
	layout.HorizontalAlignment, layout.VerticalAlignment =
		E.HorizontalAlignment.Center, E.VerticalAlignment.Center
	layout.SortOrder, layout.Parent = E.SortOrder.LayoutOrder, stage.grid
	local card: { any }, featured: any, swings: { number }, cells: { any } = {}, nil, {}, {}
	local countdown, lastCount = 0, 0

	local m = {}
	-- The card (rarest first, up to GRID.max cells), its featured critter and its swings.
	function m.set(list: { any }, chosen: any, swingList: { number }, count: number?)
		card, featured, swings, countdown, lastCount = list, chosen, swingList, count or 0, 0
		stage.egg.Rotation = 0
	end

	local function fly(half: any, to: { number })
		local goal = UDim2.fromScale(to[1], to[2]) -- device-check: ignore (the shell flies off)
		motion.tween(half, "tear", { Position = goal, Rotation = to[3] })
	end
	m.beat = {
		countdown = function()
			stage.count.Visible = true
		end,
		enter = function()
			motion.scale(stage.stage, "burst")
		end,
		anticipate = function()
			motion.scale(stage.egg, "pulse")
		end,
		tear = function()
			stage.count.Visible = false
			stage.egg.Rotation = 0
			env.sfx("hatch")
			fly(stage.top, HatchMoves.FLY.top)
			fly(stage.bottom, HatchMoves.FLY.bottom)
			if HatchMoves.rare(featured.rank, featured.top) then
				env.punch()
			end
		end,
		reveal = function()
			stage.count.Visible = false
			stage.egg.Visible = false
			if #card > 1 then
				local cols, rows = env.rules.grid(#card, env.portrait())
				layout.CellSize = UDim2.fromScale(0.94 / cols, 0.94 / rows)
				for i, c in card do
					cells[i] = env.cell({ name = c.name, tag = { hex = c.hex, word = c.word } })
					cells[i].LayoutOrder, cells[i].Parent = i, stage.grid
				end
				stage.grid.Visible = true
			else
				stage.art.Visible = true
				stage.glyph.Visible = not env.view.show(stage.art, featured.id)
				stage.initial(featured.name, featured.hex)
				motion.scale(stage.art, "burst")
			end
			stage.skip.Text = env.text.ok
		end,
	}

	-- One frame of `phase`, `t` seconds into its beat: the rocking, or the turning critter.
	function m.frame(phase: string, t: number, elapsed: number, _dt: number)
		if not motion.enabled() then
			return
		elseif phase == "countdown" and countdown > 0 then
			local n = math.clamp(math.ceil((countdown - t) / countdown * 3), 1, 3)
			stage.count.Text = tostring(n)
			if n ~= lastCount then
				lastCount = n
				motion.scale(stage.count, "slam")
				env.punch()
			end
		elseif phase == "wobble" then
			for i, s in swings do
				if t < s or i == #swings then
					local side = if i % 2 == 1 then 1 else -1
					local lean = HatchMoves.SWAY * (1 + i * 0.15)
					stage.egg.Rotation = side * lean * math.sin(math.pi * math.min(1, t / s))
					return
				end
				t -= s
			end
		elseif phase == "reveal" or phase == "hold" then
			env.view.turn(elapsed * HatchMoves.SPIN)
		end
	end

	-- After the card closes: the viewport back to the pool, the cells gone (a card holds 9).
	function m.clear()
		stage.count.Visible = false
		env.view.drop()
		for _, cell in cells do
			cell:Destroy()
		end
		table.clear(cells)
	end
	return table.freeze(m)
end

return table.freeze(HatchMoves)
